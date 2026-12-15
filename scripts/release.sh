#!/usr/bin/env bash
# Build a distributable zip of PeakSeek.app, print its sha256, and refresh the Homebrew cask.
# Usage: scripts/release.sh <version>       (e.g. scripts/release.sh 0.1.0)
set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage: scripts/release.sh <version>" >&2
    exit 64
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "${script_dir}/.." && pwd)"

version="$1"
version="${version#v}"

VERSION="${version}" UNIVERSAL="${UNIVERSAL:-1}" "${script_dir}/build-app.sh"

app_dir="${repo_dir}/build/PeakSeek.app"
zip_path="${repo_dir}/build/PeakSeek-${version}.zip"
rm -f "${zip_path}"
ditto -c -k --keepParent "${app_dir}" "${zip_path}"

sha="$(shasum -a 256 "${zip_path}" | awk '{print $1}')"

cask_path="${repo_dir}/homebrew/Casks/peakseek.rb"
if [ -f "${cask_path}" ]; then
    sed -i '' -E "s/version \"[^\"]+\"/version \"${version}\"/" "${cask_path}"
    sed -i '' -E "s/sha256 \"[^\"]+\"/sha256 \"${sha}\"/" "${cask_path}"
fi

echo "Artifact: ${zip_path}"
echo "SHA-256:  ${sha}"
if [ -f "${cask_path}" ]; then
    echo "Updated:  ${cask_path}"
fi
echo
echo "Next steps:"
echo "  gh release create v${version} '${zip_path}' --generate-notes"
echo "  Copy homebrew/Casks/peakseek.rb into your homebrew-peakseek tap repo and push."
