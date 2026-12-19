# solo-ai-play-ui Specification

## Purpose

Adds native macOS Setup and gameplay controls so players can configure either or both travelers as Human or AI with a 5-level Japanese-themed difficulty selector and play smoothly against the trained HRL AI.

## Requirements

### Requirement: Setup Screen Human vs AI Toggle and 5-Level Difficulty Dropdown
The Setup screen SHALL display a Human / AI selector for each player (Purple and Green) and, when AI is selected for a player, display a dropdown menu offering the five English/Romanized Japanese difficulty levels from Trivial to Master.

#### Scenario: Select AI opponent and difficulty on Setup screen
- **WHEN** a user toggles Green (or Purple) from `Human` to `AI` on the Setup screen
- **THEN** a difficulty dropdown menu appears showing all five ordered levels (`Grasshopper`, `Deshi`, `Tabibito`, `Takumi`, `Sensei`) with clear skill labels, and starting the journey stores that configuration in the match

#### Scenario: Default setup preserves two-player pass-and-play
- **WHEN** a user opens the Setup screen without changing player controller toggles
- **THEN** both Purple and Green default to `Human`, preserving local pass-and-play behavior

### Requirement: Automated AI Turn Execution and Handoff Suppression
During an active match, the macOS app SHALL automatically execute turns for AI-controlled players with visible animation pacing, suppress Pass-the-Mac handoff banners for AI actors, and block human board/dice inputs while an AI actor is acting.

#### Scenario: Human vs AI match executes AI turns automatically
- **WHEN** control passes from a Human player to an AI player (including Pick 2 of a 3-die turn, a new turn roll, or a Robust Merchant overflow discard)
- **THEN** no Pass-the-Mac handoff overlay blocks the AI, the action banner indicates the AI traveler and difficulty level are acting, the AI performs each legal action with existing dice and meeple animations, and control returns to the Human player without an unnecessary pass prompt when only one Human is playing

#### Scenario: Undo in a Human vs AI match
- **WHEN** a Human player triggers Undo during a Human vs AI match
- **THEN** the session cancels any pending AI task and rewinds history back to the Human player's previous decision state so the Human can choose a different action

### Requirement: Backward-Compatible Match Configuration Persistence
Saved match files and autosaves SHALL persist each player's controller type (Human or AI) and AI difficulty level, while continuing to decode older Phase 1 save files cleanly.

#### Scenario: Load a legacy Phase 1 saved match
- **WHEN** the app decodes a `.twintrails.json` match file created before AI controller fields existed
- **THEN** decoding succeeds with both Purple and Green defaulting to `Human`
