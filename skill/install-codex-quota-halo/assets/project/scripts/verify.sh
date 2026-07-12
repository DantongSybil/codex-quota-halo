#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="${1:-$ROOT/build/Quota Halo for Codex.app}"
EXECUTABLE="$APP_DIR/Contents/MacOS/QuotaHalo"

[[ -x "$EXECUTABLE" ]] || { echo "缺少可执行文件：$EXECUTABLE" >&2; exit 1; }
[[ "$(plutil -extract CFBundleIdentifier raw "$APP_DIR/Contents/Info.plist")" == "local.codex.quota-halo" ]] || {
    echo "Bundle ID 不正确。" >&2
    exit 1
}

if grep -R -n -E 'NSStatusItem|NSStatusBar\.systemStatusBar|statusItemWithLength' "$ROOT/Sources"; then
    echo "检测到菜单栏代码，验证失败。" >&2
    exit 1
fi

codesign --verify --deep --strict "$APP_DIR"
"$EXECUTABLE" --print
echo "验证通过：悬浮版中没有菜单栏实现。"
