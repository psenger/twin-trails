# Tasks

## 1. Engine Types & Package Scaffolding

- [x] 1.1 Add `AIDifficulty` (5 ordered levels: `grasshopper`, `deshi`, `tabibito`, `takumi`, `sensei`) and backward-compatible controller/difficulty fields to `PlayerControllerKind` and `MatchConfiguration` in `Sources/TwinTrailsEngine/Types.swift` and `Sources/TwinTrailsEngine/MatchHistory.swift`, and verify legacy Phase 1 JSON saves decode cleanly via unit tests in `Tests/TwinTrailsEngineTests/PersistenceAndHistoryTests.swift`.
- [x] 1.2 Update `Package.swift` to add `TwinTrailsAI` (library with `Resources/Weights`), `TwinTrailsHeadless` (executable), `TwinTrailsTrainer` (executable), `TwinTrailsAITests` (test target), and wire `TwinTrailsUI` to depend on `TwinTrailsAI`; verify `swift build` succeeds for all targets.

## 2. Phase 1 — Headless Environment, Observation Masking, Protocol & Verifier

- [x] 2.1 Implement `PlayerObservation` and `ObservationEncoder` in `Sources/TwinTrailsAI/` masking `rng`, `wareBag` order, and face-down Painting tile landscapes while exposing all public board and player features; verify masking invariants with unit tests in `Tests/TwinTrailsAITests/`.
- [x] 2.2 Implement `HeadlessEnvironment` and structured JSONL `MatchLogWriter` in `Sources/TwinTrailsAI/` that auto-steps forced single-action phases (`.rollDice` and single-destination moves) for the deciding player while recording every raw `GamePhase` step verbatim; verify auto-stepping and verbatim logging with unit tests.
- [x] 2.3 Implement `MatchLogVerifier` in `Sources/TwinTrailsAI/` to replay any JSONL match log from its logged seed through `LegalActionGenerator` and `GameReducer`, asserting zero illegal actions and matching `FinalScoreSummary`; verify both valid logs pass and tampered action/winner logs fail in `Tests/TwinTrailsAITests/`.
- [x] 2.4 Implement `BaselineBot` (random and heuristic `PlayerController`s) and the `TwinTrailsHeadless` CLI (`simulate`, `serve` NDJSON protocol, `verify` subcommands) supporting all `WaveTileMode` settings (`random`, `manual`, `disabled`), explicit/sequential seeds, and `compassPlayer`; verify 100+ simulated matches across all Wave modes pass `TwinTrailsHeadless verify` and NDJSON `serve` tests pass.

## 3. Phase 2 — Pure-Swift HRL Architecture, Trainer & 5-Level AI Controller

- [x] 3.1 Implement `ManagerGoal` (`pushFaith`, `pushCommerce`, `pushCulture`, `contestBoard`), `ActionFeatureEncoder`, `IntrinsicRewardCalculator`, and compact pure-Swift MLP inference (`HRLNetwork` + versioned `HRLWeights` JSON codec) in `Sources/TwinTrailsAI/`; verify forward pass determinism, serialization round-trip, and reward calculations with unit tests.
- [x] 3.2 Implement `HRLPlayerController` in `Sources/TwinTrailsAI/` supporting turn-level Manager goal selection, goal-conditioned Worker legal-action scoring, bundled weights loading, and the 5 calibrated difficulty tiers (`Grasshopper`, `Deshi`, `Tabibito`, `Takumi`, `Sensei`, with public-information-only lookahead on `Sensei`); verify every tier plays legal complete matches across all Wave tile modes in `Tests/TwinTrailsAITests/`.
- [x] 3.3 Implement the pure-Swift self-play HRL trainer in `Sources/TwinTrailsTrainer/` with two-stage training (Worker intrinsic pre-training followed by alternating Manager/Worker A2C self-play across `random`, `manual`, and `disabled` Wave tile modes) and optional JSONL verification log output; verify a fast smoke training run completes, writes valid JSON weights, and passes `MatchLogVerifier`.
- [x] 3.4 Run `TwinTrailsTrainer` (in release build) for 2,000+ self-play episodes to generate and commit `Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json`, verify `Sensei` significantly outperforms `Grasshopper` and random baseline over 100 evaluation games across all Wave tile modes, and verify sampled match logs pass `TwinTrailsHeadless verify`.

## 4. Phase 3 — macOS Setup & Gameplay AI UI Integration

- [x] 4.1 Update `Sources/TwinTrailsUI/SetupView.swift` to add a `Human | AI` segmented switch on each player card (`Purple` and `Green`) and a 5-level Romanized Japanese difficulty dropdown (`Grasshopper — Trivial` through `Sensei — Master`) when `AI` is selected; verify default setup stays `Human` vs `Human` and UI tests cover configuration creation.
- [x] 4.2 Update `Sources/TwinTrailsUI/GameSessionViewModel.swift`, `Sources/TwinTrailsUI/DiceDraftAndActionView.swift`, and `Sources/TwinTrailsUI/IslandBoardView.swift` to automatically pace and execute AI turns via `HRLPlayerController`, suppress Pass-the-Mac handoffs for AI turns (and single-human matches), display an AI acting status banner while blocking human clicks, and cancel/rewind cleanly on Undo or Return to Setup; verify behavior in `Tests/TwinTrailsAppTests/SessionAndPersistenceUITests.swift`.

## 5. End-to-End Verification & App Bundle Check

- [x] 5.1 Run full `make test` and `make build`, inspect `build/Twin Trails.app/Contents/` to verify `TwinTrailsAI`'s weights bundle is embedded and neither `TwinTrailsHeadless`, `TwinTrailsTrainer`, nor Python is bundled, and add Makefile convenience targets (`headless-test`, `train-ai`) if helpful.
