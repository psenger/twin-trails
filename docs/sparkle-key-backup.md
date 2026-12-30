# Backing up and restoring the Sparkle 2 Ed25519 signing key

This guide documents how to back up, verify, restore, and optionally use in CI
the Sparkle 2 Ed25519 update-signing key for `<App Name>` (`<owner>/<repo>`)
with **Strongbox** (or any KeePass-compatible password manager).

> **Never commit the private key** to git, paste it into chat/issues, or print
> it to terminal output. Only the public key (`SUPublicEDKey`) belongs in
> `Info.plist`.

## Prerequisites

- macOS with Sparkle 2 resolved via SwiftPM (so `generate_keys` is available at
  `.build/artifacts/sparkle/Sparkle/bin/generate_keys`, or set
  `SPARKLE_BIN` to the directory containing `generate_keys`).
- **Strongbox** installed and unlocked.

## 1. Export the private key from macOS Keychain

Use a restrictive `umask` and a temporary file created with `mktemp`, and never
print the file's contents to the terminal:

```bash
SPARKLE_BIN="${SPARKLE_BIN:-.build/artifacts/sparkle/Sparkle/bin}"
umask 077
tmp_key="$(mktemp -t sparkle-ed-key)"
"$SPARKLE_BIN/generate_keys" --account "<keychain-account>" -x "$tmp_key"
```

## 2. Save the key in Strongbox and clear the clipboard

Copy the temporary file directly to the clipboard, paste it into a new
Strongbox entry (for example as the password or a protected field), and
immediately clear the clipboard:

```bash
pbcopy < "$tmp_key"
# Paste into Strongbox and save the entry, then immediately clear the clipboard:
printf '' | pbcopy
```

## 3. Delete the temporary key file

Remove the temporary file and unset the shell variable as soon as the key is
safely saved in Strongbox:

```bash
rm -f "$tmp_key"
unset tmp_key
```

## 4. Verify the backup

Copy the saved key from Strongbox back into a fresh temporary file and confirm
its derived public key matches `SUPublicEDKey` in `<App Name>.app`'s
`Info.plist`:

```bash
umask 077
verify_key="$(mktemp -t sparkle-ed-verify)"
pbpaste > "$verify_key"
printf '' | pbcopy

"$SPARKLE_BIN/generate_keys" -f "$verify_key" -p
plutil -extract SUPublicEDKey raw "<path/to/<App Name>.app/Contents/Info.plist>"

rm -f "$verify_key"
unset verify_key
```

Both commands must print the exact same base64 public key. If they differ, do
not delete your existing Keychain entry until the backup matches.

## 5. Restore the key onto a new Mac

Copy the saved key from Strongbox to the clipboard, import it into the new
Mac's Keychain under `<keychain-account>`, and clean up immediately:

```bash
SPARKLE_BIN="${SPARKLE_BIN:-.build/artifacts/sparkle/Sparkle/bin}"
umask 077
restore_key="$(mktemp -t sparkle-ed-restore)"
pbpaste > "$restore_key"
printf '' | pbcopy

"$SPARKLE_BIN/generate_keys" --account "<keychain-account>" -f "$restore_key"

rm -f "$restore_key"
unset restore_key
```

Verify the restored Keychain entry matches `SUPublicEDKey`:

```bash
"$SPARKLE_BIN/generate_keys" --account "<keychain-account>" -p
```

## 6. Optional: Use the key in CI

If you automate appcast signing in GitHub Actions:

1. Store the exported private key in an encrypted environment secret named
   `SPARKLE_ED_PRIVATE_KEY` (inside a protected release environment restricted
   to the default branch or release tags).
2. At runtime in the release job, write the secret to a `chmod 600` file in
   `$RUNNER_TEMP` with `umask 077`, pass `--ed-key-file "$key_file"` to
   `generate_appcast`, and delete the file in an `always()` cleanup step.
3. Never echo the secret or upload the key file as a workflow artifact.
