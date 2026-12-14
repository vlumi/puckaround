# Puck Around — command-line build/run/test, so you never have to open Xcode.
#
# The shared targets — generate, build, test, lint, the release lane, the App
# Store listing and screenshot sync — come from slipway (Scripts/slipway,
# configured by slipway.yml; see its README.md). This Makefile adds Puck
# Around's own: running and the demo, screenshot capture, and the generated
# icon. Run `make` (or `make help`) to list them all.

include Scripts/slipway/slipway.mk

##@ Build & test

.PHONY: icon
icon:  ## Regenerate the app icon from the game's own drawing code
	@swift run --package-path Packages/PuckaroundCore puckaround-icon \
		"$(CURDIR)/Sources/Shared/Assets.xcassets/AppIcon.appiconset/icon-1024.png"

##@ Run

.PHONY: run-iphone
run-iphone: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPhone simulator (DEVICE="SE" / "17 Pro" to pick)
	@Scripts/run-ios.sh iphone "$(DEVICE)"

.PHONY: run-ipad
run-ipad: $(SLIPWAY_XCODEPROJ)  ## Build + launch on an iPad simulator (DEVICE="Air" / "13-inch" to pick)
	@Scripts/run-ios.sh ipad "$(DEVICE)"

# The demo launchers seed the screenshot stage (names, tournament, boards) in
# an ephemeral suite — freehand poking without staging or touching real data.
.PHONY: demo-iphone
demo-iphone: build-ios  ## Launch the iPhone simulator in demo mode (seeded screenshot state; SCREEN=match|… opens there)
	@PLATFORM=iphone Scripts/demo.sh

.PHONY: demo-duo
demo-duo: build-ios  ## Launch the iPhone Duo simulator in demo mode (seeded screenshot state)
	@PLATFORM=duo Scripts/demo.sh

.PHONY: demo-ipad
demo-ipad: build-ios  ## Launch the iPad simulator in demo mode (seeded screenshot state)
	@PLATFORM=ipad Scripts/demo.sh

##@ Screenshots
##~ Capture guide, sizes and the shot list: Scripts/asc/SCREENSHOTS.md
##~ Shoot a set: make shots PLATFORM=iphone|duo|ipad → commit shots/ → make asc-screenshots → -apply

# `make shots` is the whole capture flow: it launches the app on the
# right-sized simulator, prompts what to stage, and captures each shot itself,
# canonically named under shots/<platform>/<lang>/.
.PHONY: shots-list
shots-list:  ## Print the shot list and capture order: PLATFORM=iphone|duo|ipad
	@python3 Scripts/asc/organize-shots.py $${PLATFORM:-iphone} --list

.PHONY: shots
shots:  ## Guided screenshot capture: PLATFORM=iphone|duo|ipad [LANGS=en] [OUT=shots]
	@Scripts/shoot.sh

.PHONY: shots-organize
shots-organize:  ## Rename raw freehand screenshots by capture order: DIR=<folder> PLATFORM=iphone|duo|ipad [LANGS=en]
	@python3 Scripts/asc/organize-shots.py $${PLATFORM:-iphone} $(DIR) $(if $(LANGS),--langs=$(LANGS),)
