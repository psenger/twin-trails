# Spec Delta

## Purpose

Defines the headless, deterministic 2-player game rules engine, turn drafting loop, character movement and action mechanics, Wave tile powers, Hot Spring repeat actions, endgame triggers, final scoring, and AI-ready legal-action seam.

## ADDED Requirements

### Requirement: Three-die draft turn sequence
The system SHALL execute every turn as a 3-die draft between the active player and the opponent using three character dice (Pilgrim, Merchant, Artist), each having faces `[1, 1, 2, 2, 3, 3]`.

#### Scenario: Standard 3-pick turn progression
- **WHEN** the active player starts a turn
- **THEN** all 3 character dice are rolled, the active player drafts and resolves 1 die, the opponent drafts and resolves 1 of the remaining 2 dice, the active player resolves the final die, and active player control passes to the opponent for the next turn

### Requirement: Universal movement and optional space resolution
The system SHALL enforce that players move only their own meeples by the exact rolled distance (adjusted only by an owned Wave tile) without revisiting any space or region within a single move, while keeping landing space effects optional except mandatory Gold Slab conversion.

#### Scenario: Exact non-backtracking movement
- **WHEN** a player selects a character die with an effective movement value of N
- **THEN** only destinations reachable in exactly N steps without entering or passing through any space or region more than once during that move are offered as legal destinations

#### Scenario: Declining an optional space effect
- **WHEN** a character finishes movement on a space with an optional action
- **THEN** the player MUST be permitted to skip the space effect and advance the turn sequence

### Requirement: Pilgrim coastal movement and occupancy skipping
The system SHALL move the Pilgrim clockwise along the outer coastal loop, counting occupied spaces as 1 step when passing through and advancing to the next unoccupied clockwise space if the final step lands on an occupied space.

#### Scenario: Pilgrim passes through an occupied space
- **WHEN** a Pilgrim moves 3 steps clockwise and step 2 is occupied by another meeple while step 3 is empty
- **THEN** the occupied space counts as step 2 and the Pilgrim lands on step 3

#### Scenario: Pilgrim lands on an occupied space and skips ahead
- **WHEN** a Pilgrim's final step lands on a space occupied by the opponent's Pilgrim or either Merchant
- **THEN** the Pilgrim immediately advances clockwise to the next unoccupied outer space and resolves that unoccupied space instead

### Requirement: Pilgrim special landing zones
The system SHALL resolve Temple, Garden, Coastal Town, Hot Spring, and Seashore effects when a Pilgrim lands on them and the player chooses to resolve the space.

#### Scenario: Advancing Temple or Garden Viewing pegs
- **WHEN** a Pilgrim resolves a Temple or Garden space
- **THEN** the player's matching Viewing peg advances by 1 step (up to 9 for Temple or 6 for Garden)

#### Scenario: Collecting coins at a Coastal Town
- **WHEN** a Pilgrim resolves a Coastal Town space
- **THEN** the player receives coins from the bank equal to the Boutique token's printed value (2, 3, or 4) without interacting with Ware tokens

#### Scenario: Claiming or stealing a Wave tile at Seashore
- **WHEN** a Pilgrim resolves a Seashore space while Wave tiles are enabled
- **THEN** the player claims 1 unclaimed Wave tile from the board onto their matching character mat, or steals 1 Wave tile from the opponent's mat if all 3 Wave tiles are already claimed; if the player already holds all 3 Wave tiles, the space has no effect

#### Scenario: Seashore space when Wave tiles are disabled
- **WHEN** a Pilgrim lands on a Seashore space in a match configured with Wave tiles disabled
- **THEN** no Wave tiles are available to claim or steal and the Seashore space resolves as a no-op

### Requirement: Hot Spring token acquisition and repeat action
The system SHALL allow a Pilgrim landing on the Hot Spring space to take the Hot Spring token from the board or opponent, and allow its holder to spend it on a future turn to repeat the just-resolved die's movement and action without rerolling.

#### Scenario: Hot Spring cannot be spent on acquisition turn
- **WHEN** a player acquires the Hot Spring token on the current turn
- **THEN** the Hot Spring repeat option MUST remain unavailable for the remainder of that same turn

#### Scenario: Spending Hot Spring on a future turn
- **WHEN** a player who started the turn holding the Hot Spring token finishes resolving any die
- **THEN** the player may return the Hot Spring token to its board space to immediately repeat that same die's exact movement value and space action with that same character without rerolling

### Requirement: Merchant movement and occupancy blocking
The system SHALL move the Merchant along interior orange trade routes (1 segment = 1 step), allowing shared occupancy in Mountain Towns while limiting Coastal Towns to 1 meeple total.

#### Scenario: Passing through an occupied Coastal Town
- **WHEN** a Merchant moves along orange routes and an intermediate Coastal Town is occupied by any meeple
- **THEN** the Merchant may pass through that Coastal Town only if a legal non-revisiting onward orange route leads to an unoccupied final destination

#### Scenario: Blocked Merchant with no legal move
- **WHEN** a Merchant has no non-revisiting orange route of exact length N ending on a Mountain Town or an unoccupied Coastal Town
- **THEN** the Merchant remains in place without moving and resolves no landing effect

### Requirement: Merchant Ware economy and mandatory Gold Slab conversion
The system SHALL allow Merchants to draw and keep Wares at Mountain Towns, sell matching Wares at Coastal Towns, and immediately convert every 10 coins held into a Gold Slab.

#### Scenario: Drawing Wares at a Mountain Town
- **WHEN** a Merchant resolves a Mountain Town numbered N (2, 3, or 4)
- **THEN** N Wares (plus 1 if holding Robust Merchant) are drawn blind from the bag, the player keeps any subset fitting within their Ware storage limit (5 standard, 6 with Robust Merchant), and all unkept Wares are returned to the bag

#### Scenario: Selling Wares at a Coastal Town
- **WHEN** a Merchant resolves a Coastal Town and sells K matching Wares from their mat
- **THEN** the player gains `K × (Boutique value + Crafty Merchant bonus)` coins and returns the K sold Wares to the bag

#### Scenario: Mandatory immediate Gold Slab conversion
- **WHEN** a player's coin total reaches or exceeds 10 at any moment (whether via Pilgrim or Merchant)
- **THEN** the system immediately deducts 10 coins per slab, places each Gold Slab on the leftmost empty slot of the player's Merchant board (`5, 10, 18, 26, 35, 45`), and never converts Gold Slabs back into coins

### Requirement: Artist movement, Paint, and Gift actions
The system SHALL move the Artist across shared borders between the 8 landscape regions (allowing both Artists in the same region) and allow the player to perform either Paint or Gift after moving, never both.

#### Scenario: Artist Paint action counts adjacent meeples and flips in reading order
- **WHEN** an Artist takes the Paint action after moving to region R
- **THEN** the system counts all other meeples (opponent Artist, both Merchants, and both Pilgrims) inside R or on any node bordering R, adds 1 if the player holds Proficient Artist, and flips that many face-down Painting tiles face up strictly left-to-right across row 1 then row 2, capped by remaining face-down tiles

#### Scenario: Artist Gift action removes matching first face-up tile
- **WHEN** an Artist without Inspired Artist takes the Gift action in region R
- **THEN** if the first face-up Painting tile in reading order matches R's landscape symbol, that tile is removed from the game to uncover the Victory Point value printed underneath

### Requirement: Double-sided Wave tile powers
The system SHALL apply all six Wave tile powers according to the sides configured at match start and keep each tile's active side fixed for the entire match.

#### Scenario: Pilgrim Wave modifiers clamp and extend distance
- **WHEN** a player moves their Pilgrim while holding Tranquil Pilgrim or Hasty Pilgrim
- **THEN** Tranquil Pilgrim reduces movement by 1 to a minimum of 1 (so rolling 1 still moves 1), and Hasty Pilgrim increases movement by 1 (`1→2, 2→3, 3→4`)

#### Scenario: Robust Merchant stolen while holding 6 Wares
- **WHEN** an opponent steals Robust Merchant from a player currently storing 6 Wares
- **THEN** that player's storage limit immediately reverts to 5 and the player MUST choose 1 stored Ware to return to the bag before play continues

#### Scenario: Inspired Artist sequential multi-region Gift
- **WHEN** an Artist holding Inspired Artist takes the Gift action after moving through an ordered path of regions (start, intermediate, end)
- **THEN** the player may gift sequential face-up Painting tiles (in reading order) matching regions visited on that move, up to 1 gift per visited region

### Requirement: Endgame trigger and full-turn completion
The system SHALL trigger the endgame immediately when either player reaches Temple 9, Garden 6, 6 Gold Slabs, or 10 gifted Painting tiles, while completing all remaining picks and Hot Spring bonus actions in the current 3-die turn.

#### Scenario: Endgame triggered on 1st or 2nd pick finishes the turn
- **WHEN** a player fills their 6th Gold Slab on the 1st pick of a turn
- **THEN** the match enters the final-turn state, the opponent still takes the 2nd pick, the active player still takes the 3rd pick (and any eligible Hot Spring bonus action), and the match ends immediately after the 3rd die resolves with no further turns

### Requirement: Final Victory Point calculation and tiebreakers
The system SHALL calculate final Victory Points as Faith (`Temple × Garden`, max 54) plus Commerce (single value above rightmost Gold Slab, max 45) plus Culture (highest uncovered Artist board value, max 40), awarding 0 points to leftover coins, unsold Wares, and ungifted tiles, and breaking ties by highest leftover coins.

#### Scenario: Tie broken by leftover coins
- **WHEN** both players finish with equal total Victory Points and Purple has 7 leftover coins while Green has 4 leftover coins
- **THEN** Purple is declared the winner; if leftover coins are also equal, the match ends in a shared victory

### Requirement: Headless engine and Phase 2 AI seam
The system SHALL expose deterministic state transitions, seeded random execution, and complete legal-action enumeration independently of any UI framework so a Phase 2 heuristic AI can evaluate states and act through the same rules engine.

#### Scenario: Reproducible match replay and legal action inspection
- **WHEN** a headless caller supplies a fixed random seed and queries legal actions for the current game state
- **THEN** the engine returns the complete set of valid actions for the acting player and produces identical resulting states when the same action sequence is applied

### Requirement: Move history logging and live score calculation
The system SHALL record a structured move log entry for every applied action and compute each player's live Faith, Commerce, Culture, and Total Victory Points at any point during the match using the same formula as final scoring.

#### Scenario: Live score updates after an action
- **WHEN** a player advances a Viewing peg, acquires a Gold Slab, or gifts a Painting tile
- **THEN** the engine appends a descriptive move log entry and immediately reflects the updated Faith, Commerce, Culture, and Total VP in the live score breakdown

### Requirement: Undo, Redo, and lossless state serialization
The system SHALL support reversible state-history navigation (Undo and Redo) and lossless JSON serialization/deserialization of the complete match state so matches can be saved and resumed identically.

#### Scenario: Undo and Redo across player actions
- **WHEN** a user invokes Undo after one or more actions and then invokes Redo
- **THEN** Undo restores the exact prior game state snapshot and Redo reapplies it; taking any new action after Undo clears the Redo stack

#### Scenario: Save and Resume round-trip fidelity
- **WHEN** an in-progress match state (including RNG state, board, mats, Wave tiles, and move log) is serialized and later deserialized
- **THEN** the restored match state equals the saved state and continues seamlessly from the exact saved phase and acting player
