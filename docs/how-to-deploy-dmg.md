# Publish Twin Trails for macOS

This guide produces `TwinTrails-<version>.dmg` for macOS 14 or later on Apple silicon and Intel Macs. Publish the signed and notarized disk image on [Twin Trails Releases](https://github.com/psenger/twin-trails/releases).

Use a Mac with Xcode / Swift 6 toolchain, an Apple Developer Program team, and GitHub CLI (`gh`) signed in to an account that can publish releases in `psenger/twin-trails`.

`make dmg` creates a local universal test image at `build/TwinTrails-<version>.dmg` with an ad hoc signed app. The release targets build the signed, notarized distribution image in `build/distribution/v<version>/<commit>/` and attach it to GitHub Releases.

## 1. Create the signing certificate

Check that **Developer ID Application** is available for your Apple Developer Program team. The identity appears when Keychain has the certificate and its private key:

```bash
security find-identity -v -p codesigning
```

If you need a certificate, sign in to Xcode as the team's Account Holder. In **Settings → Accounts**, select the team, open **Manage Certificates**, click **+**, and select **Developer ID Application**. When several Developer ID identities are installed, pass the intended 40-character SHA-1 fingerprint with `SIGNING_IDENTITY=<fingerprint>`.

## 2. Store the notarization credentials

Set up the `twintrails-notary` Keychain profile once on the Mac that submits builds. Use the Team ID for the same Apple Developer Program team as your signing identity:

```bash
xcrun notarytool store-credentials "twintrails-notary" \
  --apple-id "you@example.com" \
  --team-id "YOUR_TEAM_ID"
```

Enter an app-specific password from your Apple Account at the secure prompt. `notarytool` stores the credentials in Keychain.

## 3. Prepare a version

Add player-facing changes under `## [Unreleased]` in [CHANGELOG.md](../CHANGELOG.md). When ready to cut a release, run:

```bash
make release-prepare RELEASE_VERSION=0.2.0
make test
```

This updates [VERSION](../VERSION) and moves the `[Unreleased]` notes into `## [0.2.0]` in `CHANGELOG.md`. Review, commit, and push to `origin/main` before publishing.

## 4. Build, sign, notarize, and publish the DMG

Sign in with `gh auth login` if needed, then run the target for the outcome you want:

| Command | Result |
| --- | --- |
| `make dmg` | Build a local universal (`arm64` + `x86_64`) ad-hoc signed DMG at `build/TwinTrails-<version>.dmg`. |
| `make release-dmg` | Build a clean universal app from `origin/main`, Developer ID sign with Hardened Runtime, create & sign the DMG, notarize with Apple, staple, and verify with `codesign`, `stapler`, and `spctl`. |
| `make release-draft` | Build and verify the signed/notarized DMG, then attach it to a GitHub release draft with notes from `CHANGELOG.md`. |
| `make release` | Verify the draft download byte-for-byte, publish the release and `v<version>` tag, and re-verify the published DMG. |

```bash
make release
```

A retry reuses a matching signed DMG and its saved Apple submission ID in `build/distribution/v<version>/<commit>/notary-submission.plist`. If Apple is still processing the image when the wait times out, rerun the same target. A rejected submission writes `notary-log.json` beside the DMG.

If your notarization profile is stored in a specific Keychain or under a different profile name, pass `NOTARY_KEYCHAIN` or `NOTARY_PROFILE`:

```bash
make release NOTARY_KEYCHAIN="$HOME/Library/Keychains/login.keychain-db"
```

## 5. Verify the published download

Download the DMG from the published release in a browser. Open it, drag **Twin Trails** to **Applications**, and launch it. Confirm Gatekeeper allows it to open cleanly and **About Twin Trails** shows the release version.
