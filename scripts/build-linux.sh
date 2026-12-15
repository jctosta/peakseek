#!/usr/bin/env bash
# Build fully static peakseek CLI tarballs for Linux (x86_64 and aarch64) with the
# Swift Static Linux SDK (musl), inside a Swift container, so they run on any distro.
# Output: build/peakseek-<version>-linux-<arch>.tar.gz, version from Version.swift.
#
# Needs Apple's `container` CLI or Docker. The SDK download is cached in
# ~/Library/Caches/peakseek/swiftpm, so only the first run fetches it.
# Environment:
#   CONTAINER_RUNTIME   container or docker (default: whichever is installed, container first)
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd "${script_dir}/.." && pwd)"

# The toolchain image and the SDK must be the same Swift release.
swift_version="6.4.3"
sdk_url="https://download.swift.org/swift-${swift_version}-release/static-sdk/swift-${swift_version}-RELEASE/swift-${swift_version}-RELEASE_static-linux-0.1.0.artifactbundle.tar.gz"
sdk_checksum="529e6982974de78793c8348c1459105a772f54b464a51edf074e5b9c4bfe7c73"
sdk_name="swift-${swift_version}-RELEASE_static-linux-0.1.0"

version="$(sed -n -E 's/^public let peakSeekVersion = "(.+)"$/\1/p' "${repo_dir}/Sources/PeakSeekCore/Version.swift")"
if [ -z "${version}" ]; then
    echo "could not read peakSeekVersion from Sources/PeakSeekCore/Version.swift" >&2
    exit 1
fi

runtime="${CONTAINER_RUNTIME:-}"
if [ -z "${runtime}" ]; then
    if command -v container >/dev/null; then runtime=container
    elif command -v docker >/dev/null; then runtime=docker
    else
        echo "needs Apple's container CLI or Docker to build the Linux binaries" >&2
        exit 1
    fi
fi
run_flags=(--rm --cpus 6 --memory 6G)
if [ "${runtime}" = "container" ]; then
    container system start >/dev/null
    # The container gateway's DNS does not always resolve (it fails behind Tailscale),
    # so hand the container the host's own resolver to fetch the SDK.
    host_dns="$(scutil --dns | awk '/nameserver\[0\]/ {print $3; exit}')"
    if [ -n "${host_dns}" ]; then
        run_flags+=(--dns "${host_dns}")
    fi
fi

cache_dir="${HOME}/Library/Caches/peakseek/swiftpm"
mkdir -p "${cache_dir}" "${repo_dir}/build"

echo "Building peakseek ${version} for Linux with Swift ${swift_version} (${runtime})"
"${runtime}" run "${run_flags[@]}" \
    --volume "${repo_dir}:/src" \
    --volume "${cache_dir}:/root/.swiftpm" \
    --env VERSION="${version}" --env SDK_URL="${sdk_url}" --env SDK_CHECKSUM="${sdk_checksum}" --env SDK_NAME="${sdk_name}" \
    "swift:${swift_version}" bash -euo pipefail -c '
        if ! swift sdk list | grep -qx "${SDK_NAME}"; then
            swift sdk install "${SDK_URL}" --checksum "${SDK_CHECKSUM}"
        fi
        for arch in x86_64 aarch64; do
            sdk="${arch}-swift-linux-musl"
            scratch="/tmp/build-${arch}"
            # -s strips symbols and debug info: 138 MB down to the Foundation + ICU payload.
            swift build -c release --product peakseek --package-path /src --scratch-path "${scratch}" \
                --swift-sdk "${sdk}" -Xlinker -s
            bin="$(swift build -c release --package-path /src --scratch-path "${scratch}" --swift-sdk "${sdk}" --show-bin-path)"
            name="peakseek-${VERSION}-linux-${arch}"
            mkdir -p "/tmp/stage/${name}"
            cp "${bin}/peakseek" "/tmp/stage/${name}/peakseek"
            cp /src/LICENSE "/tmp/stage/${name}/LICENSE"
            cp /src/data/holidays/LICENSE "/tmp/stage/${name}/holiday-cn-LICENSE.txt"
            tar -C /tmp/stage -czf "/src/build/${name}.tar.gz" "${name}"
            echo "Wrote build/${name}.tar.gz"
        done
    '
