# Contributing to Twin Trails

Thanks for your interest in **Twin Trails: A Journey for Two**. This guide is the
single operational contract for both **human contributors** and **AI coding
agents**, covering issue intake through a published macOS release.

## Before you start

Read the project overview in [README.md](./README.md) and recent changes in
[CHANGELOG.md](./CHANGELOG.md). Please follow our
[Code of Conduct](./CODE_OF_CONDUCT.md) and review [SECURITY.md](./SECURITY.md)
before reporting security issues. All contributions are licensed under the
[MIT License](./LICENSE).

AI coding agents should read [AGENTS.md](./AGENTS.md) first, along with the
OpenSpec instructions under [.agents/](./.agents/) and [.claude/](./.claude/)
(see [Agentic SDLC](#agentic-sdlc)).

## Raising issues and logging bugs

Use the GitHub issue forms so maintainers and agents get complete context:

- **Bug report**: [`.github/ISSUE_TEMPLATE/bug_report.yml`](./.github/ISSUE_TEMPLATE/bug_report.yml)
  — include what happened, expected behaviour, exact steps to reproduce, match
  setup (Human/AI levels, starting compass player, Wave mode, current phase),
  where it happened, macOS/Xcode/Swift versions, version or commit hash, and
  evidence (Move History log, `.twintrails.json` save file, or a
  `TwinTrailsHeadless` JSONL log).
- **Feature request**:
  [`.github/ISSUE_TEMPLATE/feature_request.yml`](./.github/ISSUE_TEMPLATE/feature_request.yml)
  — include the problem, proposed change, affected area, whether it changes game
  rules, and alternatives or workarounds.
- **Security vulnerabilities**: Do **not** open a public issue. Follow
  [SECURITY.md](./SECURITY.md) to report vulnerabilities privately via GitHub
  Security Advisories.

If a bug appears to be a game rule question, check the in-app **Rules & Help
(`⌘/`)** or [README.md](./README.md#how-to-play) first.

## Feature and bug workflow

- **Small fixes** (typos, layout tweaks, SVG adjustments, missing accessibility
  labels): branch from `main`, apply the fix, verify locally, and open a PR.
- **New features and rule changes**: open an issue first so behaviour is agreed
  before implementation. Rule changes must update the engine,
  [openspec/specs/](./openspec/specs/), and the in-app `HelpView.swift`
  together.
- **Bug fixes**: log the bug with reproduction steps, add a failing Swift
  Testing regression test when applicable, branch from `main`, implement the
  minimal fix, verify, and open a PR linking the issue (`Closes #<n>`).

```mermaid
flowchart LR
  A["Open issue (bug or feature)"] --> B["Triage & align with maintainer"]
  B --> C["Cut branch from main"]
  C --> D["Implement (specs + code + tests)"]
  D --> E["Verify locally (make test / headless-test)"]
  E --> F["Open PR linking issue"]
  F --> G["Review (1 approval required)"]
  G --> H["Merge to main (branch auto-deleted)"]
  H --> I["Release via make release-prepare / release-dmg"]
```

Default repository ownership is defined in
[`.github/CODEOWNERS`](./.github/CODEOWNERS) (`* @psenger`). Note that
`require_code_owner_review` is currently disabled in the GitHub ruleset; any
maintainer with write access reviews PRs. Use
[`.github/PULL_REQUEST_TEMPLATE.md`](./.github/PULL_REQUEST_TEMPLATE.md) when
opening a pull request.

## Branching strategy, cutting branches, and commit conventions

Twin Trails uses **GitHub Flow** with one long-lived default branch (`main`) and
short-lived release branches (`release/v<x.y.z>`) when cutting releases.

### Live GitHub rules (`psenger/twin-trails`)

Verified against the active repository ruleset `default-branch-protection`
(id `29973807`) targeting `main`:

- Branch deletion and non-fast-forward (force) pushes are **blocked**.
- Pull requests are **required** before merging into `main`:
  - `1` approving review required (`dismiss_stale_reviews_on_push: true`).
  - `require_extra_approval_for_unattributed_changes: true`.
  - `require_code_owner_review: false`, `require_last_push_approval: false`,
    `required_review_thread_resolution: false`.
- **Allowed merge methods**: `merge`, `squash`, and `rebase` are all enabled.
  Recent history uses PR merge commits (`Merge pull request #<n> from ...`).
- **Delete head branch on merge**: enabled (`deleteBranchOnMerge: true`).
- **CI status checks**: [`.github/workflows/ci.yml`](./.github/workflows/ci.yml)
  runs fast unit/integration tests (`make test`) on `macos-15` for PRs and
  pushes to `main`. It is not yet configured as a required status check in
  ruleset `29973807`.
- Repository admins hold bypass permission (`actor_id: 5`, `always`).

### How to cut a branch

Always branch from an up-to-date `main`:

```bash
git checkout main
git pull --ff-only --prune origin main
git checkout -b feat/123-short-description
```

Use these branch prefixes (matching existing repository history):

- `feat/<issue-or-slug>` — new features (historical branches also used `feature/`)
- `fix/<issue-or-slug>` — bug fixes
- `docs/<slug>` — documentation updates
- `chore/<slug>` — tooling, build, or maintenance work
- `release/v<x.y.z>` — release preparation (see [docs/how-to-deploy-dmg.md](./docs/how-to-deploy-dmg.md))

### Commit message conventions

Write concise, imperative, sentence-case commit subjects that describe what
changed (for example, `Fix macOS Spotlight and Apps launcher name indexing (#5)`
or `Prepare release 0.3.0`). Keep each commit and PR focused on one change.

## Getting started with development

### Prerequisites

- macOS 14+ (Sonoma or later)
- Xcode with the Swift 6 toolchain (`swift-tools-version: 6.0` in
  [Package.swift](./Package.swift))
- Zero Python and zero third-party runtime dependencies
- Optional: `librsvg` (`brew install librsvg`) only if regenerating
  `Resources/AppIcon/AppIcon.icns` from `Resources/AppIcon/AppIcon.svg`

### Setup and common commands

```bash
git clone https://github.com/psenger/twin-trails.git
cd twin-trails
make test               # run all engine, AI, SVG, and UI tests
make run                # build Release Twin Trails.app, install to ~/Applications/TwinTrailsDev, launch
open Package.swift      # optional: open and run TwinTrailsApp in Xcode
make help               # list every Make target
```

Pick an open issue from
[GitHub Issues](https://github.com/psenger/twin-trails/issues), cut a branch as
shown above, run the required verification commands, push your branch, and open
a pull request against `main` that links the issue (for example `Closes #<n>` or
`Refs #<n>`).

### Where builds go

| Target | Output |
|---|---|
| `make debug` | Debug `build/Twin Trails.app` |
| `make build` | Release `build/Twin Trails.app` (single-arch host build) |
| `make run` | Copies `build/Twin Trails.app` to `~/Applications/TwinTrailsDev/` and launches it |
| `make dmg` | Local universal (`arm64` + `x86_64`) ad-hoc signed `build/TwinTrails-<version>.dmg` |
| `make release-dmg` | Signed, notarized, stapled universal DMG in `build/distribution/v<version>/<commit>/` |
| `make test`, `make headless-test`, `make benchmark-ai`, `make train-ai` | SwiftPM binaries in `.build/` |

`make clean` removes `build/` and `.build/` (leaves
`~/Applications/TwinTrailsDev/` untouched).

### Architectural boundaries

See [README.md](./README.md#architecture) for the full directory tree. Keep
these boundaries intact:

- **No UI code in the engine**: `Sources/TwinTrailsEngine/` is pure Swift 6
  (`Foundation` only). Never import SwiftUI or AppKit there.
- **Engine is the single source of truth**: both UI and AI query
  `LegalActionGenerator.legalActions(in:)` and apply moves via
  `GameReducer.apply(_:to:)`.
- **Fair AI observations**: controllers in `Sources/TwinTrailsAI/` must only
  read `PlayerObservation`, never raw `GameState` internals (`SeededRNG`,
  ordered `wareBag`, face-down Painting landscapes, or opponent Mountain Town
  draws).
- **Zero Python / third-party runtime deps**: `Twin Trails.app` bundles only
  `TwinTrailsApp`, `TwinTrailsUI`, and `TwinTrailsAI` resources
  (`hrl-weights.json`). `TwinTrailsHeadless` and `TwinTrailsTrainer` stay
  outside the `.app` bundle.
- **Deterministic replay contract**: every JSONL log emitted by
  `HeadlessEnvironment` must replay cleanly through `MatchLogVerifier`
  (`TwinTrailsHeadless verify`) with zero illegal actions and matching
  `FinalScoreSummary`.
- **Backward-compatible saves**: new fields in `MatchConfiguration` or saved
  state types must use `decodeIfPresent` with defaults and have a legacy decode
  test in `Tests/TwinTrailsEngineTests/PersistenceAndHistoryTests.swift`.

## Agentic SDLC

Twin Trails uses **OpenSpec** workflows for structured AI-assisted changes.
Authoritative agent rules and architectural invariants live in
[AGENTS.md](./AGENTS.md). OpenSpec workflow definitions and skills live in:

- [.agents/skills/](./.agents/skills/) and [.agents/workflows/](./.agents/workflows/)
  (`opsx-explore`, `opsx-propose`, `opsx-apply`, `opsx-update`, `opsx-sync`,
  `opsx-archive`)
- [.claude/commands/opsx/](./.claude/commands/opsx/) and
  [.claude/skills/](./.claude/skills/)
- [openspec/config.yaml](./openspec/config.yaml)

- **Autonomous actions** (on a feature branch): explore code, draft/update
  OpenSpec proposals and tasks, implement scoped changes, add tests, run
  `make test` / `make headless-test`, update docs, and open PRs linking the
  issue.
- **Human-gated actions**: approving scope changes or new external Swift
  package dependencies, reviewing and merging PRs into `main`, cutting/signing
  macOS releases, and publishing to GitHub Releases.

## Specs and artifacts

OpenSpec specs and change artifacts live under [openspec/](./openspec/):

| Location | Purpose | Lifecycle |
|---|---|---|
| `openspec/changes/<slug>/` | Active change proposal, design, delta specs, and tasks | Draft → Approved → Implemented |
| `openspec/specs/<capability>/` | Living source-of-truth specifications | Synced from completed changes |
| `openspec/changes/archive/YYYY-MM-DD-<slug>/` | Completed change snapshots | Archived after merge |

- **Committed artifacts**: `openspec/`, `docs/ai-benchmarks.md`,
  `docs/how-to-deploy-dmg.md`, `docs/assets/`, `CHANGELOG.md`, `Resources/AppIcon/`,
  and `Sources/TwinTrailsAI/Resources/Weights/hrl-weights.json`.
- **Gitignored / local artifacts** (per [.gitignore](./.gitignore)): `.build/`,
  `.swiftpm/`, `*.xcodeproj`, `*.xcworkspace`, `DerivedData/`, `build/`,
  `.DS_Store`, `*.swp`, `*~`.

## Documentation layout and naming conventions

| Path | Owns | Naming |
|---|---|---|
| [README.md](./README.md) | Overview, game rules summary, architecture tree, quick commands | Root uppercase |
| [CONTRIBUTING.md](./CONTRIBUTING.md) | SDLC, branching, DoD, agentic workflow, doc map | Root uppercase |
| [AGENTS.md](./AGENTS.md) | AI agent commands, invariants, and CI rules | Root uppercase |
| [SECURITY.md](./SECURITY.md) | Supported versions and private vulnerability reporting | Root uppercase |
| [CODE_OF_CONDUCT.md](./CODE_OF_CONDUCT.md) | Community conduct expectations | Root uppercase |
| [LICENSE](./LICENSE) | MIT License | Root uppercase |
| [CHANGELOG.md](./CHANGELOG.md) | Release notes and `## [Unreleased]` bullets | Root uppercase |
| `docs/*.md` | Deep runbooks and verified benchmark reports | `kebab-case.md` |
| `docs/assets/*` | README SVGs and social preview image | `kebab-case.{svg,png}` |
| `openspec/specs/<cap>/` | Living capability specs | `kebab-case` folders |
| `openspec/changes/archive/` | Archived changes | `YYYY-MM-DD-<slug>/` |

Use sentence-case headings and plain language. Keep single-source-of-truth
boundaries: link to `README.md`, `CHANGELOG.md`,
[docs/ai-benchmarks.md](./docs/ai-benchmarks.md), and
[docs/how-to-deploy-dmg.md](./docs/how-to-deploy-dmg.md) instead of duplicating
their contents.

## Testing, quality gates, and Definition of Done

### Testing approach and suites

All tests use **Swift Testing** (`@Test`, `#expect`). Add a failing test first
when reproducing bugs whenever practical, and cover every behavioural change:

- `Tests/TwinTrailsEngineTests/` — board topology, Pilgrim/Merchant/Artist
  rules, Wave tile powers, Hot Spring, endgame scoring, and save-file
  persistence.
- `Tests/TwinTrailsAITests/` — observation masking invariants, forced-phase
  auto-stepping, NDJSON `serve` protocol, valid and tampered log verification,
  HRL network/rewards, and 5-level difficulty calibration.
- `Tests/TwinTrailsAppTests/` — SVG parser and bundle integrity, sound
  synthesis, Setup UI configuration, `SaveStore`, and Human-vs-AI session/Undo
  behaviour.

### Verification commands and code style

Run these local gates before opening a PR:

```bash
make test             # required for all PRs
make headless-test    # required when changing TwinTrailsEngine, TwinTrailsAI, or TwinTrailsHeadless
make benchmark-ai     # required when changing HRL architecture, calibration, or hrl-weights.json
```

Code style expectations:

- Swift 6 with strict concurrency enabled and zero compiler warnings.
- Do not add external Swift package dependencies without discussing it in an
  issue first.
- Keep SVG assets self-contained and valid for `SVGParser`
  (`SVGBundleIntegrityTests` checks every bundled SVG).

### CI quality gates

[`.github/workflows/ci.yml`](./.github/workflows/ci.yml) runs on `macos-15` on
`pull_request` (targeting `main`) and `push` (to `main` only, avoiding duplicate
runs):

- `make test` — fast, deterministic unit and integration tests
  (`TwinTrailsEngineTests`, `TwinTrailsAITests`, and `TwinTrailsAppTests`).

Long-running release-mode simulations, benchmarks, and tuning runs
(`make headless-test`, `make benchmark-ai`, `scripts/benchmark-ai.sh`, and
`make train-ai`) are **not** run in CI and are strictly local manual pre-PR
checks when you change the relevant code.

The workflow is not yet enforced as a required status check in the
`default-branch-protection` ruleset (`29973807`). Check the PR Checks tab
before merging.

### Definition of Done (DoD)

A PR is ready to merge when every applicable box is checked:

- [ ] **All tests pass**: `make test` passes locally with zero failures (and
      `make headless-test` / `make benchmark-ai` when applicable).
- [ ] **Docs and READMEs maintained**: `README.md`, `HelpView.swift`,
      `openspec/specs/`, [docs/ai-benchmarks.md](./docs/ai-benchmarks.md), and
      `## [Unreleased]` in [CHANGELOG.md](./CHANGELOG.md) are updated when
      behaviour, rules, benchmarks, or user-facing features change.
- [ ] **Surgical scope**: changes are strictly scoped to the linked issue, with
      no unrelated refactors or stray files.
- [ ] **UI evidence**: screenshots attached for macOS UI changes.
- [ ] **PR hygiene**: linked issue (`Closes #<n>` or `Refs #<n>`), zero new
      compiler warnings, and 1 approving review on GitHub.

## Deployment, artifact storage, and distribution

- **Versioning**: semantic version stored in [VERSION](./VERSION), synced
  atomically into `TwinTrailsEngineInfo.version`, `TwinTrailsAIModule.version`,
  and [CHANGELOG.md](./CHANGELOG.md) via `make release-prepare RELEASE_BUMP=patch|minor|major`
  (or `RELEASE_VERSION=x.y.z`).
- **Build & notarization pipeline**: run by a maintainer on macOS using
  `scripts/release-mac.sh` via `make release-dmg`, `make release-draft`, and
  `make release`. Builds cleanly from `origin/main` via `git archive`, signs
  with Developer ID + Hardened Runtime, notarizes with Apple `notarytool`, and
  staples the ticket.
- **Artifact storage**: local verified DMGs are written to
  `build/distribution/v<version>/<commit>/TwinTrails-<version>.dmg`; published
  releases live on
  [GitHub Releases](https://github.com/psenger/twin-trails/releases) under tag
  `v<version>`.
- **Distribution**: end users download `TwinTrails-<version>.dmg` from GitHub
  Releases, drag **Twin Trails.app** into **Applications**, and launch it.

For the full one-time Mac setup, retry/troubleshooting notes, and step-by-step
release checklist, see [docs/how-to-deploy-dmg.md](./docs/how-to-deploy-dmg.md).
