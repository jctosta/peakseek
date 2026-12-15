#!/usr/bin/env bash
# Build a distributable zip of PeakSeek.app and static Linux CLI tarballs, then refresh
# the Homebrew cask (macOS) and formula (Linux) with the new version and checksums.
# The Linux build runs in a container (see scripts/build-linux.sh).
# Usage: scripts/release.sh <version>       (e.g. scripts/release.sh 0.1.0)
#
# Environment:
#   UNIVERSAL=1            build arm64 + x86_64 (default: 1)
#   CODESIGN_IDENTITY      "Developer ID Application: ..." to sign the app and CLI
#   NOTARY_PROFILE         notarytool keychain profile; requires CODESIGN_IDENTITY.
#                          When set, submits for notarization, staples, then re-zips.
set -euo pipefail

if [ "$#" -ne 1 ]; then
    echo "Usage: scripts/release.sh <version>" >&2
    exit 64
fi

if [ -n "${NOTARY_PROFILE:-}" ] && [ -z "${CODESIGN_IDENTITY:-}" ]; then
    echo "NOTARY_PROFILE requires CODESIGN_IDENTITY to be set" >&2
    exit 64
fi

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "${script_dir}/.." && pwd)"

version="$1"
version="${version#v}"

(cd "${repo_dir}" && swift test)

# Stamp the version into the source; the CLI and the app's Info.plist both read it.
sed -i '' -E "s/^public let peakSeekVersion = \".*\"$/public let peakSeekVersion = \"${version}\"/" \
    "${repo_dir}/Sources/PeakSeekCore/Version.swift"

UNIVERSAL="${UNIVERSAL:-1}" "${script_dir}/build-app.sh"

app_dir="${repo_dir}/build/PeakSeek.app"
zip_path="${repo_dir}/build/PeakSeek-${version}.zip"

make_zip() {
    rm -f "${zip_path}"
    ditto -c -k --keepParent "${app_dir}" "${zip_path}"
}

make_zip

if [ -n "${NOTARY_PROFILE:-}" ]; then
    echo "Submitting for notarization (profile: ${NOTARY_PROFILE})"
    xcrun notarytool submit "${zip_path}" --keychain-profile "${NOTARY_PROFILE}" --wait

    echo "Stapling notarization ticket"
    xcrun stapler staple "${app_dir}"
    xcrun stapler validate "${app_dir}"

    # Stapling modifies the bundle, so rebuild the distributable zip.
    make_zip

    spctl --assess --type execute --verbose=4 "${app_dir}"
fi

"${script_dir}/build-linux.sh"

sha="$(shasum -a 256 "${zip_path}" | awk '{print $1}')"

cask_path="${repo_dir}/homebrew/Casks/peakseek.rb"
if [ -f "${cask_path}" ]; then
    sed -i '' -E "s/version \"[^\"]+\"/version \"${version}\"/" "${cask_path}"
    sed -i '' -E "s/sha256 \"[^\"]+\"/sha256 \"${sha}\"/" "${cask_path}"
fi

linux_x86="${repo_dir}/build/peakseek-${version}-linux-x86_64.tar.gz"
linux_arm="${repo_dir}/build/peakseek-${version}-linux-aarch64.tar.gz"
sha_x86="$(shasum -a 256 "${linux_x86}" | awk '{print $1}')"
sha_arm="$(shasum -a 256 "${linux_arm}" | awk '{print $1}')"

formula_path="${repo_dir}/homebrew/Formula/peakseek.rb"
# Homebrew reads the formula's version from the URL, so the URLs carry it.
sed -i '' -E "s#download/v[^/]+/peakseek-[^/]+-linux-#download/v${version}/peakseek-${version}-linux-#" "${formula_path}"
# The formula picks the tarball with `if Hardware::CPU.arm? ... else ... end`.
sed -i '' -E "/Hardware::CPU.arm\?/,/else/ s/sha256 \"[^\"]+\"/sha256 \"${sha_arm}\"/" "${formula_path}"
sed -i '' -E "/^  else/,/^  end/ s/sha256 \"[^\"]+\"/sha256 \"${sha_x86}\"/" "${formula_path}"

echo "Artifacts:"
echo "  ${zip_path}  ${sha}"
echo "  ${linux_x86}  ${sha_x86}"
echo "  ${linux_arm}  ${sha_arm}"
if [ -f "${cask_path}" ]; then
    echo "Updated:  ${cask_path}"
fi
echo "Updated:  ${formula_path}"
if [ -z "${CODESIGN_IDENTITY:-}" ]; then
    echo "Note: ad hoc signed build. Set CODESIGN_IDENTITY and NOTARY_PROFILE for notarized releases."
elif [ -z "${NOTARY_PROFILE:-}" ]; then
    echo "Note: signed but not notarized. Set NOTARY_PROFILE to notarize and staple."
fi
echo
echo "Next steps:"
echo "  gh release create v${version} '${zip_path}' '${linux_x86}' '${linux_arm}' --generate-notes"
echo "  Copy homebrew/Casks/peakseek.rb and homebrew/Formula/peakseek.rb into your homebrew-peakseek tap repo and push."
