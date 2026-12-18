# Proposal

## Why

**Twin Trails: A Journey for Two** delivers a tactile, original Japanese woodblock-inspired macOS pass-and-play board game featuring asymmetrical three-character gameplay. Built natively with SwiftUI and custom SVG artwork, two local players share a Mac across a complete match—while establishing a clean headless rules engine ready for a Phase 2 heuristic AI opponent.

## What Changes

- Introduce a native macOS SwiftUI application (**Twin Trails: A Journey for Two**) built with Swift 6 for macOS.
- Implement a balanced, original Japanese-inspired island board topology preserving all three superimposed movement layers (coastal perimeter loop, interior orange trade network, and 8 bordered landscape regions) and their exact node-to-region adjacency relationships.
- Implement the complete deterministic 2-player rules engine: 3-die draft turn loop, Pilgrim/Merchant/Artist movement and occupancy rules, Boutique/Ware economy and mandatory 10-coin Gold Slab conversions, Artist Paint/Gift actions with reading-order tile flipping, Hot Spring repeat-action token, all 6 double-sided Wave tile powers (with Random, Manual, or Disabled setup modes), endgame triggers with full-turn completion, live and final Victory Point scoring with tiebreakers, structured move history logging, and serializable Undo/Redo & Save/Resume state snapshots.
- Deliver a polished native macOS pass-and-play experience with clear turn/pick handoff prompts, dice roll and meeple movement animations with optional toggleable sound effects, a live Victory Point breakdown, a move history log, Undo/Redo, and Save/Resume match support.
- Design a pure, UI-independent game engine boundary (`GameState`, `LegalMoveGenerator`, `ActionReducer`, `PlayerController` seam) so Phase 2 heuristic AI opponents can evaluate states and submit legal actions without refactoring UI or rules logic.
- Assemble an original Japanese-inspired SVG asset library covering the island board, character meeples, custom dice, Boutique/Ware tokens, Painting tiles, Wave tiles, Hot Spring token, Coins, Gold Slabs, and board/mat iconography, rendered crisply in macOS.
- Deliver an in-app illustrated Help & Rules viewer plus a richly illustrated project `README.md` with dedicated documentation assets.

## Capabilities

### New Capabilities
- `board-topology`: Three-layer island graph definition, node-to-region adjacency rules, starting positions, and deterministic/randomized game setup for Boutiques, Wares, Hot Spring, and Wave tiles.
- `rules-engine`: Headless, deterministic 2-player game state machine enforcing 3-die drafting, character movement/occupancy, landing zone actions, Wave tile modifiers, Hot Spring bonus actions, Gold Slab exchanges, endgame triggers, final scoring, and a legal-action API seam for future AI players.
- `pass-and-play-ui`: Native macOS SwiftUI interface for local two-player pass-and-play, including match setup, interactive board and character mats, dice drafting, clear player handoff prompts between picks and turns, and endgame scoring summary.
- `svg-visual-assets`: Original Japanese-inspired SVG artwork set for all board layers, tokens, meeples, dice, tiles, and UI icons, bundled and rendered natively on macOS.
- `help-and-documentation`: In-app illustrated rules & quick-reference help experience and updated project `README.md` accompanied by dedicated visual documentation assets.

### Modified Capabilities
<!-- None: greenfield repository with no existing specifications. -->

## Impact

- **New Project Structure**: Creates a Swift Package / Xcode macOS app structure (`TwinTrailsEngine` pure Swift library + `TwinTrailsApp` SwiftUI macOS target + unit/UI tests), SVG asset catalog/bundle resources, and documentation assets under `docs/assets/`.
- **Updated Files**: Replaces the placeholder `README.md` with full project documentation, screenshots/diagrams, rules overview, and build/run instructions.
- **External Dependencies**: Zero third-party runtime dependencies required; targets native macOS SwiftUI/AppKit/Foundation and Swift Testing / XCTest.
- **Phase 2 Readiness**: Explicitly defers the heuristic AI player and solo mode to a subsequent Phase 2 change while locking in the engine's headless action and state-inspection interfaces now.
