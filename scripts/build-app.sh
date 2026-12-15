#!/usr/bin/env bash
# Build PeakSeek.app (menu bar app + bundled peakseek CLI, no Dock icon) into build/PeakSeek.app.
# The version comes from peakSeekVersion in Sources/PeakSeekCore/Version.swift.
# Environment:
#   UNIVERSAL=1       build a universal arm64 + x86_64 binary (default: host arch only)
#   CODESIGN_IDENTITY "Developer ID Application: ..." to sign with hardened runtime + timestamp
#                     (default: ad hoc signature, enough to run locally but not for Gatekeeper)
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "${script_dir}/.." && pwd)"
cd "${repo_dir}"

VERSION="$(sed -n -E 's/^public let peakSeekVersion = "(.+)"$/\1/p' Sources/PeakSeekCore/Version.swift)"
if [ -z "${VERSION}" ]; then
    echo "could not read peakSeekVersion from Sources/PeakSeekCore/Version.swift" >&2
    exit 1
fi
UNIVERSAL="${UNIVERSAL:-0}"
MIN_MACOS="14.0"

host_bin_dir() {
    swift build -c release --show-bin-path
}

if [ "${UNIVERSAL}" = "1" ]; then
    arm_triple="arm64-apple-macosx${MIN_MACOS}"
    x86_triple="x86_64-apple-macosx${MIN_MACOS}"
    arm_scratch=".build/arm64"
    x86_scratch=".build/x86_64"

    swift build -c release --product PeakSeekApp --triple "${arm_triple}" --scratch-path "${arm_scratch}"
    swift build -c release --product peakseek --triple "${arm_triple}" --scratch-path "${arm_scratch}"
    swift build -c release --product PeakSeekApp --triple "${x86_triple}" --scratch-path "${x86_scratch}"
    swift build -c release --product peakseek --triple "${x86_triple}" --scratch-path "${x86_scratch}"

    arm_bin="$(swift build -c release --triple "${arm_triple}" --scratch-path "${arm_scratch}" --show-bin-path)"
    x86_bin="$(swift build -c release --triple "${x86_triple}" --scratch-path "${x86_scratch}" --show-bin-path)"

    stage_dir="${repo_dir}/build/universal"
    mkdir -p "${stage_dir}"
    lipo -create "${arm_bin}/PeakSeekApp" "${x86_bin}/PeakSeekApp" -output "${stage_dir}/PeakSeekApp"
    lipo -create "${arm_bin}/peakseek" "${x86_bin}/peakseek" -output "${stage_dir}/peakseek"

    app_source_dir="${stage_dir}"
else
    swift build -c release --product PeakSeekApp
    swift build -c release --product peakseek

    host_bin="$(host_bin_dir)"
    app_source_dir="${host_bin}"
fi

app_dir="${repo_dir}/build/PeakSeek.app"
contents_dir="${app_dir}/Contents"
macos_dir="${contents_dir}/MacOS"
resources_dir="${contents_dir}/Resources"

# Start from an empty bundle so an old signature, stapled ticket or removed
# resource never leaks into this build. The old bundle is moved to a temp dir.
if [ -e "${app_dir}" ]; then
    mv "${app_dir}" "$(mktemp -d)/"
fi

mkdir -p "${macos_dir}" "${resources_dir}"
cp "${app_source_dir}/PeakSeekApp" "${macos_dir}/PeakSeekApp"
cp "${app_source_dir}/peakseek" "${macos_dir}/peakseek"

# The holiday data is compiled in; its MIT notice still has to ship with it.
cp "${repo_dir}/data/holidays/LICENSE" "${resources_dir}/holiday-cn-LICENSE.txt"
swift "${script_dir}/make-icon.swift" "${resources_dir}/AppIcon.icns"

cat > "${contents_dir}/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>PeakSeekApp</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>io.github.jctosta.peakseek</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PeakSeek</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>${MIN_MACOS}</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

# Always sign the bundle. macOS only grants notification permission to an app
# whose signature identifier matches CFBundleIdentifier; the linker's own ad hoc
# signature on the binary uses the executable name instead.
if [ -n "${CODESIGN_IDENTITY:-}" ]; then
    echo "Signing with ${CODESIGN_IDENTITY}"
    sign_flags=(--force --options runtime --timestamp --sign "${CODESIGN_IDENTITY}")
else
    echo "Signing ad hoc (set CODESIGN_IDENTITY for a Developer ID signature)"
    sign_flags=(--force --sign -)
fi
codesign "${sign_flags[@]}" "${macos_dir}/peakseek"
codesign "${sign_flags[@]}" "${app_dir}"
codesign --verify --strict --verbose=2 "${app_dir}"

echo "Built ${app_dir} (version ${VERSION})"
echo "Run with: open '${app_dir}'"
