# PeakSeek

Small macOS utility that reports whether DeepSeek API pricing is currently in peak or off-peak hours, and how long until the next change.

Peak hours are 01:00-04:00 and 06:00-10:00 UTC, Monday through Friday, excluding Chinese public holidays. All other hours are off-peak, including weekends and Chinese public holidays in full. Weekends are treated literally as off-peak, even when China designates a make-up workday (调休).

## CLI

```sh
swift run peakseek
# peak — until 04:00 UTC (01:00 local) in 2h 36m

swift run peakseek --json
# {"next_change_local":"2026-12-15T01:00:00-03:00", ...}
```

Exit code is `0` for off-peak and `1` for peak. Missing holiday data for a year falls back to the plain Monday-Friday rule and emits a warning on stderr (and in the JSON `warning` field).

## Menu bar app

```sh
./scripts/build-app.sh
open build/PeakSeek.app
```

The menu bar icon shows a flame during peak hours and a moon during off-peak. Clicking it opens a popover with the current status, countdown to the next change, the off-peak window, any holiday note or warning, Refresh and Quit.

## Distribution (Homebrew cask)

The app bundle contains both `PeakSeekApp` and the `peakseek` CLI, so a single cask installs the menu bar app and links the CLI.

1. Create a public GitHub repo (defaults assume `jctosta/peakseek`; edit the URL/homepage in `homebrew/Casks/peakseek.rb` if yours differs).
2. Build the universal zip and refresh the cask:

   ```sh
   ./scripts/release.sh 0.1.0
   ```

   This writes `build/PeakSeek-0.1.0.zip`, prints its SHA-256, and updates `version`/`sha256` in `homebrew/Casks/peakseek.rb`.
3. Publish the GitHub release with the zip:

   ```sh
   gh release create v0.1.0 build/PeakSeek-0.1.0.zip --generate-notes
   ```
4. Create a tap repo named `homebrew-peakseek` containing `Casks/peakseek.rb` (copy this repo's `homebrew/Casks/peakseek.rb`), then users install with:

   ```sh
   brew install --cask jctosta/peakseek/peakseek
   ```

### Signing and notarization

`build-app.sh` signs the embedded CLI then the app bundle (hardened runtime + timestamp) when `CODESIGN_IDENTITY` is set. `release.sh` also notarizes and staples when `NOTARY_PROFILE` is set:

```sh
# One-time: install a "Developer ID Application" certificate, then store credentials
xcrun notarytool store-credentials "peakseek-notary" \
  --apple-id "you@example.com" --team-id "TEAMID" --password "app-specific-password"

# Notarized release
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="peakseek-notary" \
./scripts/release.sh 0.1.0
```

Flow when both are set: build -> sign CLI and app -> zip -> `notarytool submit --wait` -> `stapler staple`/`validate` -> re-zip -> `spctl --assess` -> update cask SHA-256. Without those variables the scripts still produce an unsigned local build and zip.

Notes:
- Unsigned/unnotarized artifacts require right-click → Open (or removing the quarantine attribute) on other Macs. Locally built apps are unaffected.
- `UNIVERSAL=1` is the default for `release.sh` (arm64 + x86_64); set `UNIVERSAL=0` for a host-only build. `build-app.sh` accepts `VERSION`, `UNIVERSAL` and `CODESIGN_IDENTITY` directly.

## Holiday data

Chinese public holiday schedules are vendored from [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn) (MIT) for 2025-2027 under `Sources/PeakSeekCore/Resources/holidays/`. Refresh them before each new year, or when a new schedule is gazetted:

```sh
./scripts/update-holidays.sh        # default years 2025 2026 2027
./scripts/update-holidays.sh 2028   # add another year
```

## Tests

```sh
swift test
```
