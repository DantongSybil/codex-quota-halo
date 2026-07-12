#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="${QUOTA_HALO_BUILD_DIR:-$ROOT/build}"
APP_DIR="$BUILD_DIR/Quota Halo for Codex.app"
CACHE_DIR="$BUILD_DIR/cache"

if [[ -n "${CC:-}" ]]; then
    CLANG="$CC"
elif [[ -x "/Library/Developer/CommandLineTools/usr/bin/clang" ]]; then
    CLANG="/Library/Developer/CommandLineTools/usr/bin/clang"
elif [[ -x "/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang" ]]; then
    CLANG="/Applications/Xcode.app/Contents/Developer/Toolchains/XcodeDefault.xctoolchain/usr/bin/clang"
else
    CLANG="/usr/bin/clang"
fi

if [[ -d "/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk" ]]; then
    SDKROOT="/Library/Developer/CommandLineTools/SDKs/MacOSX.sdk"
elif [[ -d "/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk" ]]; then
    SDKROOT="/Applications/Xcode.app/Contents/Developer/Platforms/MacOSX.platform/Developer/SDKs/MacOSX.sdk"
else
    SDKROOT="$(xcrun --sdk macosx --show-sdk-path)"
fi

rm -rf "$APP_DIR"
mkdir -p "$APP_DIR/Contents/MacOS" "$CACHE_DIR/clang"

TMPDIR="${QUOTA_HALO_TMPDIR:-/private/tmp}" \
CLANG_MODULE_CACHE_PATH="$CACHE_DIR/clang" \
"$CLANG" \
    -isysroot "$SDKROOT" \
    -fobjc-arc \
    -O2 \
    -Wall \
    -Wextra \
    -framework Cocoa \
    "$ROOT/Sources/QuotaHalo/main.m" \
    "$ROOT/Sources/QuotaHalo/HaloCard.m" \
    -o "$APP_DIR/Contents/MacOS/QuotaHalo"

cp "$ROOT/Resources/Info.plist" "$APP_DIR/Contents/Info.plist"
codesign --force --sign - "$APP_DIR"

echo "$APP_DIR"
