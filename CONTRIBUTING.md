# Contributing to Twin Trails

Thanks for your interest. Bug reports, rule corrections, UI polish, AI improvements, and new
features are all welcome. This guide covers how to set up the project, how the engine, AI, UI,
and tests fit together, and what a good pull request looks like here.

## Ways to help

- **Report a bug** with the [bug report form](https://github.com/psenger/twin-trails/issues/new?template=bug_report.yml).
  Steps to reproduce, the Move History log, and a saved `.twintrails.json` match file (or a
  `TwinTrailsHeadless` JSONL log) are the most helpful evidence.
- **Suggest a feature** with the [feature request form](https://github.com/psenger/twin-trails/issues/new?template=feature_request.yml).
- **Fix something small.** Typos, layout tweaks, SVG adjustments, or missing accessibility labels:
  open a pull request straight away.
- **Change the rules or add a larger feature.** Open an issue first so we can agree on the
  behaviour before you write it. Rule changes touch the engine, the specs under `openspec/specs/`,
  and the in-app Rules & Help together, and it is faster to align before all three move.

## Setting up

You need a Mac running macOS 14 or later with Xcode and the Swift 6 toolchain. Twin Trails is a
pure Swift Package Manager project with zero third-party runtime dependencies and zero Python
dependencies.

```bash
git clone https://github.com/psenger/twin-trails.git
cd twin-trails
make test               # run all engine, AI, SVG, and UI tests
make run                # build Release Twin Trails.app, install to ~/Applications/TwinTrailsDev, and launch
open Package.swift      # optional: open and run TwinTrailsApp in Xcode
make help               # list every Make target with a short description
```

If you edit `Resources/AppIcon/AppIcon.svg` and need to regenerate `Resources/AppIcon/AppIcon.icns`,
install `librsvg` first:

```bash
brew install librsvg
make icon
```

### Where builds go

| Target | Output |
|---|---|
| `make debug` | Debug `build/Twin Trails.app` |
| `make build` | Release `build/Twin Trails.app` (single-arch host build) |
| `make run` | Copies `build/Twin Trails.app` to `~/Applications/TwinTrailsDev/` and launches it |
| `make dmg` | Local universal (`arm64` + `x86_64`) ad-hoc signed `build/TwinTrails-<version>.dmg` |
| `make release-dmg` | Signed, Apple-notarized, and stapled universal DMG in `build/distribution/v<version>/<commit>/` |
| `make test`, `make headless-test`, `make benchmark-ai`, `make train-ai` | Swift Package Manager binaries in `.build/` |

`make clean` removes `build/` and `.build/` (it leaves `~/Applications/TwinTrailsDev/` untouched).

## How the code is laid out

See the [Architecture section in README.md](README.md#architecture) for the directory tree. The
boundaries that matter when you change code:

- **The engine has no UI code.** `Sources/TwinTrailsEngine/` is pure Swift 6 (`Foundation` only).
  Never import SwiftUI or AppKit there.
- **The engine is the single source of truth for rules.** Both the UI and the AI ask
  `LegalActionGenerator.legalActions(in:)` what is legal and apply moves through
  `GameReducer.apply(_:to:)`. Neither duplicates rule logic.
- **The AI plays strictly from fair observations.** Controllers in `Sources/TwinTrailsAI/` must
  only inspect `PlayerObservation`, never raw `GameState` internals (`SeededRNG`, ordered
  `wareBag`, face-down Painting tile landscapes, or opponent Mountain Town draws).
- **Zero Python and zero third-party runtime dependencies.** `Twin Trails.app` bundles only
  `TwinTrailsApp` plus `TwinTrailsUI` and `TwinTrailsAI` resources (`hrl-weights.json`).
  `TwinTrailsHeadless` and `TwinTrailsTrainer` stay outside the `.app` bundle.
- **Match logs are a deterministic replay contract.** Every JSONL log emitted by
  `HeadlessEnvironment` must replay cleanly from its logged seed through `MatchLogVerifier`
  (`TwinTrailsHeadless verify`) with zero illegal actions and matching `FinalScoreSummary`.
- **Saved matches stay backward-compatible.** New fields added to `MatchConfiguration` or saved
  state types must use `decodeIfPresent` with sensible defaults and have a legacy decode test in
  `Tests/TwinTrailsEngineTests/PersistenceAndHistoryTests.swift`.

## Tests and benchmarks

Every behavioural change needs a test using Swift Testing (`@Test`, `#expect`):

- `Tests/TwinTrailsEngineTests/` — board topology, Pilgrim/Merchant/Artist rules, Wave tile
  powers, Hot Spring, endgame scoring, and save-file persistence.
- `Tests/TwinTrailsAITests/` — observation masking invariants, forced-phase auto-stepping,
  NDJSON `serve` protocol, valid and tampered log verification, HRL network/rewards, and 5-level
  difficulty calibration.
- `Tests/TwinTrailsAppTests/` — SVG parser and bundle integrity, sound synthesis, Setup UI
  configuration, SaveStore, and Human-vs-AI session/Undo behaviour.

Run the full suite before opening a pull request:

```bash
make test
```

If you change `TwinTrailsEngine`, `TwinTrailsAI`, or `TwinTrailsHeadless`, also verify headless
replay across all Wave tile modes:

```bash
make headless-test
```

If you change the HRL architecture, difficulty calibration, or bundled weights
(`Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json`), run the multi-thousand-match ladder
benchmark and update [docs/ai-benchmarks.md](docs/ai-benchmarks.md) with the verified numbers:

```bash
make benchmark-ai
```

## Code style

- Swift 6 with strict concurrency enabled. Keep builds free of compiler warnings.
- Match the surrounding files and keep concerns cleanly separated per file.
- Do not add external Swift package dependencies without discussing it in an issue first.
- Keep SVG assets self-contained and valid for the built-in `SVGParser` (`SVGBundleIntegrityTests`
  verifies every bundled SVG).

## Commits and pull requests

- Branch from `main`. Keep each pull request focused on one change.
- Write concise, imperative commit subjects describing what changed for the player or reader.
- Confirm `make test` passes (and `make headless-test` if you touched engine, AI, or CLI code).
- Include a screenshot for macOS UI changes.
- Keep `README.md`, in-app `HelpView.swift`, and `openspec/specs/` aligned when rules or user-facing
  behaviour change.
- Record player-facing changes as bullet points under `## [Unreleased]` in [CHANGELOG.md](CHANGELOG.md).
  Those notes become the release notes when cutting a version with `make release-prepare`.

## Writing docs

Use sentence-case headings and plain language. Explain what the game or tool does from the user's
point of view, and keep release instructions aligned with [docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md).

## Releases

Maintainers cut signed and notarized universal macOS releases following
[docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md).
