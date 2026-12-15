# Releasing and Distributing PeakSeek

PeakSeek is distributed as a zip of `PeakSeek.app` attached to a GitHub Release, installed through a Homebrew cask from a tap repo. The app bundle contains both `PeakSeekApp` (menu bar app) and `peakseek` (CLI), so one cask installs the app and links the CLI.

The same release carries static Linux builds of the CLI (`peakseek-<version>-linux-x86_64.tar.gz` and `-aarch64`), installed through a Homebrew formula in the same tap. `scripts/build-linux.sh` builds them with the Swift Static Linux SDK (musl) inside a Swift container, using Apple's `container` CLI or Docker, so they run on any distribution without a Swift runtime.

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
    F --> L["build-linux.sh (container)"]
    G --> L
    H --> L
    L --> I[update cask and formula sha256]
    I --> J[gh release create]
    J --> K[copy cask and formula to homebrew-peakseek tap]
```

## Release checklist

Copy this list into the release PR or a scratch note and tick it off. `X.Y.Z` is the new version.

Before building:

- [ ] `main` is clean and the latest CI run is green: `git status`, `gh run list --limit 1`.
- [ ] The rule on DeepSeek's [pricing page](https://api-docs.deepseek.com/quick_start/pricing) still says 01:00-04:00 and 06:00-10:00 UTC, Monday to Friday, excluding Chinese public holidays. If it changed, update `PeakSeekEngine` and the README first.
- [ ] Holiday data covers next year. The State Council publishes it around November: `./scripts/update-holidays.sh <next year>`, then commit `data/holidays/` and the regenerated `Sources/PeakSeekCore/BundledHolidays.swift`.
- [ ] The Developer ID certificate is still valid: `security find-identity -v -p codesigning`.
- [ ] The container runtime works for the Linux build: `container system start` (or Docker is running).

Build and notarize:

- [ ] `CODESIGN_IDENTITY="Developer ID Application: <name> (<TEAMID>)" NOTARY_PROFILE=peakseek-notary ./scripts/release.sh X.Y.Z`
- [ ] The output shows `status: Accepted` and `source=Notarized Developer ID`.
- [ ] `syspolicy_check distribution build/PeakSeek.app` reports the app is ready for distribution.
- [ ] `build/PeakSeek.app/Contents/MacOS/peakseek --version` prints `peakseek X.Y.Z`.
- [ ] The Linux binary runs on a distribution without Swift: `container run --rm --volume "$PWD/build:/b" ubuntu:24.04 sh -c 'tar -xzf /b/peakseek-X.Y.Z-linux-aarch64.tar.gz -C /tmp && /tmp/peakseek-X.Y.Z-linux-aarch64/peakseek --version'` prints `peakseek X.Y.Z`.

Publish:

- [ ] Commit the version stamp (`Sources/PeakSeekCore/Version.swift`), the cask (`homebrew/Casks/peakseek.rb`) and the formula (`homebrew/Formula/peakseek.rb`) as "Release X.Y.Z" and push.
- [ ] `gh release create vX.Y.Z build/PeakSeek-X.Y.Z.zip build/peakseek-X.Y.Z-linux-x86_64.tar.gz build/peakseek-X.Y.Z-linux-aarch64.tar.gz --title "PeakSeek X.Y.Z" --generate-notes`
- [ ] The uploaded files match the cask and formula: `gh release download vX.Y.Z -D "$(mktemp -d)"`, then compare `shasum -a 256` with each `sha256`.
- [ ] Copy `homebrew/Casks/peakseek.rb` to `Casks/peakseek.rb` and `homebrew/Formula/peakseek.rb` to `Formula/peakseek.rb` in the `jctosta/homebrew-peakseek` tap, commit as "Update PeakSeek to X.Y.Z" and push.

Verify as a user:

- [ ] `brew update && brew audit --cask --strict jctosta/peakseek/peakseek` and `brew audit --formula --strict jctosta/peakseek/peakseek` pass.
- [ ] `brew upgrade --cask peakseek` (or `brew install --cask jctosta/peakseek/peakseek`) works, and `peakseek --version` prints `X.Y.Z`.
- [ ] The installed app opens without a Gatekeeper warning beyond the usual first-launch confirmation, and the menu bar icon matches the current status.

## Prerequisites

- macOS with Xcode Command Line Tools (SwiftPM, `codesign`, `ditto`, `xcrun`, `spctl`).
- `gh` CLI authenticated for publishing releases.
- A public GitHub repository; defaults assume `jctosta/peakseek`. Edit the `url` and `homepage` in `homebrew/Casks/peakseek.rb` if your repo differs.
- For notarized releases: an Apple Developer Program membership and a `Developer ID Application` certificate.
- For the Linux builds: Apple's `container` CLI (`container system start`) or Docker. The first run downloads the Swift image and the Static Linux SDK, and caches the SDK in `~/Library/Caches/peakseek/swiftpm`.
- For installing: a separate tap repository named `homebrew-peakseek` containing `Casks/peakseek.rb` and `Formula/peakseek.rb`.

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

`release.sh` runs `swift test`, sets `peakSeekVersion` in `Sources/PeakSeekCore/Version.swift` (the CLI and the app's `Info.plist` both read it), then builds a universal (arm64 + x86_64) app by default (`UNIVERSAL=0` for host-only), writes `build/PeakSeek-<version>.zip`, prints its SHA-256, and updates `version`/`sha256` in `homebrew/Casks/peakseek.rb`. When both environment variables are set it also submits for notarization, staples the ticket, re-zips, and runs a Gatekeeper assessment.

Key script behaviour:

- `build-app.sh` signs `Contents/MacOS/peakseek` first, then `PeakSeek.app`, using `--options runtime --timestamp` and no `--deep`, and verifies the bundle.
- `release.sh` errors out if `NOTARY_PROFILE` is set without `CODESIGN_IDENTITY`.
- Notarization is done on the zip; the ticket is stapled to the app, then the zip is rebuilt because stapling modifies the bundle. The final zip's checksum is what goes in the cask.
- Without `CODESIGN_IDENTITY` the artifact is signed ad hoc, which runs locally and gets notification permission, but Gatekeeper rejects it on other Macs; without `NOTARY_PROFILE` it is signed but not notarized. The script prints a note in both cases.

### Manual steps (reference)

The automated script performs these steps; use them when debugging or running pieces by hand.

1. Build the universal app:

   ```sh
   UNIVERSAL=1 ./scripts/build-app.sh   # version comes from Sources/PeakSeekCore/Version.swift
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
2. Publish the GitHub Release with the final zip and the Linux tarballs:

   ```sh
   gh release create v0.1.0 build/PeakSeek-0.1.0.zip \
     build/peakseek-0.1.0-linux-x86_64.tar.gz build/peakseek-0.1.0-linux-aarch64.tar.gz \
     --generate-notes
   ```

3. Copy `homebrew/Casks/peakseek.rb` and `homebrew/Formula/peakseek.rb` into the `homebrew-peakseek` tap repository under `Casks/` and `Formula/` and push them.
4. Verify installation instructions for users:

   ```sh
   brew install --cask jctosta/peakseek/peakseek   # macOS
   brew install jctosta/peakseek/peakseek          # Linux
   ```

## Notes

- The release zip must be the one produced after stapling, and the cask `sha256` must match that exact file. Re-running `release.sh` rebuilds the zip and updates the checksum, so copy the cask after the final run.
- Publish notarized builds only. Gatekeeper blocks unsigned or unnotarized apps that Homebrew installs, because Homebrew 5 removed `--no-quarantine`. macOS 15 also removed the right-click -> Open bypass. Users must then click Open Anyway in System Settings -> Privacy & Security, or run `xattr -d com.apple.quarantine /Applications/PeakSeek.app`. Locally built apps are unaffected.
- Cut a release every year after the State Council publishes the next year's holiday schedule (around November). Run `./scripts/update-holidays.sh <next year>` first. Without that data, the app reports holidays in the new year as peak, with a warning.
