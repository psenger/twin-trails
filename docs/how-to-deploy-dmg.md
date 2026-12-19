# Release & Publish Twin Trails for macOS

This runbook covers every step to bump SemVer versions, update `CHANGELOG.md`, build a universal (`arm64` + `x86_64`) `Twin Trails.app`, sign it with Developer ID and Hardened Runtime, notarize and staple `TwinTrails-<version>.dmg` with Apple, tag `v<version>`, and publish the DMG artifact on [Twin Trails Releases](https://github.com/psenger/twin-trails/releases).

## Requirements

- A Mac running macOS 14+ with Xcode and the Swift 6 toolchain
- An Apple Developer Program team with a **Developer ID Application** certificate
- GitHub CLI (`gh`) signed in to an account with write access to `psenger/twin-trails`

---

## One-Time Mac Setup

Do steps 1–3 once on the Mac that builds and submits releases.

### 1. Verify your Developer ID signing certificate

Confirm a **Developer ID Application** identity is in your Keychain:

```bash
security find-identity -v -p codesigning
```

Look for a line like `"Developer ID Application: Your Name (YOUR_TEAM_ID)"`. If you need to create one, open **Xcode -> Settings -> Accounts**, select your team, open **Manage Certificates**, click **+**, and choose **Developer ID Application**. If more than one Developer ID identity is installed, pass the intended 40-character SHA-1 fingerprint via `SIGNING_IDENTITY=<fingerprint>`.

### 2. Store the Apple notarization Keychain profile

Generate a 16-character **app-specific password** at `https://account.apple.com` (**Sign-In and Security -> App-Specific Passwords**). Apple rejects regular Apple Account passwords for notarization.

Store the credentials under the default `twin-trails` Keychain profile (using the Apple ID and Team ID that own your Developer ID certificate):

```bash
xcrun notarytool store-credentials "twin-trails" \
  --apple-id "YOUR_APPLE_ID" \
  --team-id "YOUR_TEAM_ID"
```

Verify the stored profile works:

```bash
xcrun notarytool history --keychain-profile "twin-trails"
```

(If you use a different profile name or Keychain file, pass `NOTARY_PROFILE=<name>` or `NOTARY_KEYCHAIN=<path>` to any `make release*` target.)

### 3. Verify GitHub CLI authentication

```bash
gh auth status
```

If not signed in, run `gh auth login`.

---

## Cutting a New Release (Repeatable Steps)

### Step 1. Sync `main` and create a release branch

Because `main` is branch-protected via pull requests, prepare every release on a short-lived branch:

```bash
git checkout main
git pull --ff-only --prune origin main
git checkout -b release/v0.2.1   # use your target version
```

### Step 2. Bump SemVer, sync code versions, and update `CHANGELOG.md`

Optional: add curated player-facing bullet points under `## [Unreleased]` in [CHANGELOG.md](../CHANGELOG.md). If `## [Unreleased]` is empty, `make release-prepare` automatically generates bullet entries from `git log` commits since the last `v*` tag.

Run `make release-prepare` with either a SemVer bump keyword (`patch`, `minor`, `major`) or an explicit version (`x.y.z`):

```bash
# Automatic SemVer bump from current VERSION:
make release-prepare RELEASE_BUMP=patch   # e.g. 0.2.0 -> 0.2.1
make release-prepare RELEASE_BUMP=minor   # e.g. 0.2.0 -> 0.3.0
make release-prepare RELEASE_BUMP=major   # e.g. 0.2.0 -> 1.0.0

# Or set an explicit SemVer version:
make release-prepare RELEASE_VERSION=0.2.1
```

This single command atomically updates all versioned files:
1. [VERSION](../VERSION) (read by `Makefile`, `scripts/bundle-app.sh` for `CFBundleShortVersionString`, and `scripts/release-mac.sh` for the `v<version>` tag and DMG filename).
2. [Sources/TwinTrailsEngine/TwinTrailsEngine.swift](../Sources/TwinTrailsEngine/TwinTrailsEngine.swift) (`TwinTrailsEngineInfo.version`).
3. [Sources/TwinTrailsAI/TwinTrailsAI.swift](../Sources/TwinTrailsAI/TwinTrailsAI.swift) (`TwinTrailsAIModule.version`).
4. [CHANGELOG.md](../CHANGELOG.md) (moves `## [Unreleased]` notes — or auto-generated `git log` bullets — under `## [<version>]`).

### Step 3. Run verification checks

```bash
make test
make headless-test
```

If you changed the AI model or weights in this release, also run `make benchmark-ai` and update [docs/ai-benchmarks.md](ai-benchmarks.md).

### Step 4. Commit, open a PR, and merge into `main`

Review `git diff` (especially the new section in `CHANGELOG.md`), then open and merge the PR:

```bash
git add VERSION CHANGELOG.md Sources/TwinTrailsEngine/TwinTrailsEngine.swift Sources/TwinTrailsAI/TwinTrailsAI.swift
git commit -m "Prepare release $(cat VERSION)"
git push -u origin HEAD
gh pr create --base main --title "Prepare release $(cat VERSION)" --body "Bump version and update CHANGELOG.md for release."
```

Merge the PR on GitHub, then sync local `main`:

```bash
git checkout main
git pull --ff-only --prune origin main
```

### Step 5. Build, sign, notarize, tag, and publish the DMG

`scripts/release-mac.sh` always builds cleanly from `origin/main` via `git archive` so no uncommitted local files can leak into a release.

| Command | What it does |
| --- | --- |
| `make dmg` | Local universal (`arm64` + `x86_64`) ad-hoc signed test DMG at `build/TwinTrails-<version>.dmg` (no notarization, no GitHub upload). |
| `make release-dmg` | Builds clean universal app from `origin/main`, signs with Developer ID + Hardened Runtime, creates and signs `TwinTrails-<version>.dmg`, submits to Apple notarization, staples the ticket, and verifies with `codesign`, `stapler`, and `spctl`. |
| `make release-draft` | Runs `release-dmg`, creates a GitHub draft release for `v<version>` using notes from `CHANGELOG.md`, uploads `TwinTrails-<version>.dmg`, downloads it back, and verifies byte-for-byte + Gatekeeper acceptance. |
| `make release` | Reuses the verified draft and DMG, publishes the GitHub release and creates the `v<version>` git tag on GitHub, and re-verifies the published download. |

Recommended two-step publish flow:

```bash
# 1. Build, sign, notarize, verify, and upload as a GitHub Draft Release:
make release-draft

# 2. Inspect the draft release on GitHub, then publish + create the v<version> tag:
make release
```

(You can also run `make release` directly to do both in one step.)

Artifacts are written to:
`build/distribution/v<version>/<commit>/TwinTrails-<version>.dmg`

---

## Retries, Updating a Draft, and Troubleshooting

- **Apple notarization timeout or retry**: `scripts/release-mac.sh` saves the Apple submission ID in `build/distribution/v<version>/<commit>/notary-submission.plist`. Rerunning `make release-draft` or `make release` reuses the existing signed DMG and submission ID without rebuilding.
- **Rejected notarization**: If Apple rejects a build, the script writes Apple's diagnostic report to `build/distribution/v<version>/<commit>/notary-log.json`.
- **Replacing a stale draft after merging newer commits to `main`**: If you created a draft release for `v<version>` from an older commit and then merged another PR into `main`, delete the old draft first, then rerun `make release-draft` or `make release`:
  ```bash
  gh release list --repo psenger/twin-trails
  gh release delete v0.2.0 --repo psenger/twin-trails --yes
  make release
  ```
- **Local smoke test of a signed + notarized DMG before merging to `main`**:
  ```bash
  make release-dmg RELEASE_REF=HEAD
  ```

---

## Step 6. Verify the Published Download

1. Download `TwinTrails-<version>.dmg` from the published GitHub release in a web browser (so macOS adds the quarantine flag, matching a real user download).
2. Double-click the DMG, drag **Twin Trails.app** into **Applications**, and launch it.
3. Confirm Gatekeeper opens the app cleanly with zero warnings, **About Twin Trails** shows `<version>`, Spotlight finds **Twin Trails** under **Board Games**, and solo AI gameplay works.
