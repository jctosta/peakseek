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

```sh
# Notarized release (needs Developer ID cert + stored notarytool profile)
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="peakseek-notary" \
./scripts/release.sh 0.1.0

# Unsigned local release
./scripts/release.sh 0.1.0

gh release create v0.1.0 build/PeakSeek-0.1.0.zip --generate-notes
```

Users install from the tap with `brew install --cask jctosta/peakseek/peakseek`.

See [docs/release.md](docs/release.md) for the full release, signing, and notarization guide, including one-time certificate setup, the manual step-by-step commands, verification, and troubleshooting.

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
