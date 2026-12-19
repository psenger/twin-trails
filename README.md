<p align="center">
  <img src="docs/assets/twin-trails-banner.svg" alt="Twin Trails: A Journey for Two" width="100%" />
</p>

# Twin Trails: A Journey for Two

**Twin Trails** is a native **macOS** SwiftUI + Swift 6 board game supporting both 2-player local pass-and-play and solo play against a pure-Swift Hierarchical Reinforcement Learning (HRL) AI opponent. Two travelers share one Mac (or challenge 5 Japanese-themed AI levels), drafting three custom wooden dice each turn to guide their **Pilgrim**, **Merchant**, and **Artist** across three overlapping movement layers on an original Japanese woodblock-inspired island.

> **Status**: Ships complete 2-player pass-and-play and solo Human-vs-AI (or AI-vs-AI demo) macOS gameplay, a deterministic headless CLI runner (`simulate`, `serve`, `verify`), an off-bundle pure-Swift HRL trainer, original SVG artwork, and illustrated in-app Help — with zero Python and zero third-party runtime dependencies.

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

## Features

- **Native macOS SwiftUI App** with zero Python and zero third-party runtime dependencies.
- **Solo Play vs 5-Level Pure-Swift HRL AI**: Configure either or both travelers as `Human` or `AI` on the Setup screen across five ordered levels (`Grasshopper — Trivial`, `Deshi — Novice`, `Tabibito — Traveler`, `Takumi — Artisan`, `Sensei — Master`).
- **40 Original Japanese-Inspired SVG Game Assets** rendered crisply at Retina scale via a built-in CoreGraphics SVG engine.
- **Smart Pass-and-Play Handoff Prompts**: Unmistakable Purple & Green framing in 2-Human matches, automatically suppressed during AI turns and single-human matches.
- **Wave Tile Setup Modes**: Randomize sides, pick Side A/B individually, or disable Wave tiles completely — supported across the Mac app, headless runner, and HRL AI.
- **Undo / Redo (`⌘Z` / `⇧⌘Z`)** and **Auto-Save + Save/Load Match (`⌘S` / `⌘O`)** using lossless, backward-compatible JSON state snapshots (Undo rewinds cleanly back to the Human player's prior decision in Human-vs-AI matches).
- **Smooth Animations & Toggleable Sound Effects** (procedurally synthesized via `AVAudioEngine`, muteable in the toolbar).
- **Live Victory Point Breakdown & Chronological Move History Log** toggleable mid-match.
- **In-App Illustrated Rules & Help (`⌘/`)** accessible anytime without losing game progress.

---

## AI Difficulty Ladder & Benchmark Summary

Twin Trails embeds a pure-Swift Manager–Worker HRL policy (`hrl-weights.json`, ~211 KB, trained for 6,000 self-play episodes across all Wave tile modes). Verified over **4,150 headless release-mode matches** (alternating starting player, `random` Wave mode unless noted):

| Matchup (250 matches each) | Wins | Losses | Ties | Win Rate | Avg VP |
|---|---:|---:|---:|---:|---:|
| **Deshi** vs Grasshopper | 220 | 30 | 0 | 88.0% | 70.46 vs 49.48 |
| **Tabibito** vs Deshi | 219 | 31 | 0 | 87.6% | 71.42 vs 53.44 |
| **Takumi** vs Tabibito | 177 | 72 | 1 | 70.8% | 67.24 vs 60.09 |
| **Sensei** vs Takumi | 148 | 102 | 0 | 59.2% | 64.50 vs 62.15 |
| **Sensei** vs Grasshopper | 246 | 4 | 0 | 98.4% | 74.78 vs 35.53 |
| **Sensei** vs Random Bot | 250 | 0 | 0 | 100.0% | 80.75 vs 23.30 |
| **Sensei** vs Heuristic Bot | 116 | 134 | 0 | 46.4% | 56.66 vs 56.77 |

Deterministic replay verification (`TwinTrailsHeadless verify`) confirmed **400/400** Wave-mode match logs (**91,866 raw steps**, **0 illegal actions**). See [docs/ai-benchmarks.md](docs/ai-benchmarks.md) for the complete 4,150-match breakdown across all 5 levels, baselines, and Wave tile modes, plus reproduction commands.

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

## Architecture

```text
twin-trails/
├── Package.swift                       # Swift 6 Package (macOS 14+)
├── Sources/
│   ├── TwinTrailsEngine/               # Pure Swift 6 headless rules engine (zero UI imports)
│   │   ├── BoardTopology.swift         # Planar 24-coastal / 4-mountain / 8-region graph
│   │   ├── Types.swift                 # Domain types, AIDifficulty, SeededRNG, MatchConfiguration
│   │   ├── GameState.swift             # Codable immutable state & setup
│   │   ├── MovementCalculator.swift    # Exact non-backtracking path & Paint/Gift calculators
│   │   ├── GameReducer.swift           # Finite-state reducer & LegalActionGenerator
│   │   └── MatchHistory.swift          # Undo/Redo snapshots, JSON persistence & PlayerController seam
│   ├── TwinTrailsAI/                   # Fair observation encoder, HRL Manager-Worker inference, 5-level controller
│   │   └── Resources/Weights/          # Bundled hrl-weights.json (~211 KB) embedded in Twin Trails.app
│   ├── TwinTrailsUI/                   # SwiftUI macOS views, native SVG engine, SaveStore, SoundEngine
│   │   ├── SVG/                        # Zero-dependency XML/CGPath SVG parser & Canvas renderer
│   │   └── Resources/SVG/              # 40 bundled original SVG game assets
│   ├── TwinTrailsApp/                  # macOS @main executable & menu bar commands
│   ├── TwinTrailsHeadless/             # Off-bundle CLI runner (simulate, serve NDJSON, verify JSONL logs)
│   └── TwinTrailsTrainer/              # Off-bundle pure-Swift self-play HRL trainer
├── Tests/
│   ├── TwinTrailsEngineTests/          # Rules, topology, Hot Spring, endgame fuzz & persistence tests
│   ├── TwinTrailsAITests/              # Observation masking, NDJSON, log verifier & HRL tier tests
│   └── TwinTrailsAppTests/             # SVG parser, bundle integrity & ViewModel/AI UI tests
├── Resources/AppIcon/                  # Japanese woodblock AppIcon.svg & multi-res AppIcon.icns
├── docs/                               # README SVGs, AI benchmark report & macOS release guide
├── Makefile                            # Build, test, headless-test, benchmark-ai, train-ai, DMG & release targets
└── scripts/                            # App bundling, AI benchmark, icon & signed DMG release scripts
```

`TwinTrailsHeadless` and `TwinTrailsTrainer` are standalone Swift executables kept completely outside `Twin Trails.app`, while `TwinTrailsAI`'s compact weights resource bundle is embedded automatically inside `Twin Trails.app/Contents/Resources/`.

---

## Building, Testing & Running on macOS

**Requirements**: macOS 14+ and Xcode / Swift 6 toolchain.

```bash
# Run the complete engine, AI, SVG, and session test suite
make test

# Run headless simulations across all Wave tile modes and verify JSONL match logs
make headless-test

# Run the multi-thousand-match 5-level AI win/loss benchmark matrix
make benchmark-ai

# Retrain the pure-Swift HRL weights in Release mode (default: 6,000 episodes)
make train-ai

# Build Release app, install to ~/Applications/TwinTrailsDev, and launch
make run

# Package a local universal (Apple silicon + Intel) DMG at build/TwinTrails-<version>.dmg
make dmg

# List all build, benchmark, icon, and notarized release targets
make help
```

You can also open `Package.swift` directly in Xcode and run the `TwinTrailsApp` scheme. For AI architecture and full 4,150-match benchmark results, see [docs/ai-benchmarks.md](docs/ai-benchmarks.md). For Developer ID signing, Apple notarization, and publishing a verified macOS DMG to GitHub Releases, see [docs/how-to-deploy-dmg.md](docs/how-to-deploy-dmg.md).
