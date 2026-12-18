<p align="center">
  <img src="docs/assets/twin-trails-banner.svg" alt="Twin Trails: A Journey for Two" width="100%" />
</p>

# Twin Trails: A Journey for Two

**Twin Trails** is a native **macOS** SwiftUI + Swift 6 pass-and-play board game. Two players share one Mac, drafting three custom wooden dice each turn to guide their **Pilgrim**, **Merchant**, and **Artist** across three overlapping movement layers on an original Japanese woodblock-inspired island.

> **Roadmap**: **Phase 1** (this release) delivers the complete 2-player pass-and-play macOS app, deterministic headless rules engine, original SVG artwork library, and illustrated in-app Help. **Phase 2** will plug a heuristic AI opponent directly into the `TwinTrailsEngine` `PlayerController` seam.

---

## Island Board & Three Superimposed Layers

<p align="center">
  <img src="docs/assets/three-layers-diagram.svg" alt="Three Superimposed Movement Layers" width="100%" />
</p>

<details>
<summary>Preview the Master Vector Island Board SVG</summary>
<p align="center">
  <img src="Sources/TwinTrailsUI/Resources/SVG/board-island.svg" alt="Twin Trails Island Board" width="88%" />
</p>
</details>

---

## How to Play

### The 3-Die Draft Turn Cycle

<p align="center">
  <img src="docs/assets/turn-draft-flow.svg" alt="3-Die Draft Turn Cycle" width="100%" />
</p>

1. **Roll**: The active player rolls all 3 wooden character dice (each die has faces `1, 1, 2, 2, 3, 3`).
2. **1st Pick**: Active player drafts 1 die, moves their matching meeple exact steps, and optionally resolves the space.
3. **2nd Pick (Pass)**: Control passes to the opponent with a clear pass-the-Mac handoff banner; they draft 1 of the remaining 2 dice.
4. **3rd Pick**: Control returns to the active player for the final die.
5. **Pass Dice**: At turn end, active roller swaps to the other player.

### Scoring Pillars & Endgame

<p align="center">
  <img src="docs/assets/components-showcase.svg" alt="Scoring Pillars & Core Components" width="100%" />
</p>

- **Pilgrim (Faith = Temple × Garden, max 54 VP)**: Moves clockwise around the 24-space coastal ring. Passing occupied spaces counts as 1 step; landing on an occupied space skips ahead clockwise to the next empty space. Visits **Temples** (`1–9`), **Gardens** (`1–6`), **Coastal Towns** (collect Boutique coins without touching Wares), **Hot Spring** (claim token to repeat a die on a future turn), and **Seashores** (claim/steal Wave tiles).
- **Merchant (Commerce = Gold Slabs, max 45 VP)**: Travels along interior orange trade routes (`1` segment = `1` step). **Mountain Towns** (`2, 3, 4`) hold both Merchants and draw blind Wares from the 26-Ware bag (`5 Kimono, 6 Pottery, 7 Doll, 8 Fan`) up to your 5-Ware mat limit (6 with *Robust Merchant*). **Coastal Towns** hold 1 meeple total (pass-through allowed if a non-revisiting onward orange route exists) and buy matching Wares for coins. Every **10 coins** immediately converts into a **Gold Slab** (`5 → 10 → 18 → 26 → 35 → 45 VP`).
- **Artist (Culture = Gifted Paintings, max 40 VP)**: Moves across shared borders of the 8 landscape regions (`2 Mountain, 2 Waterfall, 2 Bamboo, 2 Moon`; vertex-only contact does not count). After moving, choose **Paint** (count all other meeples inside or bordering your region and flip that many face-down tiles face up in reading order) OR **Gift** (remove your first face-up tile if it matches your region, uncovering printed VP underneath).
- **Wave Tiles**: Configure **Random Sides**, **Choose Sides** (*Tranquil/Hasty Pilgrim*, *Crafty/Robust Merchant*, *Proficient/Inspired Artist*), or **Disabled** on the Setup screen.
- **Endgame**: Triggered immediately when either player reaches Temple 9, Garden 6, 6 Gold Slabs, or 10 Gifted Paintings. Always finish remaining dice (and eligible Hot Spring repeats) in the current 3-die turn. Leftover coins, unsold Wares, and ungifted tiles score `0` VP; ties break by highest leftover coins, else shared victory.

---

## Features (Phase 1)

- **Native macOS SwiftUI App** with zero third-party runtime dependencies.
- **40 Original Japanese-Inspired SVG Game Assets** rendered crisply at Retina scale via a built-in CoreGraphics SVG engine.
- **Pass-and-Play Handoff Prompts** with unmistakable Purple & Green framing whenever control switches between players.
- **Wave Tile Setup Modes**: Randomize sides, pick Side A/B individually, or disable Wave tiles completely.
- **Undo / Redo (`⌘Z` / `⇧⌘Z`)** and **Auto-Save + Save/Load Match (`⌘S` / `⌘O`)** using lossless JSON state snapshots.
- **Smooth Animations & Toggleable Sound Effects** (procedurally synthesized via `AVAudioEngine`, muteable in the toolbar).
- **Live Victory Point Breakdown & Chronological Move History Log** toggleable mid-match.
- **In-App Illustrated Rules & Help (`⌘/`)** accessible anytime without losing game progress.

---

## Keyboard Shortcuts & Controls

| Shortcut | Action |
| :--- | :--- |
| `Space` | Roll all 3 dice (when awaiting roll) |
| `Return` | Confirm Pass-the-Mac handoff ("I'm Ready") |
| `⌘Z` / `⇧⌘Z` | Undo / Redo move |
| `⌘S` / `⌘O` | Save / Open `.twintrails.json` match file |
| `⌘/` | Open Illustrated Rules & Help |

---

## Architecture & Phase 2 AI Readiness

```text
twin-trails/
├── Package.swift                       # Swift 6 Package (macOS 14+)
├── Sources/
│   ├── TwinTrailsEngine/               # Pure Swift 6 headless rules engine (zero UI imports)
│   │   ├── BoardTopology.swift         # Planar 24-coastal / 4-mountain / 8-region graph
│   │   ├── Types.swift                 # Domain types, SeededRNG, MatchConfiguration
│   │   ├── GameState.swift             # Codable immutable state & setup
│   │   ├── MovementCalculator.swift    # Exact non-backtracking path & Paint/Gift calculators
│   │   ├── GameReducer.swift           # Finite-state reducer & LegalActionGenerator
│   │   └── MatchHistory.swift          # Undo/Redo snapshots, JSON persistence & PlayerController seam
│   ├── TwinTrailsUI/                   # SwiftUI macOS views, native SVG engine, SaveStore, SoundEngine
│   │   ├── SVG/                        # Zero-dependency XML/CGPath SVG parser & Canvas renderer
│   │   └── Resources/SVG/              # 40 bundled original SVG game assets
│   └── TwinTrailsApp/                  # macOS @main executable & menu bar commands
├── Tests/
│   ├── TwinTrailsEngineTests/          # Rules, topology, Hot Spring, endgame fuzz & persistence tests
│   └── TwinTrailsAppTests/             # SVG parser, bundle integrity & ViewModel/SaveStore tests
├── Resources/AppIcon/                  # Japanese woodblock AppIcon.svg & multi-res AppIcon.icns
├── docs/                               # README SVGs & macOS release signing/notarization guide
├── Makefile                            # Build, test, run, DMG & notarized release targets
└── scripts/                            # App bundling, icon generation & signed DMG release scripts
```

Because `TwinTrailsEngine` is strictly decoupled from SwiftUI and exposes deterministic seeded RNG, `LegalActionGenerator.legalActions(in:)`, `GameReducer.apply(_:to:)`, and the `PlayerController` protocol, **Phase 2** can introduce a heuristic/search AI opponent with zero changes to core rules or UI state management.

---

## Building, Testing & Running on macOS

**Requirements**: macOS 14+ and Xcode / Swift 6 toolchain.

```bash
# Run the complete engine, SVG, and session test suite
make test

# Build Release app, install to ~/Applications/TwinTrailsDev, and launch
make run

# Package a local universal (Apple silicon + Intel) DMG at build/TwinTrails-<version>.dmg
make dmg

# List all build, icon, and notarized release targets
make help
```

You can also open `Package.swift` directly in Xcode and run the `TwinTrailsApp` scheme. For Developer ID signing, Apple notarization, and publishing a verified macOS DMG to GitHub Releases, see [docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md).
