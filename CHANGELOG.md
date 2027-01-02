# Changelog

All notable changes to Twin Trails are documented in this file.

## [Unreleased]

## [0.4.2]

- Use VERSION as the single source of truth for release bumps (#26)

## [0.4.1]

- Force Light (Aqua) appearance to keep native controls legible in Dark Mode (#27)

## [0.4.0]

- **In-app auto-updates with Sparkle 2.** Twin Trails now checks for updates automatically, silently downloads and installs new versions on quit by default, and offers a non-modal update banner when automatic installation is turned off in **Settings ▸ Updates** (with **Check for Updates…** in the app menu).
- Aligned macOS `Info.plist` metadata with minimal working app bundles (`public.app-category.games`, removed extra Spotlight keys) and switched build numbers to monotonic commit counts (#11, #12).
- Updated macOS code signing in `scripts/bundle-app.sh` and `scripts/release-mac.sh` to sign nested frameworks and Sparkle helpers deepest-first without `--deep`, and to generate and validate EdDSA-signed `appcast.xml` feeds during release publishing (#12, #13).
- Added fast unit-test CI (`.github/workflows/ci.yml`), updated `CONTRIBUTING.md`, and added `AGENTS.md`, `SECURITY.md`, `CODE_OF_CONDUCT.md`, `LICENSE` (MIT), `.github/CODEOWNERS`, `.github/PULL_REQUEST_TEMPLATE.md`, and `docs/sparkle-key-backup.md` (#14, #15, #16, #17, #18).

## [0.3.0]

- Separated **Sound Effects** and **Island Ambience** into two independent switches persisted across launches (with automatic migration from the legacy mute preference), accessible both in a floating bubble popover anchored to the in-game toolbar speaker button and on the Setup screen card.
- Fixed macOS Spotlight and Apps launcher name indexing in `scripts/bundle-app.sh` (removed spaces after commas in `MDItemKeywords`, added `CFBundleAlternateNames` for `TwinTrails`, wrote standard `Contents/PkgInfo`, and removed the redundant `LSHasLocalizedDisplayName` / `en.lproj/InfoPlist.strings` override that caused Launch Services to drop the `"en"` localized name entry).

## [0.2.0]

- Solo play against a pure-Swift 6 Hierarchical Reinforcement Learning (HRL) AI opponent with five Japanese-themed difficulty levels (**Grasshopper**, **Deshi**, **Tabibito**, **Takumi**, and **Sensei**) and zero Python or third-party runtime dependencies.
- Per-player **Human | AI** controls and 5-level difficulty menu on the Setup screen, automated paced AI turns, suppressed Pass-the-Mac handoffs for single-human and AI matches, AI status banner with board lockout, and Human-turn Undo rewind.
- Backward-compatible save format supporting legacy `0.1.0` match files alongside new Human/AI configurations.
- Ambient island soundtrack, polished treasure art and player avatar picker, no-scroll responsive layouts, fixed action tray, and sorted Wares.
- Off-bundle headless CLI runner (`TwinTrailsHeadless` with `simulate`, `serve`, and `verify`), pure-Swift self-play trainer (`TwinTrailsTrainer`, 6,000-episode bundled weights), and 4,150-match verified benchmark suite (`make benchmark-ai`, documented in `docs/ai-benchmarks.md`).
- Updated macOS app bundle metadata to the **Board Games** category (`public.app-category.board-games`) with Spotlight search keywords and localized display names.

## [0.1.0]

- Initial macOS release of **Twin Trails: A Journey for Two** (local pass-and-play mode).
- Complete 2-player rules engine for the Pilgrim, Merchant, and Artist across 3 superimposed island layers, including all 6 Wave tile powers, Hot Spring repeat actions, and final scoring.
- Handcrafted Japanese woodblock SVG art, Seigaiha ocean & player mat backdrops, and custom retina macOS app icon.
- Animated 3-die draft, smooth pick-up/carry/drop meeple motion, and toggleable synthesized wooden sound effects.
- In-app Save & Load sheets with 5 named save slots, automatic resume on launch, Undo/Redo history, live VP breakdown, Move History log, and illustrated Rules & Help guide.
