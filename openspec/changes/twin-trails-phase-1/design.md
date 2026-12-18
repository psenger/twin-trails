# Design

## Context

Twin Trails is a greenfield native macOS board game repository (see [proposal.md](./proposal.md) for motivation and capability scope). The development environment has Swift 6 / Xcode available natively on macOS, and Phase 2 will add a heuristic AI opponent that plays full 2-player rules against a human without rewriting engine logic.

## Goals / Non-Goals

**Goals:**
- Separate pure, deterministic Swift 6 rules logic (`TwinTrailsEngine`) from SwiftUI macOS presentation (`TwinTrailsApp`) so Phase 2 heuristic AI can run fast headless rollouts and evaluate legal actions directly.
- Author one canonical, rotationally balanced 3-layer island board graph whose geometric coordinates drive both movement/border-incidence rules and interactive SVG overlays.
- Keep all artwork as clean, standalone, original Japanese-inspired `.svg` files bundled with the app and reusable in in-app Help and `README.md`, rendered crisply at Retina scale with zero third-party runtime dependencies.
- Deliver a tactile local pass-and-play macOS UI with unmistakable Purple/Green active-player and handoff cues, full Wave tile configuration (Random / Pick Sides / Disabled), Undo/Redo and JSON Save/Resume, smooth SwiftUI animations with toggleable sound effects, a live VP breakdown, and a structured move history log.

**Non-Goals:**
- Heuristic AI opponent and solo mode (deferred to Phase 2).
- Online multiplayer, Game Center networking, or iOS/iPadOS targets.

## Decisions

### 1. Swift Package Manager Multi-Target Architecture (`TwinTrailsEngine` + `TwinTrailsApp`)
- **Decision**: Organize the repository as a Swift 6 package (`Package.swift`, targeting `macOS(.v14)`) with:
  - `TwinTrailsEngine` (library target): Pure Swift (`Foundation` only), `Sendable` immutable value types (`GameState`, `BoardTopology`, `GameAction`, `GamePhase`, `LegalActionGenerator`, `GameReducer`, `SeededRNG`, `PlayerController` seam).
  - `TwinTrailsApp` (executable target): SwiftUI + AppKit macOS desktop app consuming `TwinTrailsEngine` and bundling SVG resources via `.copy("Resources/SVG")`.
  - `TwinTrailsEngineTests` (test target): Comprehensive unit & property-style tests using Swift Testing / XCTest verifying every rule, edge case, and seeded replay determinism.
  - A helper script `scripts/bundle-app.sh` to wrap the built executable into a double-clickable `Twin Trails.app` bundle for local macOS launching, while `Package.swift` opens natively in Xcode and builds/tests directly via `swift build` / `swift test` / `swift run`.
- **Alternatives Considered**:
  - *Standalone `.xcodeproj` only*: Harder to maintain cleanly in VCS and slower to test headlessly from CLI.
  - *Tauri or Electron*: Adds Node/Rust runtime overhead when native SwiftUI + Swift 6 is available and preferred.

### 2. Authoritative 3-Layer Island Board Topology
- **Decision**: Encode a mathematically planar, 180°-symmetric original island topology in `BoardTopology.standard` with normalized `[0, 1] × [0, 1]` coordinates matching the master board SVG `viewBox="0 0 1200 760"`:
  - **8 Landscape Regions (`R0`–`R7`)**: 2 Mountain (`R0`, `R4`), 2 Waterfall (`R1`, `R5`), 2 Bamboo (`R2`, `R6`), 2 Moon (`R3`, `R7`), arranged as West/East caps (`R0`, `R4`) plus 3 North (`R1`, `R2`, `R3`) and 3 South (`R7`, `R6`, `R5`) bands. Adjacency is strictly shared-edge (`R1` and `R6`, or `R2` and `R5`, meeting only at an interior Mountain Town vertex are NOT adjacent).
  - **4 Interior Mountain Towns (`M0`–`M3`)**: Spine `M0—M1—M2—M3` with Ware draw values `M0=2, M1=3, M2=4, M3=3`.
  - **8 Coastal Towns (`C0`–`C7`)**: Spaced clockwise around the coastline; every Coastal Town connects via an orange spoke to its nearest Mountain Town (`C0/C7—M0`, `C1/C6—M1`, `C2/C5—M2`, `C3/C4—M3`) plus 4 coastal orange trade edges (`C0—C1`, `C2—C3`, `C4—C5`, `C6—C7`). This guarantees Euler interior face count `F = 8`, gives every Coastal Town orange degree 2 (so Merchants can legally pass through an occupied Coastal Town when an onward non-revisiting route exists), and leaves 4 coastal gaps without direct orange edges (enforcing the rule that Merchants cannot traverse coastal Pilgrim arcs lacking an orange road).
  - **24-Space Clockwise Coastal Loop (`S0`–`S23`)**: 8 Coastal Towns interleaved with 16 non-town coastal stations (2 per inter-town arc: 6 Temples, 5 Gardens, 4 Seashores, 1 Hot Spring) with zero adjacent duplicate space types.
  - **Explicit Border Incidence Map**: Every Coastal node (`S0`–`S23`) and Mountain Town (`M0`–`M3`) stores its exact `[RegionID]` border list, ensuring Artist Paint counts are deterministic and O(1).
  - **Starting Positions**: Purple (Compass / West half, first active player) starts with Pilgrim on `S0`, Merchant on `M0`, Artist in `R0`. Green (East half) starts with Pilgrim on `S12`, Merchant on `M3`, Artist in `R4`.
  - **Boutique & Scoring Tables**:
    - 8 Boutique tokens: Kimono (`3, 4`), Pottery (`3, 4`), Doll (`2, 3`), Fan (`2, 2`).
    - Merchant Gold Slab track: `[5, 10, 18, 26, 35, 45]`.
    - Artist 2×5 grid uncovered VP values (reading order 0–9): `[1, 3, 6, 10, 14, 18, 23, 28, 34, 40]`.
- **Alternatives Considered**:
  - *Procedural random board generation*: Risks planar edge crossings, imbalanced Paint border counts, and mismatch with hand-crafted SVG coastline artwork.

### 3. Explicit Finite-State Reducer & Phase 2 AI Seam
- **Decision**: Model game progression as a pure reducer `GameReducer.apply(_ action: GameAction, to state: GameState, rng: inout some RandomNumberGenerator) throws -> GameState` paired with `LegalActionGenerator.legalActions(in state: GameState) -> [GameAction]`.
- **Key State Machine Phases (`GamePhase`)**:
  - `.awaitingRoll(activePlayer:)`
  - `.awaitingDieSelection(actingPlayer:, pickIndex:)` (`0`: active, `1`: opponent, `2`: active)
  - `.awaitingDestination(actingPlayer:, die:, isHotSpringRepeat:)` (skipped automatically to no-move resolution if a Merchant has zero legal paths)
  - `.awaitingSpaceAction(actingPlayer:, pendingAction:)` covering:
    - Pilgrim Temple / Garden / Coastal Town / Hot Spring confirm-or-skip
    - Seashore Wave tile claim/steal selection (or skip)
    - `robustMerchantOverflowDiscard(affectedPlayer:)` — explicitly switches `actingPlayer` to the *victim* of a Robust Merchant steal if they hold 6 Wares, requiring them to return 1 Ware before returning control to the turn sequence
    - Mountain Town drawn-Ware keep selection (note: drawing Wares happens via RNG when the player opts to resolve the Mountain Town, entering a keep-selection subphase with the revealed Wares)
    - Coastal Town Ware sale quantity selection (`0...matchingCount`)
    - Artist Paint vs Gift (single or sequential Inspired Artist path gifts) vs Skip
  - `.awaitingHotSpringDecision(actingPlayer:, lastDie:)` (only offered if `actingPlayer` began the current turn holding the Hot Spring token and has not yet used it)
  - `.gameOver(FinalScoreSummary)`
- **Mandatory Gold Slab Conversion**: Executed automatically inside a single helper (`convertCoinsToGoldSlabs`) immediately after any coin gain (Pilgrim Coastal Town or Merchant Ware sale), checking endgame trigger immediately while preserving remaining picks in the current 3-die turn.
- **Pass-and-Play Handoff Boundary**: Turn/pick handoff overlays live strictly in `TwinTrailsApp` (`GameSessionViewModel`), NOT inside `TwinTrailsEngine`. The engine exposes `state.currentActor` so the UI triggers a pass-the-Mac cue whenever `currentActor` changes between actions, while Phase 2 AI agents interact directly with `GameReducer` without UI handoff steps.
- **Alternatives Considered**:
  - *Encoding UI handoff screens inside `GamePhase`*: Would pollute the Phase 2 AI action space and complicate headless simulation.

### 4. Standalone SVG Asset Library with Native Swift Vector Rendering
- **Decision**: Author all game artwork as clean, standalone `.svg` files in `Sources/TwinTrailsApp/Resources/SVG/` (and dedicated banner/diagram `.svg` files in `docs/assets/`). Build a lightweight, zero-dependency Swift SVG parser and renderer (`SVGParser` + `SVGCanvasView`) supporting the standard geometric SVG subset used by our curated assets (`viewBox`, `<g>`, `<defs>`/`<linearGradient>`, `<path>` including arcs/beziers, `<rect>`, `<circle>`, `<ellipse>`, `<line>`, `<polygon>`, `<polyline>`, `<text>`, transforms, opacity, fills, strokes) directly onto SwiftUI `Canvas` / `CoreGraphics`.
- **Rationale**:
  - AppKit's `NSImage(contentsOf:)` does not natively decode raw `.svg` files at runtime without Xcode Asset Catalog compilation.
  - A focused native Swift `CoreGraphics`/`Canvas` renderer guarantees crisp Retina scaling at any window size, works seamlessly with both `swift run` and Xcode builds, avoids `WKWebView` overhead/flicker, and keeps `.svg` files as the single source of truth for the app, in-app Help, and `README.md`.
- **Alternatives Considered**:
  - *`WKWebView` per icon/board*: Excessive memory usage and asynchronous rendering flicker for dozens of tokens and board elements.
  - *Third-party Swift SVG packages*: Adds external dependency and build fragility; our curated SVGs use a well-defined subset easily parsed natively and covered by unit tests.
  - *Raster PNG exports*: Violates native vector crispness and increases repo bloat.

### 5. Pass-and-Play Window Layout, History/Persistence & Audio-Visual Polish
- **Decision**: Structure the macOS main window (`minWidth: 1180, minHeight: 760`) as a 3-zone tabletop layout:
  - **Top Bar**: Turn counter, 3-Die Draft phase banner (Roll → 1st Pick → 2nd Pick → 3rd Pick), color-coded active player badge, Endgame Final Turn alert when triggered, Undo (`⌘Z`) / Redo (`⇧⌘Z`), Save / Load, Sound On/Off toggle, Move Log toggle, Live Score Breakdown toggle, Help button, and New Game button.
  - **Center Stage**: Interactive SVG Island Board with layered overlays (Boutique tokens, Hot Spring token, 3 Wave slots [hidden/empty when Wave tiles are disabled], meeples with smooth spring/step movement animations and collision offset when 2 meeples share a Mountain Town or Region, glowing legal destination rings, and hover path previews) + floating contextual Action Drawer when resolving a space or Hot Spring choice.
  - **Side/Bottom Mats & Dice Tray**: Left column = Purple player's Pilgrim/Merchant/Artist mats + Coins/Wave slots + compact Live VP pill; Right column = Green player's mats + Coins/Wave slots + compact Live VP pill; Bottom center tray = the 3 custom Character Dice with tumble animation, drafted/available visual state, and Roll/Handoff prompt pill; optional collapsible Move History Log drawer.
- **Undo / Redo & Save / Resume (`MatchHistory` + `SaveStore`)**:
  - `GameState` (including `SeededRNG` internal state, `MatchConfiguration` with `WaveTileMode: .random | .manual(...) | .disabled`, and `[MoveLogEntry]`) conforms to `Codable & Equatable`.
  - `GameSessionStore` maintains an undo/redo stack of immutable `GameState` snapshots (`undoStack`, `redoStack`; any new action clears `redoStack`) and auto-saves the active match (plus undo/redo stacks and metadata) as JSON in `~/Library/Application Support/TwinTrails/autosave.json`, while also supporting user-chosen `.twintrails` JSON files via `NSSavePanel` / `NSOpenPanel`.
- **Optional Synthesized Sound Effects (`SoundEngine`)**:
  - Use macOS `AVFoundation` (`AVAudioEngine` / lightweight procedurally synthesized short PCM buffers for wooden dice rattle, wooden meeple tap, ceramic/coin clink, parchment tile flip, and end-of-game chime) so there are zero external audio asset dependencies or licensing risks, governed by a persisted mute toggle (`UserDefaults`).
- **Pass-the-Mac Handoff**: Whenever `currentActor` switches (e.g., Active → Opponent on Pick 2, Opponent → Active on Pick 3, Active → Opponent on next Turn, or Victim discard on Robust Merchant steal), display a prominent, non-intrusive color-bannered handoff prompt ("Pass to Green — 2nd Pick" with a single "Ready" confirmation or click-through) so players never accidentally move the wrong color.

## Risks / Trade-offs

- **[Custom SVG parser edge cases]** → Restrict all authored `.svg` assets to a documented, clean SVG subset and add automated tests in `TwinTrailsAppTests` / `TwinTrailsEngineTests` that parse every bundled `.svg` file and verify non-empty bounds and zero parse errors.
- **[Board clutter when multiple meeples & tokens share regions/towns]** → Apply deterministic per-character anchor offsets within each Mountain Town and Region so both Artists, both Merchants, and Boutique/Wave icons never obscure each other or their clickable hit targets.
- **[Inspired Artist sequential Gift edge cases]** → Carefully model `visitedPath` as `[startRegion, ...intermediateRegions, endRegion]`, permitting at most 1 gift per visited region index in strict reading order of face-up Painting tiles, and cover multi-region / duplicate-landscape / face-down-stop edge cases with dedicated unit tests.
- **[Robust Merchant steal while opponent has 6 Wares]** → Model `robustMerchantOverflowDiscard` as a first-class `GamePhase` that pauses the thief's post-action transition (including Hot Spring check) until the victim discards 1 Ware, then cleanly resumes the thief's Hot Spring / next-pick transition.
- **[Audio engine unavailable in headless/CI test environments]** → Isolate `SoundEngine` behind a protocol in `TwinTrailsApp`, default to silent no-op if audio hardware initialization fails, and never couple sound playback to `TwinTrailsEngine`.
