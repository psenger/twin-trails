# hrl-ai-engine Specification

## Purpose

Provides a pure-Swift Hierarchical Reinforcement Learning (HRL) Manager–Worker AI architecture, an off-bundle self-play trainer across all Wave tile modes, a compact bundled weights format, and a 5-level `PlayerController` for Twin Trails.

## Requirements

### Requirement: Turn-Level Manager and Goal-Conditioned Worker Hierarchy
The AI engine SHALL decompose decision-making into a high-level Manager that selects one of four semantic Twin Trails goals (`pushFaith`, `pushCommerce`, `pushCulture`, `contestBoard`) once per player turn, and a low-level Worker that scores and selects legal actions conditioned on the player-scoped observation and active Manager goal.

#### Scenario: Manager updates goal at turn boundary
- **WHEN** a player begins their first real decision in a new turn
- **THEN** the Manager evaluates the player-scoped observation and selects one of the four semantic goals (`pushFaith`, `pushCommerce`, `pushCulture`, `contestBoard`) to guide the Worker for the remainder of that turn

#### Scenario: Worker always selects a legal action
- **WHEN** the AI controller is asked to choose an action in any non-terminal game state
- **THEN** the Worker evaluates only the enumerated legal actions for that state and returns a member of `legalActions`

### Requirement: Pure-Swift Self-Play HRL Training Pipeline
The repository SHALL include an off-bundle pure-Swift training executable that runs self-play matches across configurable episode counts (1,000+ iterations), mixes all Wave tile modes (`random`, `manual`, `disabled`), computes intrinsic goal-progress rewards for the Worker and extrinsic VP/outcome rewards for the Manager, and exports a compact JSON weights file.

#### Scenario: Train and export a valid weights file
- **WHEN** a developer runs the trainer for a configured number of episodes with an output weights path and optional verification log output
- **THEN** the trainer completes all episodes without errors, logs training progress metrics (win rate against baseline and average VP), writes a versioned JSON weights file readable by the inference library, and verifies sampled matches pass the deterministic log checker

#### Scenario: Training handles all Wave tile configurations
- **WHEN** the trainer generates self-play episodes
- **THEN** episodes sample across `random`, `manual` (covering all 6 Wave tile powers), and `disabled` Wave tile modes so the trained weights encode observations and value estimates for every Wave mode

### Requirement: Five-Level Japanese-Themed AI Difficulty Ladder
The AI engine SHALL expose five ordered difficulty levels using English/Romanized Japanese names (`Grasshopper`, `Deshi`, `Tabibito`, `Takumi`, `Sensei`) backed by the HRL policy and difficulty-calibrated action selection.

#### Scenario: Ordered difficulty calibration
- **WHEN** a caller instantiates an AI controller for each of the five difficulty levels (`Grasshopper`, `Deshi`, `Tabibito`, `Takumi`, `Sensei`)
- **THEN** every level plays legal Twin Trails moves to completion, `Grasshopper` (level 1, trivial) uses high-exploration/light play, and `Sensei` (level 5, master) uses the strongest greedy/lookahead HRL policy and outperforms `Grasshopper` over a 100-game evaluation suite

### Requirement: Self-Contained App-Bundled Inference
The AI inference library SHALL load its bundled JSON weights file at runtime with zero Python or third-party dependencies, and the macOS `.app` bundle SHALL exclude the training and headless CLI executables.

#### Scenario: Bundle Mac app without training or Python dependencies
- **WHEN** the macOS app bundle is built via the release/debug bundle script
- **THEN** the `.app` bundle contains the compiled `TwinTrailsApp` binary and the AI weights resource bundle, and does not contain the trainer binary, headless CLI binary, or any Python runtime
