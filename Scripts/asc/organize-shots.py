#!/usr/bin/env python3
"""Rename a folder of raw screenshots to the canonical set, by CAPTURE ORDER —
so you shoot in the listed order, dump the files in one folder, and this names
them without you having to look at each image.

The order is the SCREENSHOTS.md shot list. The set is the same on every
platform; pass the platform for the filename suffix.

  # print the order to shoot in (do this first):
  Scripts/asc/organize-shots.py iphone --list

  # after dumping raw shots into <dir> (sorted by filename = capture order):
  Scripts/asc/organize-shots.py iphone <dir>
  Scripts/asc/organize-shots.py duo    <dir>
  Scripts/asc/organize-shots.py ipad   <dir>

Sorted by filename ascending — Simulator names captures by timestamp, so
lexical sort == capture order. Pass --by-mtime if your names don't sort
chronologically.

Multiple languages in ONE folder: shoot each language's full set back-to-back,
dump all into <dir>, and pass the order with --langs. The files split into
per-language subfolders, canonically named:

  Scripts/asc/organize-shots.py iphone <dir> --langs en
  # → <dir>/en/rally-iphone.png, …

Expects exactly (shots × languages) files; the first chunk is the first
language, and so on.
"""
import os
import sys

# Canonical shots in capture order (see SCREENSHOTS.md — the recommended STORE
# order differs; shots.json has it). Each: (name, iphone_only,
# what-to-capture); `iphone_only` skips a shot on iPad (unused today, kept so
# the machinery matches the sibling's). Every language gets this SAME full
# set, in that language.
SHOTS = [
    ("rally", False,
     "Free play 1v1, mid-rally: puck in flight between the mallets, both "
     "scores lit. The premise in one frame."),
    ("doubles", False,
     "A 2v2 match: four mallets in the two team neons, a lane each. The "
     "party shot."),
    ("tournament", False,
     "The demo's seeded bracket (quarterfinals played, a semifinal in the "
     "books). `make shots` opens it; by hand, tap Tournament. No staging."),
    ("arcade-shelf", False,
     "The arcade shelf: three cabinet cards, icons left, hiscores right — "
     "the demo's boards come pre-filled. `make shots` opens it; by hand, tap "
     "Arcade. No staging."),
    ("brick-wall", False,
     "Brick Wall mid-stage: a part-broken wall, HUD showing stage - score - "
     "lives. Not the faceoff — the puck live, bricks chipped."),
    ("survival", False,
     "Survival with the feed running: three pucks live, mixed shapes, score "
     "climbing."),
]


# The demo screen each shot opens on (`-puckaround-demo-screen`, see DemoMode),
# so `make shots` lands there without a tap. The live play is still staged by
# hand.
STAGING = {
    "rally": "match",
    "doubles": "doubles",
    "tournament": "tournament",
    "arcade-shelf": "arcade",
    "brick-wall": "brick-wall",
    "survival": "survival",
}

# The iPhone Duo's set mixes its two screens: open (landscape) where the table
# lies between two people, folded (portrait) for the rest.
DUO_POSTURE = {
    "rally": "open",
    "doubles": "open",
    "tournament": "folded",
    "arcade-shelf": "folded",
    "brick-wall": "folded",
    "survival": "open",
}


def shots_for(platform):
    return [(name, desc) for name, iphone_only, desc in SHOTS
            if not (iphone_only and platform != "iphone")]


def rename_set(d, raw_files, names, platform, subdir=None):
    """Rename `raw_files` (already in capture order) to canonical names, into
    `d`/`subdir` when a subdir (a language) is given."""
    out = os.path.join(d, subdir) if subdir else d
    os.makedirs(out, exist_ok=True)
    for src, name in zip(raw_files, names):
        dst = f"{name}-{platform}.png"
        os.rename(os.path.join(d, src), os.path.join(out, dst))
        print(f"  {src}  →  {os.path.join(subdir, dst) if subdir else dst}")


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    flags = [a for a in sys.argv[1:] if a.startswith("--")]
    flagset = {f.split("=", 1)[0] for f in flags}
    langs = next(
        (f.split("=", 1)[1].split(",") for f in flags if f.startswith("--langs=")), None)
    if not args or args[0] not in ("iphone", "duo", "ipad"):
        sys.exit(
            "usage: organize-shots.py <iphone|duo|ipad> "
            "[<dir> | --list] [--by-mtime] [--langs=en]")
    platform = args[0]
    shots = shots_for(platform)
    names = [name for name, _ in shots]

    if "--plain" in flagset:  # machine-readable, for Scripts/shoot.sh
        for name, desc in shots:
            # "-" for none: `read` merges empty tab-separated fields.
            posture = DUO_POSTURE.get(name, "-") if platform == "duo" else "-"
            print(f"{name}\t{desc}\t{STAGING.get(name, '-')}\t{posture}")
        return

    if "--list" in flagset or len(args) < 2:
        print(f"Capture these {len(shots)} shots for {platform}, in this order:\n")
        for i, (name, desc) in enumerate(shots, 1):
            print(f"  {i}. {name}-{platform}.png")
            print(f"     {desc}")
        print("\nOne language: drop that set's raw files in a folder, then:\n"
              f"  Scripts/asc/organize-shots.py {platform} <dir>")
        print(f"Several: shoot the SAME {len(shots)} shots in each language "
              "(each listing needs\nits own localized set), all into one "
              "folder in language order:\n"
              f"  Scripts/asc/organize-shots.py {platform} <dir> --langs=en")
        return

    d = args[1]
    raw = [f for f in os.listdir(d)
           if f.lower().endswith((".png", ".jpg", ".jpeg")) and not f.startswith(".")]
    key = (
        (lambda f: os.path.getmtime(os.path.join(d, f)))
        if "--by-mtime" in flagset else str.lower)
    raw.sort(key=key)

    # One flat set, or several equal-size language sets back-to-back.
    groups = langs or [None]
    expected = len(names) * len(groups)
    if len(raw) != expected:
        print(f"⚠ found {len(raw)} images but expected {expected} for {platform}"
              + (f" ({len(names)} shots × {len(groups)} languages)" if langs else "") + ".")
        print("  Files (sorted):", raw)
        sys.exit("Fix the folder (one image per shot, in capture order) and re-run.")

    for i, lang in enumerate(groups):
        chunk = raw[i * len(names):(i + 1) * len(names)]
        rename_set(d, chunk, names, platform, subdir=lang)
    print(f"\nRenamed {expected} shot(s) for {platform}"
          + (f" across {len(groups)} languages." if langs else "."))


if __name__ == "__main__":
    main()
