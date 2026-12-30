# AGENTS.md

Operational instructions for AI coding agents working in **Twin Trails**.
For the full human + agent SDLC, branching strategy, Definition of Done, and
release workflow, see [CONTRIBUTING.md](./CONTRIBUTING.md).

## Key commands

- `make test` — fast unit & integration suite (`swift test`). Required for PRs
  and run by [`.github/workflows/ci.yml`](./.github/workflows/ci.yml).
- `make headless-test` — **local only** (never in CI). Run when modifying
  `TwinTrailsEngine`, `TwinTrailsAI`, or `TwinTrailsHeadless`.
- `make benchmark-ai` — **local only** (never in CI). Run when modifying HRL
  architecture, difficulty calibration, or `hrl-weights.json`, and update
  [docs/ai-benchmarks.md](./docs/ai-benchmarks.md).
- `make build` / `make run` — build or install/launch Release `Twin Trails.app`.

## Non-negotiable architectural invariants

1. **No UI code in the engine**: `Sources/TwinTrailsEngine/` is pure Swift 6
   (`Foundation` only). Never import SwiftUI or AppKit there.
2. **Engine is the single source of truth**: both UI and AI query
   `LegalActionGenerator.legalActions(in:)` and apply moves through
   `GameReducer.apply(_:to:)`. Do not duplicate rule logic.
3. **Fair AI observations**: controllers in `Sources/TwinTrailsAI/` must read
   only `PlayerObservation`, never raw `GameState` internals (`SeededRNG`,
   ordered `wareBag`, face-down Painting landscapes, or opponent Mountain Town
   draws).
4. **Zero Python and zero third-party runtime dependencies**: do not add
   external Swift packages without issue approval. `TwinTrailsHeadless` and
   `TwinTrailsTrainer` stay outside `Twin Trails.app`.
5. **Deterministic replay contract**: every JSONL log emitted by
   `HeadlessEnvironment` must replay cleanly through `MatchLogVerifier`
   (`TwinTrailsHeadless verify`) with zero illegal actions.
6. **Backward-compatible saves**: new fields in `MatchConfiguration` or saved
   state types must use `decodeIfPresent` with defaults and include a legacy
   decode test in `Tests/TwinTrailsEngineTests/PersistenceAndHistoryTests.swift`.
7. **Self-contained SVGs**: bundled SVGs must remain valid for `SVGParser`
   (verified by `SVGBundleIntegrityTests`).

## CI/CD rules

- Run only fast, deterministic automated tests (`make test`) in CI.
- Never add release-mode builds, AI benchmarks, ladders, or long-running
  simulation suites to `.github/workflows/`.
- Keep `push` triggers scoped to `main` only (no duplicate PR runs).

## OpenSpec workflows

Structured change proposals and specs live under [openspec/](./openspec/).
Workflow definitions and skills live in [.agents/](./.agents/) and
[.claude/](./.claude/).
