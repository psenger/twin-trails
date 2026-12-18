# Spec Delta

## Purpose

Defines the native macOS SwiftUI pass-and-play user interface, match setup, interactive board and character mats, turn handoff cues, action resolution prompts, and endgame score summary for two local players sharing a Mac.

## ADDED Requirements

### Requirement: Match setup and Wave tile configuration
The system SHALL provide a native macOS setup screen allowing two local players to enter or confirm names, pick Purple/Green colors (showing which side is the Compass starting player), configure Wave tiles (Randomize sides, Pick Side A/B per tile, or Disabled), resume a saved match when available, and launch a new match.

#### Scenario: Starting a configured 2-player match
- **WHEN** players confirm colors and Wave tile mode (Random, Manual Side A/B, or Disabled) and click Start Journey
- **THEN** the application initializes the match with the selected configuration and displays the active board with the Compass-side player prompted to roll the 3 dice

#### Scenario: Resuming a saved match from setup
- **WHEN** a previously saved match exists and the user clicks Resume Saved Match
- **THEN** the application restores the exact saved board, mats, turn/pick state, and move history without resetting progress

### Requirement: Interactive three-layer board presentation
The system SHALL render the full island board in a responsive macOS window, displaying all three movement layers, meeples, Boutique tokens, Wave tile slots, and Hot Spring token, while highlighting legal destinations and hover paths when a character die is selected.

#### Scenario: Highlighting legal destinations for selected die
- **WHEN** the acting player selects an available character die
- **THEN** the board visually highlights every legal destination space or region for that character's exact movement and allows clicking a highlighted destination to move the meeple

### Requirement: Pass-and-play turn and pick handoff cues
The system SHALL clearly indicate which player is currently acting (1st Pick, 2nd Pick, 3rd Pick, or Roll) using distinct Purple/Green color framing and explicit handoff prompts whenever control switches between players.

#### Scenario: Control shifts to opponent for 2nd pick
- **WHEN** the active player finishes resolving the 1st die of a turn
- **THEN** the interface presents a clear handoff cue instructing the players to pass control to the opponent for the 2nd pick, and updates active controls to the opponent's color

#### Scenario: End of turn dice handoff
- **WHEN** the 3rd die (and any Hot Spring bonus action) finishes resolving
- **THEN** the interface indicates that the dice pass to the other player as the new active player for the next turn

### Requirement: Character mats and interactive action resolution
The system SHALL display both players' Pilgrim, Merchant, and Artist mats alongside shared dice and supply, and present focused interactive controls for optional landing actions (keeping drawn Wares, selling Wares, choosing Paint vs Gift, claiming/stealing Wave tiles, returning a Ware when Robust Merchant is stolen at 6 Wares, and spending the Hot Spring token).

#### Scenario: Resolving Mountain Town Ware draw
- **WHEN** a Merchant lands on a Mountain Town and the player chooses to resolve the space
- **THEN** the interface displays the drawn Ware tokens, lets the player select which Wares to keep up to their current storage limit, and returns unkept Wares to the bag on confirmation

#### Scenario: Resolving Artist Paint or Gift choice
- **WHEN** an Artist completes movement into a landscape region
- **THEN** the interface offers Paint (previewing the count of tiles to flip), Gift (enabled only when a legal matching face-up tile can be gifted, or sequential path selection with Inspired Artist), or Skip

### Requirement: Endgame trigger banner and final score screen
The system SHALL notify players immediately when an endgame milestone is reached (while clearly marking remaining final-turn picks) and present a final scoring summary once the turn completes.

#### Scenario: Displaying final Victory Point breakdown
- **WHEN** the final pick of the endgame turn completes
- **THEN** the application displays Faith (`Temple × Garden`), Commerce (Gold Slab value), Culture (highest uncovered Artist VP), Total VP, leftover tiebreaker coins for both players, the winning player (or shared victory), and an action to start a new match

### Requirement: Undo, Redo, and Save/Resume controls
The system SHALL provide accessible macOS toolbar and menu controls for Undo, Redo, Save Match, and Load/Resume Match during gameplay, plus automatic local save preservation so closing and reopening the app allows resuming an unfinished match.

#### Scenario: Undoing and redoing a move in the UI
- **WHEN** a player triggers Undo (`⌘Z`) and then Redo (`⇧⌘Z`) during an active match
- **THEN** the board, character mats, dice tray, and active player indicator revert and reapply smoothly to match the corresponding state snapshot

### Requirement: Dice roll and meeple animations with optional sound effects
The system SHALL animate dice rolls, meeple movement along paths, Painting tile flips, and Gold Slab conversions, and play subtle, toggleable audio cues with a mute control in the top bar.

#### Scenario: Toggling sound effects during play
- **WHEN** a player clicks the Sound On/Off toggle in the toolbar
- **THEN** audio feedback is immediately muted or enabled for subsequent dice rolls, meeple moves, coin gains, and tile flips without interrupting the active turn

### Requirement: Move history log and live Victory Point breakdown
The system SHALL display a toggleable Move History Log listing recent turns and actions in chronological order and a live Victory Point breakdown showing current Faith, Commerce, Culture, and Total VP for both players.

#### Scenario: Viewing live scores and move history mid-match
- **WHEN** a player toggles the Move Log or Live Score Breakdown view during play
- **THEN** the interface shows the full sequence of recorded moves and both players' current Faith, Commerce, Culture, and Total VP without obstructing board interaction
