# Twin Trails AI Architecture & Benchmark Results

Twin Trails includes a pure-Swift 6 **Hierarchical Reinforcement Learning (HRL)** AI opponent with zero Python and zero third-party runtime dependencies. Every AI level operates strictly on fair player-scoped observations (`PlayerObservation`), which hide internal RNG state, `wareBag` draw order, face-down Painting tile landscapes, and opponent Mountain Town draws.

## Architecture Overview

- **Turn-Level Manager (`ManagerGoal`)**: Once per turn, a compact neural network (`139 -> 64 -> 4` + state value head) chooses one of four semantic goals:
  1. `pushFaith` — advance Pilgrim Temple and Garden tracks (`Temple × Garden`).
  2. `pushCommerce` — collect high-value Wares, earn coins, and forge Gold Slabs.
  3. `pushCulture` — flip face-down Painting tiles and gift sequential face-up Paintings.
  4. `contestBoard` — claim or steal Wave tiles, claim or spend the Hot Spring token, and contest high-value spaces.
- **Goal-Conditioned Worker**: Scores only the enumerated legal actions returned by `LegalActionGenerator.legalActions(in:)` (`183 -> 64 -> 1`), guaranteeing zero illegal moves.
- **Bundled Weights**: Trained offline with `TwinTrailsTrainer` (two-stage pure-Swift Advantage Actor-Critic self-play across `random`, `manual`, and `disabled` Wave tile modes for 6,000 episodes) and stored in `Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json` (~211 KB). `TwinTrailsHeadless` and `TwinTrailsTrainer` are excluded from `Twin Trails.app`.

## Five-Level Difficulty Ladder

| Level | Name | Tier | Policy Calibration |
|---:|---|---|---|
| 1 | **Grasshopper** | Trivial | High softmax temperature (`τ = 2.5`) + 45% random legal exploration |
| 2 | **Deshi** | Novice | Elevated temperature (`τ = 1.4`) + 20% random legal exploration |
| 3 | **Tabibito** | Traveler | Moderate temperature (`τ = 0.75`), zero random exploration |
| 4 | **Takumi** | Artisan | Low temperature (`τ = 0.25`), greedy-leaning HRL policy |
| 5 | **Sensei** | Master | Greedy (`τ = 0`) HRL policy + public-information-only 1-pick lookahead |

---

## Benchmark Results (4,150 Matches)

All matches below ran in Release mode via `scripts/benchmark-ai.sh` (`BENCHMARK_MATCHES=250 BENCHMARK_WAVE_MATCHES=100 BENCHMARK_SEED=10001`), using the bundled 6,000-episode weights (`seed = 2026`), alternating the starting compass player every match (`--compass alternate`).

### 1. Adjacent AI-Level Ladder (1,250 matches, `random` Wave mode)

Every higher level decisively defeats the level directly below it.

| Matchup | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |
|---|---:|---:|---:|---:|---:|---:|
| **Deshi** vs Grasshopper | 220 | 30 | 0 | 88.0% | 70.46 vs 49.48 | 26.2 |
| **Tabibito** vs Deshi | 219 | 31 | 0 | 87.6% | 71.42 vs 53.44 | 23.1 |
| **Takumi** vs Tabibito | 177 | 72 | 1 | 70.8% | 67.24 vs 60.09 | 21.0 |
| **Sensei** vs Takumi | 148 | 102 | 0 | 59.2% | 64.50 vs 62.15 | 20.2 |
| **Sensei** vs Grasshopper | 246 | 4 | 0 | 98.4% | 74.78 vs 35.53 | 22.0 |

### 2. Every AI Level vs Random Bot (1,250 matches, `random` Wave mode)

The random baseline selects uniformly from non-stall legal actions.

| AI Level | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |
|---|---:|---:|---:|---:|---:|---:|
| **Grasshopper** (Trivial) | 221 | 29 | 0 | 88.4% | 64.35 vs 39.92 | 29.2 |
| **Deshi** (Novice) | 247 | 3 | 0 | 98.8% | 73.16 vs 31.92 | 26.8 |
| **Tabibito** (Traveler) | 250 | 0 | 0 | 100.0% | 75.96 vs 23.46 | 23.8 |
| **Takumi** (Artisan) | 249 | 1 | 0 | 99.6% | 76.48 vs 22.44 | 23.0 |
| **Sensei** (Master) | 250 | 0 | 0 | 100.0% | 80.75 vs 23.30 | 22.9 |

### 3. Every AI Level vs Heuristic Bot (1,250 matches, `random` Wave mode)

The heuristic baseline is a strong hand-coded rule bot that evaluates each action directly from public board rules. Win rates and average VP increase monotonically across all five tiers, with `Sensei` matching the heuristic bot within 0.11 VP on average.

| AI Level | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |
|---|---:|---:|---:|---:|---:|---:|
| **Grasshopper** (Trivial) | 12 | 237 | 1 | 4.8% | 39.62 vs 64.53 | 20.1 |
| **Deshi** (Novice) | 36 | 212 | 2 | 14.4% | 46.38 vs 60.69 | 19.2 |
| **Tabibito** (Traveler) | 91 | 158 | 1 | 36.4% | 52.59 vs 56.40 | 18.5 |
| **Takumi** (Artisan) | 97 | 152 | 1 | 38.8% | 53.99 vs 56.42 | 18.4 |
| **Sensei** (Master) | 116 | 134 | 0 | 46.4% | 56.66 vs 56.77 | 18.5 |

### 4. Wave Tile Mode Verification (400 matches, all logs replayed)

Every match below emitted a verbatim JSONL play log and was replayed from its logged seed through `TwinTrailsHeadless verify` (`LegalActionGenerator` + `GameReducer`).

| Matchup & Wave Mode | Wins | Losses | Ties | Win Rate | Avg VP | Avg Turns |
|---|---:|---:|---:|---:|---:|---:|
| **Sensei** vs Grasshopper (`random`) | 98 | 2 | 0 | 98.0% | 72.99 vs 34.86 | 21.3 |
| **Sensei** vs Grasshopper (`manual A,B,B`) | 96 | 3 | 1 | 96.0% | 76.20 vs 38.47 | 22.0 |
| **Sensei** vs Grasshopper (`manual B,A,A`) | 100 | 0 | 0 | 100.0% | 76.60 vs 35.92 | 23.1 |
| **Sensei** vs Grasshopper (`disabled`) | 100 | 0 | 0 | 100.0% | 74.11 vs 35.64 | 23.1 |

**Deterministic Replay Check:**

```text
Verified 400 match log(s): 400 passed, 0 failed (91866 raw steps replayed, 0 illegal actions in passed logs).
```

---

## Reproducing These Benchmarks

Run the full benchmark matrix anytime with `make`:

```bash
# Default matrix (200 matches/pair + 400 verified Wave-mode matches = 3,400 matches)
make benchmark-ai

# Exact 4,150-match matrix reported above
make benchmark-ai BENCHMARK_MATCHES=250 BENCHMARK_WAVE_MATCHES=100

# Custom 1,000-match head-to-head run for any pair of policies
.build/release/TwinTrailsHeadless simulate \
  --matches 1000 --seed 10001 --wave-mode random \
  --compass alternate --purple sensei --green takumi
```

To retrain the bundled weights from scratch in Release mode:

```bash
make train-ai TRAIN_EPISODES=6000
```
