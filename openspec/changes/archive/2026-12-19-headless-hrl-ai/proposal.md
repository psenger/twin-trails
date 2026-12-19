# Proposal

## Why

Twin Trails currently ships as a 2-player local pass-and-play macOS app with a headless Swift rules engine (`TwinTrailsEngine`), but it lacks a headless runner, machine-verifiable play logs, and an AI opponent. Adding a phased pure-Swift headless runner, a Hierarchical Reinforcement Learning (HRL) training and inference stack, and a 5-level AI opponent picker lets us train and verify an AI across thousands of iterations independently of the Mac app while shipping a self-contained native macOS `.app` bundle with zero Python runtime dependencies.

## What Changes

- **Phase 1 — Headless Runner, External Protocol & Match Verification**:
  - Add a pure-Swift headless executable (`TwinTrailsHeadless`) supporting batch simulation (`simulate`), an interactive NDJSON `stdin`/`stdout` environment protocol (`serve`), and a deterministic replay log checker (`verify`).
  - Auto-step forced single-action phases (`.rollDice` and Pilgrim single-destination moves) for AI decision loops while recording every raw `GamePhase` transition verbatim in JSONL match logs.
  - Enforce fair partial observability for AI observations (masking `rng` state, `wareBag` order, and face-down Painting landscapes) while recording the match seed and action sequence so the verifier can prove zero illegal moves and confirm the true winner.
  - Support all `WaveTileMode` settings (`random`, `manual`, `disabled`), explicit/sequential seeds, and `compassPlayer` configuration.
- **Phase 2 — Pure-Swift HRL Architecture, Training Loop & 5-Level `PlayerController`**:
  - Add a pure-Swift `TwinTrailsAI` library target (bundled with `Twin Trails.app`) implementing a Manager–Worker HRL policy using the Options Framework: a turn-level Manager selecting from 4 semantic Twin Trails goals (`pushFaith`, `pushCommerce`, `pushCulture`, `contestBoard`) and a goal-conditioned Worker selecting concrete `GameAction`s.
  - Add a separate pure-Swift `TwinTrailsTrainer` executable target (excluded from `Twin Trails.app`) that runs thousands of fast in-memory self-play matches across all `WaveTileMode` settings, trains the Manager and Worker policies, validates matches through the deterministic verifier, and exports a compact JSON weights file into `TwinTrailsAI` resources.
  - Expose 5 AI difficulty levels via `AIDifficulty` with English/Romanized Japanese names: `Grasshopper` (Trivial), `Deshi` (Novice), `Tabibito` (Traveler), `Takumi` (Artisan), and `Sensei` (Master).
- **Phase 3 — macOS App Human/AI Setup & Gameplay Integration**:
  - Extend `MatchConfiguration` (backward-compatible `Codable`) to record each player's controller kind (Human or AI) and selected `AIDifficulty`.
  - Add a Human / AI switch and a 5-level Japanese-themed difficulty dropdown menu to each player card in `SetupView`.
  - Update `GameSessionViewModel` and `DiceDraftAndActionView` to execute AI turns automatically with smooth animation pacing, hide Pass-the-Mac handoff banners for AI actors, disable human board/dice interaction while the AI acts, and keep Undo/Redo and Save/Resume working cleanly.

## Capabilities

### New Capabilities
- `headless-simulation-protocol`: Headless CLI runner (`simulate`, `serve`, `verify`), forced-phase auto-stepping, fair player-scoped observation encoding, NDJSON external environment protocol, and deterministic JSONL play log verification.
- `hrl-ai-engine`: Pure-Swift Manager–Worker HRL inference library (`TwinTrailsAI`), off-bundle self-play HRL trainer (`TwinTrailsTrainer`), compact bundled JSON weights format, and 5-level `AIDifficulty` `PlayerController` implementation.
- `solo-ai-play-ui`: macOS Setup controls for Human vs AI selection with a 5-level Romanized Japanese difficulty menu, AI turn orchestration with animation pacing, and AI-aware handoff/undo/save handling.

### Modified Capabilities
<!-- None: no main specs exist under openspec/specs/ yet. -->

## Impact

- **Swift Package (`Package.swift`)**: Adds `TwinTrailsAI` (library with bundled `Resources/Weights`), `TwinTrailsHeadless` (executable), `TwinTrailsTrainer` (executable), and corresponding unit/integration test targets (`TwinTrailsAITests`).
- **Engine (`Sources/TwinTrailsEngine`)**: Extends `PlayerControllerKind` / `MatchConfiguration` (with backward-compatible decoding defaults) and adds `AIDifficulty` without altering core Twin Trails game rules.
- **UI (`Sources/TwinTrailsUI`)**: Depends on `TwinTrailsAI`; updates `SetupView`, `GameSessionViewModel`, and `DiceDraftAndActionView` for Human/AI selection and AI turn execution.
- **App Bundling (`scripts/bundle-app.sh`)**: Continues building only `--product TwinTrailsApp`, automatically copying `TwinTrailsAI`'s weights resource bundle while keeping `TwinTrailsHeadless` and `TwinTrailsTrainer` out of `Twin Trails.app`.
- **External Dependencies**: Zero third-party or Python dependencies.
