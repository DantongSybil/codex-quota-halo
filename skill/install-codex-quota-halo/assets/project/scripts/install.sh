#!/bin/bash
set -euo pipefail

if [[ "$(uname -s)" != "Darwin" ]]; then
    echo "Quota Halo 仅支持 macOS。" >&2
    exit 1
fi

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="Quota Halo for Codex.app"
EXECUTABLE_NAME="QuotaHalo"
LABEL="local.codex.quota-halo"
INSTALL_DIR="${QUOTA_HALO_INSTALL_DIR:-$HOME/Applications}"
LAUNCH_AGENT_DIR="${QUOTA_HALO_LAUNCH_AGENT_DIR:-$HOME/Library/LaunchAgents}"
TARGET_APP="$INSTALL_DIR/$APP_NAME"
PLIST="$LAUNCH_AGENT_DIR/$LABEL.plist"
DOMAIN="gui/$(id -u)"

"$ROOT/scripts/build-app.sh" >/dev/null

pkill -x "$EXECUTABLE_NAME" 2>/dev/null || true
mkdir -p "$INSTALL_DIR" "$LAUNCH_AGENT_DIR"
rm -rf "$TARGET_APP"
ditto "$ROOT/build/$APP_NAME" "$TARGET_APP"

plutil -create xml1 "$PLIST"
plutil -insert Label -string "$LABEL" "$PLIST"
plutil -insert ProgramArguments -array "$PLIST"
plutil -insert ProgramArguments.0 -string "$TARGET_APP/Contents/MacOS/$EXECUTABLE_NAME" "$PLIST"
plutil -insert RunAtLoad -bool true "$PLIST"
plutil -insert KeepAlive -dictionary "$PLIST"
plutil -insert KeepAlive.SuccessfulExit -bool false "$PLIST"
plutil -insert ProcessType -string Interactive "$PLIST"
chmod 644 "$PLIST"

if [[ "${QUOTA_HALO_SKIP_LAUNCH:-0}" != "1" ]]; then
    launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
    launchctl bootstrap "$DOMAIN" "$PLIST"
    launchctl kickstart -k "$DOMAIN/$LABEL"
fi

echo "已安装：$TARGET_APP"
echo "卡片会在 ChatGPT/Codex 位于前台时显示。"
