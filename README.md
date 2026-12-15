# PeakSeek

[![CI](https://github.com/jctosta/peakseek/actions/workflows/ci.yml/badge.svg)](https://github.com/jctosta/peakseek/actions/workflows/ci.yml)

Website: https://jctosta.github.io/peakseek/

Small macOS utility that reports whether DeepSeek API pricing is currently in peak or off-peak hours, and how long until the next change.

Peak hours are 01:00-04:00 and 06:00-10:00 UTC, Monday through Friday, excluding Chinese public holidays. All other hours are off-peak, including weekends and Chinese public holidays in full. Weekends are treated literally as off-peak, even when China designates a make-up workday (调休).

The rule comes from the footnote on DeepSeek's [pricing page](https://api-docs.deepseek.com/quick_start/pricing). It is hard-coded, so if DeepSeek changes its hours, PeakSeek reports the old schedule until a new release ships. Check the pricing page when the cost matters.

PeakSeek is an unofficial tool. It is not affiliated with, endorsed by, or sponsored by DeepSeek.

## CLI

```sh
swift run peakseek
# peak — until 04:00 UTC (01:00 local) in 2h 36m

swift run peakseek --json
# {"next_change_local":"2026-12-15T01:00:00-03:00", ...}
```

`peakseek --version` prints the installed version.

Exit code is `0` for off-peak and `1` for peak. Missing holiday data for a year falls back to the plain Monday-Friday rule and emits a warning on stderr (and in the JSON `warning` field).

### Linux

The CLI also runs on Linux (the menu bar app is macOS only). Releases ship static x86_64 and aarch64 binaries with no dependencies. Install with Homebrew on Linux:

```sh
brew install jctosta/peakseek/peakseek
```

Or download `peakseek-<version>-linux-<arch>.tar.gz` from [Releases](https://github.com/jctosta/peakseek/releases) and put `peakseek` on your `PATH`. Local times need the system time zone database (the `tzdata` package), which desktop and server distributions include. In a minimal container image without it, a named `TZ` such as `Asia/Tokyo` crashes Foundation, so install `tzdata` or leave `TZ` unset. To build from source with Swift 6:

```sh
swift build -c release --product peakseek
cp "$(swift build -c release --show-bin-path)/peakseek" ~/.local/bin/
```

## Menu bar app

```sh
./scripts/build-app.sh
open build/PeakSeek.app
```

The menu bar icon shows a solid disc with an exclamation mark during peak hours and a ring with a thumbs-up during off-peak. Clicking it opens a popover with the current status, countdown to the next change, the off-peak window, any holiday note or warning, Refresh and Quit.

The popover also has two toggles:

- **Launch at login** starts PeakSeek when you log in.
- **Notify when off-peak starts** posts a macOS notification when the status changes from peak to off-peak.

The app icon is a 24-hour UTC dial with the peak windows in orange. `scripts/make-icon.swift` draws it, and `build-app.sh` runs that script on every build.

## Distribution (Homebrew cask)

The app bundle contains both `PeakSeekApp` and the `peakseek` CLI, so a single cask installs the menu bar app and links the CLI.

```sh
# Notarized release (needs Developer ID cert + stored notarytool profile)
CODESIGN_IDENTITY="Developer ID Application: Your Name (TEAMID)" \
NOTARY_PROFILE="peakseek-notary" \
./scripts/release.sh 0.1.0

# Ad hoc signed local release
./scripts/release.sh 0.1.0

gh release create v0.1.0 build/PeakSeek-0.1.0.zip --generate-notes
```

Users install from the tap with `brew install --cask jctosta/peakseek/peakseek` on macOS, or `brew install jctosta/peakseek/peakseek` (a formula with the static binaries) on Linux.

See [docs/release.md](docs/release.md) for the full release, signing, and notarization guide, including one-time certificate setup, the manual step-by-step commands, verification, and troubleshooting.

## Holiday data

Chinese public holiday schedules are vendored from [NateScarlet/holiday-cn](https://github.com/NateScarlet/holiday-cn) (MIT, see `data/holidays/LICENSE`) for 2025-2027 under `data/holidays/`. `scripts/generate-holidays.swift` compiles them into `Sources/PeakSeekCore/BundledHolidays.swift`, and a test fails if the two drift apart. Holidays in a year without data are reported as peak, with a warning. The State Council publishes the next year's schedule around November, so refresh the data and cut a release every year after that. The update script regenerates the Swift file:

```sh
./scripts/update-holidays.sh        # default years 2025 2026 2027
./scripts/update-holidays.sh 2028   # add another year
```

## Tests

```sh
swift test
```

## License

MIT, see [LICENSE](LICENSE). The vendored holiday data keeps its own MIT license from holiday-cn.
