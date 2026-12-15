# Releasing and Distributing PeakSeek

PeakSeek is distributed as a zip of `PeakSeek.app` attached to a GitHub Release, installed through a Homebrew cask from a tap repo. The app bundle contains both `PeakSeekApp` (menu bar app) and `peakseek` (CLI), so one cask installs the app and links the CLI.

## Overview

```mermaid
flowchart LR
    A[swift test] --> B[build-app.sh]
    B --> C{"CODESIGN_IDENTITY set?"}
    C -- no --> G[ad hoc signed zip]
    C -- yes --> D["sign CLI, then app"]
    D --> E{"NOTARY_PROFILE set?"}
    E -- no --> H[signed zip]
    E -- yes --> F["zip, notarytool submit, staple, re-zip"]
    F --> I[update cask sha256]
    G --> I
    H --> I
    I --> J[gh release create]
    J --> K[copy cask to homebrew-peakseek tap]
```

## Prerequisites

- macOS with Xcode Command Line Tools (SwiftPM, `codesign`, `ditto`, `xcrun`, `spctl`).
- `gh` CLI authenticated for publishing releases.
- A public GitHub repository; defaults assume `jctosta/peakseek`. Edit the `url` and `homepage` in `homebrew/Casks/peakseek.rb` if your repo differs.
- For notarized releases: an Apple Developer Program membership and a `Developer ID Application` certificate.
- For installing the cask: a separate tap repository named `homebrew-peakseek` containing `Casks/peakseek.rb`.

## One-time signing setup

1. Join the Apple Developer Program and note your Team ID.
2. Create a `Developer ID Application` certificate. Easiest in Xcode: Settings -> Accounts -> select team -> Manage Certificates -> `+` -> Developer ID Application. Confirm it is installed:

   ```sh
   security find-identity -v -p codesigning
   # "Developer ID Application: Your Name (TEAMID)"
   ```

3. Store notarization credentials in the login keychain. Use an Apple ID app-specific password from account.apple.com, or an App Store Connect API key for CI:

   ```sh
   xcrun notarytool store-credentials "peakseek-notary" \
     --apple-id "you@example.com" \
     --team-id "TEAMID"
   ```

   Leave out `--password`: notarytool prompts for it, so the password never lands in shell history.

No entitlements file is required; the app and CLI have no special capabilities.

## Release flow

### Automated (recommended)

Signed and notarized release:

```sh
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="peakseek-notary" \
./scripts/release.sh 0.1.0
```

Ad hoc signed local release (no Apple credentials):

```sh
./scripts/release.sh 0.1.0
```

`release.sh` runs `swift test`, then builds a universal (arm64 + x86_64) app by default (`UNIVERSAL=0` for host-only), writes `build/PeakSeek-<version>.zip`, prints its SHA-256, and updates `version`/`sha256` in `homebrew/Casks/peakseek.rb`. When both environment variables are set it also submits for notarization, staples the ticket, re-zips, and runs a Gatekeeper assessment.

Key script behaviour:

- `build-app.sh` signs `Contents/MacOS/peakseek` first, then `PeakSeek.app`, using `--options runtime --timestamp` and no `--deep`, and verifies the bundle.
- `release.sh` errors out if `NOTARY_PROFILE` is set without `CODESIGN_IDENTITY`.
- Notarization is done on the zip; the ticket is stapled to the app, then the zip is rebuilt because stapling modifies the bundle. The final zip's checksum is what goes in the cask.
- Without `CODESIGN_IDENTITY` the artifact is signed ad hoc, which runs locally and gets notification permission, but Gatekeeper rejects it on other Macs; without `NOTARY_PROFILE` it is signed but not notarized. The script prints a note in both cases.

### Manual steps (reference)

The automated script performs these steps; use them when debugging or running pieces by hand.

1. Build the universal app:

   ```sh
   VERSION=0.1.0 UNIVERSAL=1 ./scripts/build-app.sh
   ```

2. Sign inside-out (embedded CLI first, then outer app bundle):

   ```sh
   IDENTITY="Developer ID Application: Your Name (TEAMID)"

   codesign --force --options runtime --timestamp --sign "$IDENTITY" \
     build/PeakSeek.app/Contents/MacOS/peakseek
   codesign --force --options runtime --timestamp --sign "$IDENTITY" \
     build/PeakSeek.app

   codesign --verify --strict --verbose=2 build/PeakSeek.app
   ```

3. Zip and notarize:

   ```sh
   ditto -c -k --keepParent build/PeakSeek.app build/PeakSeek-0.1.0.zip
   xcrun notarytool submit build/PeakSeek-0.1.0.zip \
     --keychain-profile "peakseek-notary" --wait
   ```

   If the submission is rejected, inspect the log with:

   ```sh
   xcrun notarytool log <submission-id> --keychain-profile "peakseek-notary"
   ```

4. Staple the ticket and rebuild the final distributable zip:

   ```sh
   xcrun stapler staple build/PeakSeek.app
   xcrun stapler validate build/PeakSeek.app

   rm -f build/PeakSeek-0.1.0.zip
   ditto -c -k --keepParent build/PeakSeek.app build/PeakSeek-0.1.0.zip
   ```

5. Verify Gatekeeper acceptance and compute the cask checksum:

   ```sh
   spctl --assess --type execute --verbose=4 build/PeakSeek.app
   # accepted, source=Notarized Developer ID

   shasum -a 256 build/PeakSeek-0.1.0.zip
   ```

## Publishing

1. Run the release script for the version, with signing and notarization variables when available.
2. Publish the GitHub Release with the final zip:

   ```sh
   gh release create v0.1.0 build/PeakSeek-0.1.0.zip --generate-notes
   ```

3. Copy `homebrew/Casks/peakseek.rb` into the `homebrew-peakseek` tap repository under `Casks/peakseek.rb` and push it.
4. Verify installation instructions for users:

   ```sh
   brew install --cask jctosta/peakseek/peakseek
   ```

## Notes

- The release zip must be the one produced after stapling, and the cask `sha256` must match that exact file. Re-running `release.sh` rebuilds the zip and updates the checksum, so copy the cask after the final run.
- Publish notarized builds only. Gatekeeper blocks unsigned or unnotarized apps that Homebrew installs, because Homebrew 5 removed `--no-quarantine`. macOS 15 also removed the right-click -> Open bypass. Users must then click Open Anyway in System Settings -> Privacy & Security, or run `xattr -d com.apple.quarantine /Applications/PeakSeek.app`. Locally built apps are unaffected.
- Cut a release every year after the State Council publishes the next year's holiday schedule (around November). Run `./scripts/update-holidays.sh <next year>` first. Without that data, the app reports holidays in the new year as peak, with a warning.
