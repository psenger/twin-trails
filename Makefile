.PHONY: test headless-test benchmark-ai train-ai debug build run dmg release-prepare release-dmg release-draft release icon clean help

APP_NAME = Twin Trails
BUNDLE_ID ?= dev.psenger.TwinTrails
VERSION = $(shell tr -d '[:space:]' < VERSION)
RELEASE_REF ?= origin/main
NOTARY_PROFILE ?= twin-trails
GITHUB_REPO ?= psenger/twin-trails
export RELEASE_VERSION RELEASE_BUMP RELEASE_REF NOTARY_PROFILE NOTARY_KEYCHAIN SIGNING_IDENTITY BUNDLE_ID GITHUB_REPO SWIFT_BUILD_FLAGS

test:
	swift test $(SWIFT_BUILD_FLAGS)

# Build TwinTrailsHeadless in release mode, simulate matches across all Wave modes, and verify all JSONL logs.
headless-test:
	swift build -c release $(SWIFT_BUILD_FLAGS) --product TwinTrailsHeadless
	rm -rf /tmp/twintrails-headless-test
	.build/release/TwinTrailsHeadless simulate --matches 20 --seed 100 --wave-mode random --compass alternate --purple sensei --green grasshopper --log-dir /tmp/twintrails-headless-test/random
	.build/release/TwinTrailsHeadless simulate --matches 20 --seed 200 --wave-mode manual --wave-sides A,B,B --compass alternate --purple sensei --green tabibito --log-dir /tmp/twintrails-headless-test/manual
	.build/release/TwinTrailsHeadless simulate --matches 20 --seed 300 --wave-mode disabled --compass alternate --purple sensei --green random --log-dir /tmp/twintrails-headless-test/disabled
	.build/release/TwinTrailsHeadless verify /tmp/twintrails-headless-test

# Run multi-thousand-match AI difficulty ladder benchmark and verify Wave-mode logs.
BENCHMARK_MATCHES ?= 200
BENCHMARK_WAVE_MATCHES ?= 100
benchmark-ai:
	BENCHMARK_MATCHES=$(BENCHMARK_MATCHES) BENCHMARK_WAVE_MATCHES=$(BENCHMARK_WAVE_MATCHES) /bin/bash scripts/benchmark-ai.sh

# Train the pure-Swift HRL Manager-Worker AI and write bundled weights JSON.
TRAIN_EPISODES ?= 6000
TRAIN_SEED ?= 2026
train-ai:
	swift build -c release $(SWIFT_BUILD_FLAGS) --product TwinTrailsTrainer
	.build/release/TwinTrailsTrainer --episodes $(TRAIN_EPISODES) --seed $(TRAIN_SEED) --output Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json --verify-logs /tmp/twintrails-train-verify --verify-count 15

debug:
	/bin/bash scripts/bundle-app.sh debug

# Release build of the Mac app into build/Twin Trails.app.
build:
	/bin/bash scripts/bundle-app.sh release

# Build, install the app in ~/Applications/TwinTrailsDev and open it.
run: build
	rm -rf "$(HOME)/Applications/TwinTrailsDev"
	mkdir -p "$(HOME)/Applications/TwinTrailsDev"
	ditto "build/$(APP_NAME).app" "$(HOME)/Applications/TwinTrailsDev/$(APP_NAME).app"
	open -n "$(HOME)/Applications/TwinTrailsDev/$(APP_NAME).app"
	@echo "Installed and opened $(HOME)/Applications/TwinTrailsDev/$(APP_NAME).app"

# A universal Release build (Apple silicon + Intel), signed ad hoc, in a disk image
# with a link to Applications.
dmg:
	UNIVERSAL=1 OUTPUT_DIR=build/release /bin/bash scripts/bundle-app.sh release
	rm -rf build/dmg
	mkdir -p build/dmg
	ditto "build/release/$(APP_NAME).app" "build/dmg/$(APP_NAME).app"
	ln -s /Applications build/dmg/Applications
	hdiutil create -volname "$(APP_NAME)" -srcfolder build/dmg -ov -format UDZO "build/TwinTrails-$(VERSION).dmg"
	@echo "Built build/TwinTrails-$(VERSION).dmg"

release-prepare:
	/bin/bash scripts/prepare-release.sh

release-dmg:
	/bin/bash scripts/release-mac.sh dmg

release-draft:
	/bin/bash scripts/release-mac.sh draft

release:
	/bin/bash scripts/release-mac.sh publish

icon:
	/bin/bash scripts/build-icon.sh

clean:
	rm -rf build .build

help:
	@echo "make test                                    run all engine, AI, and UI tests"
	@echo "make headless-test                           simulate & verify headless matches across all Wave modes"
	@echo "make benchmark-ai [BENCHMARK_MATCHES=200]    run full 5-level AI win/loss benchmark matrix"
	@echo "make train-ai [TRAIN_EPISODES=6000]          train HRL weights in release mode and verify logs"
	@echo "make debug                                   Debug build of Twin Trails.app into build/"
	@echo "make build                                   Release build of Twin Trails.app into build/"
	@echo "make run                                     build, install in ~/Applications/TwinTrailsDev and open it"
	@echo "make dmg                                     universal ad-hoc Release DMG at build/TwinTrails-<version>.dmg"
	@echo "make release-prepare RELEASE_BUMP=patch|minor|major  bump SemVer, sync Swift versions, and cut CHANGELOG.md"
	@echo "make release-prepare RELEASE_VERSION=x.y.z           set explicit SemVer, sync Swift versions, and cut CHANGELOG.md"
	@echo "make release-dmg                             build, Developer ID sign, notarize, staple, and verify universal DMG"
	@echo "make release-draft                           upload the verified DMG to a GitHub release draft"
	@echo "make release                                 publish the verified DMG and its v<version> tag on GitHub"
	@echo "make icon                                    rebuild Resources/AppIcon/AppIcon.icns from AppIcon.svg"
	@echo "make clean                                   remove build/ and .build/"
	@echo "make help                                    this list"
