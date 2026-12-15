#!/usr/bin/env bash
# Refresh vendored Chinese holiday data from NateScarlet/holiday-cn (MIT), then
# regenerate Sources/PeakSeekCore/BundledHolidays.swift from it.
# Usage: scripts/update-holidays.sh [year ...]
# Without arguments, refreshes the default vendored years (2025 2026 2027).
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dest_dir="${script_dir}/../data/holidays"
base_url="https://raw.githubusercontent.com/NateScarlet/holiday-cn/master"

if [ "$#" -eq 0 ]; then
    set -- 2025 2026 2027
fi

mkdir -p "${dest_dir}"
for year in "$@"; do
    echo "Fetching ${year}.json"
    curl -fsSL "${base_url}/${year}.json" -o "${dest_dir}/${year}.json"
done

echo "Holiday data updated in ${dest_dir}"
swift "${script_dir}/generate-holidays.swift"
