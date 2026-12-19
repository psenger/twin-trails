# Design

## Context

`TwinTrailsEngine` is already a pure Swift 6, `Foundation`-only deterministic rules engine with `SeededRNG`, `GameState`, `LegalActionGenerator`, `GameReducer`, and a `PlayerController` protocol seam (see `proposal.md` for motivation and capabilities). The macOS app (`TwinTrailsApp` + `TwinTrailsUI`) bundles cleanly via `scripts/bundle-app.sh` using `swift build --product TwinTrailsApp` and copies all built SwiftPM `.bundle` resource bundles into `Twin Trails.app/Contents/Resources/`.

This design executes the work in three cleanly separated phases inside one Swift Package:
1. **Phase 1**: Headless CLI (`TwinTrailsHeadless`), fair observation encoder, NDJSON `serve` protocol, batch `simulate`, and deterministic JSONL `verify` log checker.
2. **Phase 2**: Pure-Swift HRL Manager–Worker library (`TwinTrailsAI`) with 5-level `AIDifficulty`, plus an off-bundle pure-Swift self-play trainer (`TwinTrailsTrainer`) that trains across all `WaveTileMode` settings and exports bundled JSON weights.
3. **Phase 3**: macOS Setup & gameplay UI (`TwinTrailsUI`) supporting Human/AI switches, the 5-level Japanese-themed difficulty dropdown, smooth AI turn pacing, and backward-compatible saves.

## Goals / Non-Goals

**Goals:**
- Keep `Twin Trails.app` 100% pure Swift with zero Python or third-party dependencies, excluding `TwinTrailsHeadless` and `TwinTrailsTrainer` from the app bundle.
- Guarantee zero illegal AI moves and verifiable match winners via deterministic seed-and-action replay verification (`verify`).
- Train the HRL Manager–Worker model fast in memory on macOS (1,000+ self-play matches in seconds/minutes) across `random`, `manual`, and `disabled` Wave tile modes.
- Deliver 5 clearly differentiated, Japanese-themed AI difficulty levels (`Grasshopper`, `Deshi`, `Tabibito`, `Takumi`, `Sensei`) usable directly from `SetupView`.

**Non-Goals:**
- External Python/PyTorch training scripts (pure Swift replaces them while the NDJSON `serve` protocol remains language-agnostic for external test harnesses).
- Changing core Twin Trails board rules, scoring tables, or SVG artwork.
- Online multiplayer or iOS targets.

## Decisions

### 1. Multi-Target Swift Package Layout
- **Decision**: Add three new targets and one test target to `Package.swift`:
  - `TwinTrailsAI` (library, depends on `TwinTrailsEngine`, `resources: [.copy("Resources/Weights")]`): Fair observation encoder, HRL Manager & Worker inference, `HRLWeights` JSON codec, 5-level `HRLPlayerController`, and `BaselineBot` (random/heuristic) for evaluation.
  - `TwinTrailsHeadless` (executable, depends on `TwinTrailsEngine`, `TwinTrailsAI`): CLI with `simulate`, `serve`, and `verify` subcommands.
  - `TwinTrailsTrainer` (executable, depends on `TwinTrailsEngine`, `TwinTrailsAI`): Self-play HRL trainer exporting `Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json` and emitting optional verification logs.
  - `TwinTrailsAITests` (test target): Tests for observation masking, forced-phase auto-stepping, NDJSON protocol, log verification (valid & tampered), HRL Manager/Worker inference, training convergence smoke test, and 5-level difficulty ordering.
  - `TwinTrailsUI` adds a dependency on `TwinTrailsAI` (not on `TwinTrailsHeadless` or `TwinTrailsTrainer`).
- **Rationale**: `scripts/bundle-app.sh` builds only `--product TwinTrailsApp`, so `TwinTrailsHeadless` and `TwinTrailsTrainer` never enter `Twin Trails.app`, while `TwinTrailsAI`'s weights bundle is automatically copied into `Contents/Resources/`.
- **Alternatives Considered**:
  - *Python + PyTorch trainer over NDJSON*: Slower due to IPC serialization, requires installing PyTorch (absent on this Mac), and adds multi-language maintenance.

### 2. Environment Interface, Forced-Phase Auto-Stepping & Fair Partial Observability
- **Decision**: Create `HeadlessEnvironment` (in `TwinTrailsAI` so both `TwinTrailsHeadless` and `TwinTrailsTrainer` share the exact same stepping semantics):
  - **Auto-stepped forced phases**: Whenever `state.phase` is `.awaitingRoll` (only legal action: `.rollDice`) or `.awaitingDestination` with `legalActions.count == 1` (Pilgrim's deterministic clockwise destination, or single-path Merchant/Artist), `HeadlessEnvironment` applies the forced action automatically before yielding the next decision point.
  - **Verbatim logging**: Every single applied action — both auto-stepped and player-chosen — produces a `MatchLogRecord` (one JSON line in JSONL) containing `stepIndex`, `turn`, `pickIndex`, `phaseBefore`, `actor`, `wasForced`, `action`, `scoreDeltaPurple`, `scoreDeltaGreen`, `phaseAfter`, and a concise human-readable `explanation`. Line 0 of every JSONL file is a `matchHeader` (`schemaVersion`, `seed`, `configuration`, `purplePolicy`, `greenPolicy`), and the final line is a `matchFooter` (`totalSteps`, `totalTurns`, `endgameTriggerReason`, `finalScoreSummary`).
  - **Deterministic verifier (`MatchLogVerifier`)**: Reconstructs `GameState.newMatch(configuration:)` from `matchHeader` (with its exact `seed`), replays every logged `action` through `LegalActionGenerator.legalActions(in:)` + `GameReducer.apply(_:to:)`, asserts the action was in `legalActions`, asserts the final state is `.gameOver`, and asserts `FinalScoreSummary` matches `matchFooter` byte-for-byte.
  - **Fair Player Observation (`PlayerObservation`)**: Exposes only what a human player can legally observe:
    - Acting player color, turn number, pick index, current phase, dice values & used flags, endgame-triggered flag.
    - Both players' visible positions (Pilgrim coastal node, Merchant node, Artist region), Temple & Garden tracks, coins, Gold Slabs, held Wares (public on mats), visible Painting tile states (only `.faceUp` and `.gifted` reveal `landscape`; `.faceDown` tiles expose only `.faceDown` without `landscape`!).
    - Public board state: Boutique assignments, Wave tile powers & owners, Hot Spring owner & eligibility, remaining Gold Slabs in bank, and Ware bag **remaining count** (plus public deduction counts of remaining Wares by type, NOT draw order).
    - Omits `SeededRNG` state and `wareBag` ordering entirely.
- **Alternatives Considered**:
  - *Exposing raw `GameState` to the AI*: Lets the AI cheat by reading `wareBag.last` and face-down painting tiles.

### 3. Pure-Swift HRL Architecture (Options Framework: Turn-Level Manager + Goal-Conditioned Worker)
- **Decision**: Implement an Options-Framework HRL architecture tailored to Twin Trails' turn structure and variable discrete legal action sets:
  - **Four Semantic Manager Goals (`ManagerGoal`)**:
    1. `pushFaith`: Advance Pilgrim Temple/Garden tracks (`templeTrack * gardenTrack`).
    2. `pushCommerce`: Acquire Wares, earn coins, and forge Gold Slabs.
    3. `pushCulture`: Flip face-down Paintings and gift face-up Paintings.
    4. `contestBoard`: Claim/steal Wave tiles, claim/use Hot Spring, or occupy high-value Coastal Towns / block opponent.
  - **Manager Policy (High-Level Meta-Controller)**:
    - **Cadence**: Selects `ManagerGoal` once per turn at the player's first decision point in a new `turnNumber` (or when a match starts). Control returns to the Manager when `turnNumber` advances (or the match ends).
    - **Model**: Compact 2-layer MLP (`obsDim -> 64 (ReLU) -> 4` logits + state value head `V_M(s)`), implemented in pure Swift using `Accelerate`/fast contiguous `[Float]` arrays so inference takes <0.05 ms.
    - **Extrinsic Reward**: Accumulated VP margin delta `(myVP_end - oppVP_end) - (myVP_start - oppVP_start)` over the turn, plus terminal win/loss/tie reward (`+1.0` win, `-1.0` loss, `0.0` tie, scaled with VP margin).
  - **Worker Policy (Low-Level Goal-Conditioned Action Scorer)**:
    - **Why Action-Feature Scoring (State + Goal + Action Embedding)**: Twin Trails has variable-length legal action lists (e.g., `moveMerchant(path:)` or `keepDrawnWares(indices:)` have different sizes each phase). Instead of a huge sparse fixed output vector with invalid actions, the Worker encodes `(playerObservation, oneHot(goal), actionFeatures(state, action))` into a compact fixed feature vector and scores each legal action `a` via a 2-layer MLP (`workerInputDim -> 64 (ReLU) -> 1` logit), then applies softmax over `legalActions`!
    - **Guaranteed Legality**: Because logits are computed strictly over `LegalActionGenerator.legalActions(in: state)`, the Worker can NEVER output an illegal action.
    - **Action Features (`ActionFeatureEncoder`)**: Extracts fast, deterministic, rule-grounded features for each candidate `GameAction` (action kind, character, destination space type, expected VP delta, expected Faith/Commerce/Culture progress, coin/slab delta, Ware match quality, Wave tile / Hot Spring acquisition, opponent blocking signal, skip indicator).
    - **Intrinsic Reward (`IntrinsicRewardCalculator`)**: Fast, deterministic reward computed from `(stateBefore, stateAfter, activeGoal)`:
      - `pushFaith`: Rewards Temple/Garden advances and Faith VP increases.
      - `pushCommerce`: Rewards Ware acquisition matching high-value Boutiques, coin gains, and Gold Slab conversions.
      - `pushCulture`: Rewards face-up Painting flips and Painting gifts / Culture VP increases.
      - `contestBoard`: Rewards claiming/stealing Wave tiles, claiming/spending Hot Spring, and denying opponent high-value spaces.
      - Plus small extrinsic VP delta shaping (`0.25 * vpDelta`) so the Worker never throws away free points.
  - **Training Algorithm & Non-Stationarity Mitigation (`TwinTrailsTrainer`)**:
    - **Algorithm**: Advantage Actor-Critic (A2C / REINFORCE with value baseline and entropy regularization) trained via self-play + opponent pool (current policy vs. past checkpoint snapshots + baseline bots) across all `WaveTileMode`s (`random`, `manual`, `disabled`).
    - **Non-Stationarity Mitigation**: Two-stage curriculum inside the trainer:
      1. *Stage 1 (Worker Pre-Training)*: Sample random/balanced `ManagerGoal`s each turn while training the Worker on intrinsic goal rewards so all 4 skills become competent first.
      2. *Stage 2 (Alternating Manager + Worker Self-Play)*: Freeze Worker while training Manager on extrinsic turn/win rewards, then alternate fine-tuning phases with lower learning rate and a frozen opponent checkpoint pool.
    - **Weights Artifact**: Serialized as versioned JSON (`Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json`, ~150–300 KB) containing both Manager and Worker layer weights plus training metadata (episodes, seed, win rate).

### 4. Five-Level Japanese-Themed AI Difficulty Ladder
- **Decision**: Define `AIDifficulty: String, Codable, CaseIterable, Hashable, Sendable, Identifiable` in `TwinTrailsEngine`:
  1. `.grasshopper` — `"Grasshopper"` (Subtitle/tier: `"Trivial"`) — Light humor! High softmax temperature (`τ = 2.5`) + 45% random legal exploration (biased away from pure no-op stalls so games finish briskly).
  2. `.deshi` — `"Deshi"` (`"Novice"`) — Higher temperature (`τ = 1.4`) + 20% exploration.
  3. `.tabibito` — `"Tabibito"` (`"Traveler"`) — Moderate temperature (`τ = 0.75`) using the trained HRL Manager–Worker policy.
  4. `.takumi` — `"Takumi"` (`"Artisan"`) — Low temperature (`τ = 0.25`) greedy-leaning HRL policy.
  5. `.sensei` — `"Sensei"` (`"Master"`) — Deterministic argmax (`τ -> 0`) HRL policy enhanced with 1-pick tactical rollout/value lookahead over top candidate actions using the trained value head (using only public info, never peeking at hidden `wareBag` order or face-down tiles).
- **Rationale**: All 5 levels share the single compact trained weights file (zero bundle bloat) while producing clearly separated, verifiable win-rate tiers.

### 5. macOS Setup & Gameplay UI Integration
- **Decision**:
  - Extend `MatchConfiguration` in `Sources/TwinTrailsEngine/Types.swift` with:
    - `purpleController: PlayerControllerKind` (default `.human`)
    - `greenController: PlayerControllerKind` (default `.human`)
    - `purpleAIDifficulty: AIDifficulty` (default `.tabibito`)
    - `greenAIDifficulty: AIDifficulty` (default `.tabibito`)
    - Update `PlayerControllerKind` to `.human` and `.ai` (decoding legacy `"heuristicAI"` safely as `.ai` and missing fields as `.human`).
  - In `SetupView`: Add a segmented `Human | AI` toggle on each player card (`Purple` and `Green`). When `AI` is selected for a player, show a native SwiftUI `Picker` dropdown menu listing all 5 levels (`Grasshopper — Trivial`, `Deshi — Novice`, `Tabibito — Traveler`, `Takumi — Artisan`, `Sensei — Master`).
  - In `GameSessionViewModel`:
    - Track `aiTask: Task<Void, Never>?` and `isAITurn: Bool`.
    - Whenever `state.currentActor` is AI-controlled (after match start, load, or any action), launch an async task that waits for any active dice/meeple animation plus a short readable beat (~0.45s), queries `HRLPlayerController.chooseAction(in:legalActions:)`, and calls `perform(action)`.
    - **Handoff prompts**: Show Pass-the-Mac handoff ONLY when BOTH players are `.human` and `currentActor` switches. Never show a handoff screen for an AI player or in a 1-Human vs 1-AI match.
    - **Undo**: Cancel `aiTask` first. In a Human vs AI match, rewind `undoStack` back to the most recent state where `currentActor` is `.human` (if available) so Undo never gets immediately overwritten by the AI re-playing the exact same step.
    - **Board/Dice lockout**: While `viewModel.isCurrentActorAI` is true, disable interactive board clicks and show an AI status banner (`"\(name) (\(difficulty.displayName)) is thinking…"`) in `DiceDraftAndActionView`.

## Risks / Trade-offs

- **[Training wall-clock time on CPU]** → Keep MLP dimensions compact (`obsDim -> 64 -> 4` and `workerDim -> 64 -> 1`), compile `TwinTrailsTrainer` in `-c release` mode, and support `--episodes N` so quick smoke runs (e.g. 500–2,000 episodes) finish in seconds and full training runs (e.g. 5,000–10,000 episodes) run comfortably in a couple of minutes.
- **[Sensei 1-ply lookahead accidentally leaking hidden state]** → When `Sensei` evaluates candidate actions via lookahead, evaluate strictly on deterministic state transitions (or expected value over public Ware bag counts) without inspecting `wareBag.last` or face-down Painting landscapes.
- **[AI vs AI infinite UI loop if user sets both players to AI]** → Support AI vs AI cleanly as a watchable demo with `Task.isCancelled` checks when returning to Setup, loading a game, or closing the window.
- **[Save file compatibility]** → Use `decodeIfPresent` with `.human` / `.tabibito` defaults in `MatchConfiguration.init(from:)` and add unit tests loading Phase 1 JSON fixtures.
