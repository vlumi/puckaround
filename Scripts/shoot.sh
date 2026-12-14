#!/usr/bin/env bash
# Guided App Store screenshot capture. Walks every language × every shot:
# launches the app on that shot's screen, tells you what to stage, and CAPTURES
# for you — no ⌘S, no renaming, no file shuffling. Output lands canonically
# named at
#   <OUT>/<platform>/<lang>/<shot>-<platform>.png
# ready for the ASC upload (make asc-screenshots-apply).
#   PLATFORM=iphone|duo|ipad   (default iphone)
#   LANGS=en                   (default en — the listing is en-US only for now)
#   OUT=shots                  (default ./shots)
# The default devices are chosen for their PIXEL SIZE — the one ASC accepts
# per platform (the upload refuses any other): iPhone Pro Max 1320×2868, iPad
# Pro 13-inch 2064×2752, the iPhone Duo's two screens. Override with DEVICE=
# only if you know the size fits.
# The app launches in DEMO mode: every store routed to an ephemeral suite
# seeded with the fixed screenshot cast (names, a mid-run bracket, full
# boards) — the simulator's real data is never shown or touched.
# Duo: each shot's posture (organize-shots.py's DUO_POSTURE) is set through
# DeviceHub's own buttons (Scripts/duo-posture.sh), or by hand when they can't
# be reached — simctl has no posture.
set -euo pipefail
cd "$(dirname "$0")/.."

PLATFORM="${PLATFORM:-iphone}"
LANGS="${LANGS:-en}"
OUT="${OUT:-shots}"
BUNDLE="fi.misaki.puckaround"

case "$PLATFORM" in
    iphone) pat="${DEVICE:-iPhone 1[6-9] Pro Max}"; EXPECT="1320x2868" ;;
    # Folded is portrait, open landscape: the way each is held.
    duo) pat="${DEVICE:-iPhone Duo}"; EXPECT="1398x2034|2853x2007" ;;
    ipad) pat="${DEVICE:-iPad Pro 13-inch}"; EXPECT="2064x2752" ;;
    *) echo "PLATFORM must be iphone | duo | ipad" >&2; exit 2 ;;
esac

make build-ios >/dev/null

# A device already booted first — the one DeviceHub shows, for the Duo's posture.
pick_udid() {  # $1 = name pattern
    local found
    found=$(xcrun simctl list devices available | grep -E "$1" || true)
    { echo "$found" | grep "(Booted)" || echo "$found"; } \
        | grep -oE "[0-9A-F]{8}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12}" | tail -1 || true
}
UDID=$(pick_udid "$pat")
[ -n "$UDID" ] || { echo "No simulator matching /$pat/ installed." >&2; exit 1; }
name=$(xcrun simctl list devices available | grep "$UDID" | sed -E 's/ *\(.*//' | xargs)
echo "Booting ${name}…"
xcrun simctl bootstatus "$UDID" -b >/dev/null 2>&1 || true
# Xcode 27 folded the Simulator app into DeviceHub; older Xcodes still have it.
open -a Simulator 2>/dev/null || open -b com.apple.dt.Devices 2>/dev/null || true

# The pristine marketing status bar: Apple's classic 9:41, full battery, full
# wifi — the ISO timestamp also pins the DATE the iPad's bar shows. simctl
# demands the full fractional-seconds form AND renders the instant in the
# simulator's local zone, so the offset must be the machine's own (with the
# colon %z omits) for the bar to read 9:41. Cleared when the run ends, so the
# simulator goes back to telling the truth.
offset=$(date +%z)
xcrun simctl status_bar "$UDID" override \
    --time "2007-01-09T09:41:00.000${offset:0:3}:${offset:3}" \
    --batteryState charged --batteryLevel 100 --wifiBars 3 --dataNetwork wifi
trap 'xcrun simctl status_bar "$UDID" clear >/dev/null 2>&1 || true' EXIT

# Find the built .app by glob — the product name is "Puck Around", and this
# survives renames (same trick as run-ios.sh).
app="$(find .build-xcode/Build/Products/Debug-iphonesimulator \
    -maxdepth 1 -name '*.app' -print -quit 2>/dev/null)"
[ -n "$app" ] && [ -d "$app" ] || { echo "Build the app first (make build-ios)." >&2; exit 1; }
xcrun simctl install "$UDID" "$app"

png_size() {  # $1 = file → "WxH"
    python3 -c "
import struct, sys
d = open(sys.argv[1], 'rb').read(33)
w, h = struct.unpack('>II', d[16:24])
print(f'{w}x{h}')" "$1"
}

capture() {  # $1 = output file
    mkdir -p "$(dirname "$1")"
    if [ "$PLATFORM" = duo ]; then
        capture_duo "$1"
    else
        # --display=internal silences the "No display specified" note.
        xcrun simctl io "$UDID" screenshot --display=internal "$1" >/dev/null
    fi
}

# The Duo has two built-in screens and no default one: shoot both and keep the
# one in use — the other is plain black, a fraction of any real capture's bytes.
# Found by pixel size, so a listed external display is never shot.
capture_duo() {  # $1 = output file
    local tmp size screen shot best="" best_bytes=0 bytes
    tmp=$(mktemp -d)
    for size in "{1398, 2034}" "{2007, 2853}"; do
        screen=$(xcrun simctl io "$UDID" enumerate | awk -v size="$size" '
            /Screen ID:/ { id = $NF }
            index($0, "Pixel Size: " size) { print id; exit }')
        [ -n "$screen" ] || { echo "No $size screen on $UDID — is it an iPhone Duo?" >&2; exit 1; }
        shot="$tmp/$screen.png"
        xcrun simctl io "$UDID" screenshot --display="$screen" "$shot" >/dev/null 2>&1 || continue
        bytes=$(stat -f %z "$shot")
        if [ "$bytes" -gt "$best_bytes" ]; then best="$shot"; best_bytes="$bytes"; fi
    done
    [ -n "$best" ] || { echo "Neither Duo screen captured on $UDID." >&2; exit 1; }
    mv "$best" "$1"
}

# Fold or unfold the Duo for a shot, by hand when DeviceHub's buttons can't be
# reached. Nothing when it's already there.
DUO_POSTURE_NOW=""
set_posture() {  # $1 = folded | open
    [ "$1" = "$DUO_POSTURE_NOW" ] && return 0
    local button=Closed
    [ "$1" = open ] && button=Open
    if ! Scripts/duo-posture.sh "$button" 2>/dev/null; then
        printf "  Set the Duo %s in DeviceHub (%s), then ⏎: " "$1" \
            "$([ "$1" = open ] && echo "unfolded, landscape" || echo "folded, portrait")"
        read -r _ </dev/tty
    fi
    DUO_POSTURE_NOW="$1"
    sleep 4  # the screens swap and the app re-lays out
}

# Relaunch the demo on a shot's screen (organize-shots.py's STAGING), so every
# shot starts from a fresh table rather than wherever the last one ended.
launch() {  # $1 = language, $2 = demo screen or empty
    xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true
    # shellcheck disable=SC2086  # the screen arguments are meant to split
    xcrun simctl launch "$UDID" "$BUNDLE" -puckaround-demo \
        ${2:+-puckaround-demo-screen $2} -AppleLanguages "($1)" >/dev/null
    sleep 3  # let the launch settle before the stage prompt
}

IFS=',' read -ra langs <<< "$LANGS"
total=$(python3 Scripts/asc/organize-shots.py "$PLATFORM" --plain | wc -l | tr -d ' ')

for lang in "${langs[@]}"; do
    echo ""
    echo "━━━ $PLATFORM / $lang ━━━"

    i=0
    while IFS=$'\t' read -r shot desc staging posture; do
        [ "$staging" != - ] || staging=""
        [ "$posture" != - ] || posture=""
        i=$((i + 1))
        file="$OUT/$PLATFORM/$lang/${shot}-${PLATFORM}.png"
        echo ""
        echo "[$lang $i/$total] $shot${posture:+ ($posture)}"
        echo "  $desc"
        [ -z "$posture" ] || set_posture "$posture"
        launch "$lang" "$staging"
        printf "  ⏎ capture · s skip · q quit: "
        read -r reply </dev/tty
        [ "$reply" = q ] && break 2
        [ "$reply" = s ] && continue
        while :; do
            capture "$file"
            size=$(png_size "$file")
            if echo "$size" | grep -qE "^($EXPECT)$"; then
                printf "  saved %s (%s) — ⏎ next · r retake: " "$file" "$size"
            else
                # Loudly, and on the FIRST shot: ASC accepts a wrong-sized image
                # and then fails processing, so this would otherwise surface at
                # upload with the whole set to redo.
                printf "  ⚠ %s is %s, expected %s — the upload will refuse it.\n" \
                    "$file" "$size" "$EXPECT"
                printf "    ⏎ next anyway · r retake: "
            fi
            read -r again </dev/tty
            [ "$again" = r ] || break
        done
    done < <(python3 Scripts/asc/organize-shots.py "$PLATFORM" --plain)
done

xcrun simctl terminate "$UDID" "$BUNDLE" >/dev/null 2>&1 || true

echo ""
echo "Done. Sets under $OUT/$PLATFORM/ — commit them, then make asc-screenshots-apply."
