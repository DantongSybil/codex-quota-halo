#!/bin/bash
set -euo pipefail

APP_NAME="Quota Halo for Codex.app"
EXECUTABLE_NAME="QuotaHalo"
LABEL="local.codex.quota-halo"
INSTALL_DIR="${QUOTA_HALO_INSTALL_DIR:-$HOME/Applications}"
LAUNCH_AGENT_DIR="${QUOTA_HALO_LAUNCH_AGENT_DIR:-$HOME/Library/LaunchAgents}"
TARGET_APP="$INSTALL_DIR/$APP_NAME"
PLIST="$LAUNCH_AGENT_DIR/$LABEL.plist"
DOMAIN="gui/$(id -u)"

launchctl bootout "$DOMAIN/$LABEL" 2>/dev/null || true
pkill -x "$EXECUTABLE_NAME" 2>/dev/null || true
rm -rf "$TARGET_APP"
rm -f "$PLIST"

if [[ "${1:-}" == "--purge-preferences" ]]; then
    defaults delete "$LABEL" 2>/dev/null || true
fi

echo "Quota Halo 已卸载。"
