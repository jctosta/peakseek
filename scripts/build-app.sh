#!/usr/bin/env bash
# Build PeakSeek.app (menu bar app, no Dock icon) into build/PeakSeek.app.
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "${script_dir}/.." && pwd)"
cd "${repo_dir}"

swift build -c release --product PeakSeekApp
swift build -c release --product peakseek

bin_dir="$(swift build -c release --show-bin-path)"
app_dir="${repo_dir}/build/PeakSeek.app"
contents_dir="${app_dir}/Contents"
macos_dir="${contents_dir}/MacOS"
resources_dir="${contents_dir}/Resources"

mkdir -p "${macos_dir}" "${resources_dir}"
cp "${bin_dir}/PeakSeekApp" "${macos_dir}/PeakSeekApp"

resource_bundle="${bin_dir}/PeakSeek_PeakSeekCore.bundle"
if [ -d "${resource_bundle}" ]; then
    cp -R "${resource_bundle}" "${resources_dir}/"
fi

cat > "${contents_dir}/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>PeakSeekApp</string>
    <key>CFBundleIdentifier</key>
    <string>com.carlos.peakseek</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>PeakSeek</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>0.1.0</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
</dict>
</plist>
PLIST

echo "Built ${app_dir}"
echo "Run with: open '${app_dir}'"
