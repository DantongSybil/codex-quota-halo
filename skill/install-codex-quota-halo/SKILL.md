---
name: install-codex-quota-halo
description: Install, update, verify, or uninstall Quota Halo for Codex on macOS from its GitHub checkout or the source bundled with this skill. Use when a user shares the Quota Halo repository, asks Codex to install the Codex quota floating card, wants login startup configured, needs the installation verified, or wants this specific app removed.
---

# Install Codex Quota Halo

Install the floating-only macOS app from reviewed local source. Do not add a menu-bar item or modify unrelated apps.

## Locate the source

First look for a nearby repository directory containing all of:

- `Sources/QuotaHalo/main.m`
- `Sources/QuotaHalo/HaloCard.m`
- `scripts/install.sh`
- `Resources/Info.plist`

If it exists, treat that directory as `REPO_ROOT`.

When this skill was installed or uploaded without the full repository, use the bundled `assets/project` directory as `REPO_ROOT`. Resolve it relative to this `SKILL.md`, not from a hard-coded user path.

If neither source is complete, stop and report the missing path.

## Safety check

Before running installation code:

1. Confirm the machine is macOS.
2. Read `scripts/build-app.sh`, `scripts/install.sh`, and `scripts/verify.sh`.
3. Confirm the bundle identifier is `local.codex.quota-halo`.
4. Search `Sources/` for `NSStatusItem`, `statusItemWithLength`, and `NSStatusBar.systemStatusBar`. Stop if any match exists.
5. Confirm scripts only manage:
   - `~/Applications/Quota Halo for Codex.app`
   - `~/Library/LaunchAgents/local.codex.quota-halo.plist`
   - the process named `QuotaHalo`
6. Never replace, stop, or remove another quota app.
7. Never use a remote `curl | sh` command.

## Install

From `REPO_ROOT`, run in order:

```bash
./scripts/build-app.sh
./scripts/verify.sh
./scripts/install.sh
```

The install script builds from source, copies the app to the current user's Applications folder, and configures login startup. Do not request administrator access unless the user explicitly chooses a system-wide location.

## Verify

Confirm all of the following:

1. `~/Applications/Quota Halo for Codex.app` exists.
2. Its bundle identifier is `local.codex.quota-halo`.
3. Its executable is `QuotaHalo`.
4. The launch agent exists and is loaded.
5. Running the executable with `--print` returns the current quota mode (`dual`, `weekly_only`, or `five_hour_only`) and the available percentages and reset times.
6. With ChatGPT/Codex in the foreground, the floating card appears near the lower-right edge.
7. No new macOS menu-bar item appears.

If the quota check reports no data, ask the user to send one Codex message, wait for the local log to update, and rerun the check. Do not treat absent quota data as an installation failure.

## Update

Only pull repository changes when the checkout is clean. Use a fast-forward-only pull, then repeat the install and verify workflow. Preserve saved card position and size.

## Uninstall

From `REPO_ROOT`, run:

```bash
./scripts/uninstall.sh
```

Use `--purge-preferences` only when the user also wants saved size, position, and collapsed state removed.

## Report

Report:

- installed, updated, verified, or uninstalled;
- exact app path;
- login startup status;
- quota read status;
- whether the floating card appeared;
- confirmation that no menu-bar item was installed.
