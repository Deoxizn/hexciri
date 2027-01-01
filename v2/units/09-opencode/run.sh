#!/usr/bin/env bash
# Unit 09-opencode: opencode out of the box, no account (system install counts as present; agents panel OpenCode tile). (legacy patch 09).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-09}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# --- opencode out of the box, no account (2026-11-24, Devi) ---
# v1 installed opencode with pacman and hexciri-agent just exec'd it:
# install and start using, no setup. v2 left it a lazy mise tool and
# the agents panel treated OpenCode as a subscription to sign in to,
# running `opencode auth login opencode --method device` (make an
# OpenCode Console account, enter the code). The free models need no
# account at all: opencode 1.19.6 and 2.4.1 both open straight into
# the TUI on Big Pickle with no auth.json, and v2.4.0 did a task on
# Big Pickle with no account in 12.6s (2026-11-23 test). So:
#   * default-agent counts a system /usr/bin binary as present, or
#     it would mise-install over the pacman one every time;
#   * the panel's plain OpenCode tile makes opencode the default and
#     opens it instead of the Console device login. OpenCode Go keeps
#     the device login: Go is a paid subscription, an account IS
#     required there, and its tile signs in as opencode.
DA_FILE="$FORK_OUT/bin/hexciri-default-agent"
if [ -f "$DA_FILE" ]; then
python3 "$UNIT_DIR/edits/block00.py" "$DA_FILE" >>"$_patch_log" || unit_die "$UNIT_ID" "opencode default-agent edit failed"
  bash -n "$DA_FILE" || die "bash -n failed on patched $DA_FILE"
  info "  opencode: default-agent accepts a system install (no mise re-install over pacman opencode)"
else
  warn "  opencode: hexciri-default-agent not in fork output, system-install patch skipped"
fi

PANEL_QML="$FORK_OUT/shell/plugins/agents/Panel.qml"
if [ -f "$PANEL_QML" ]; then
python3 "$UNIT_DIR/edits/block01.py" "$PANEL_QML" >>"$_patch_log" || unit_die "$UNIT_ID" "opencode agents panel edit failed"
  info "  opencode: agents panel OpenCode tile opens opencode with no account (Go keeps device login)"
else
  warn "  opencode: agents Panel.qml not in fork output, panel patch skipped"
fi

# CPU-support helper for packaged Bun agents (upstream #22795, 2026-12-11).
# The source lives at v2/hexciri-agent-cpu-supported so install.sh can make the
# same decision before pacman runs; this unit owns its delivery into the fork.
CPU_HELPER="$FORK_OUT/bin/hexciri-agent-cpu-supported"
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-agent-cpu-supported" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-agent-cpu-supported" "$CPU_HELPER"
  chmod +x "$CPU_HELPER"
  bash -n "$CPU_HELPER" || die "bash -n failed on $CPU_HELPER"
  python3 "$UNIT_DIR/edits/block02.py" "$FORK_OUT" >>"$_patch_log" || unit_die "$UNIT_ID" "Bun CPU guard edit failed"
  bash -n "$FORK_OUT/bin/hexciri-default-agent" || die "bash -n failed on patched hexciri-default-agent"
  bash -n "$FORK_OUT/bin/hexciri-agent" || die "bash -n failed on patched hexciri-agent"
  info "  agents: packaged Bun agents are CPU-guarded (SSE4.2 + POPCNT), user installs untouched"
else
  warn "  agents: v2/hexciri-agent-cpu-supported not in the installer tree, Bun CPU guard skipped"
fi
unset CPU_HELPER

# Theme hook (OpenCode 2 cli.json + generated theme): validate it and run
# the isolated unit test.
OC_HOOK="$UNIT_DIR/hooks/24-hexciri-opencode"
if [ -f "$OC_HOOK" ]; then
  bash -n "$OC_HOOK" || unit_die "$UNIT_ID" "hooks/24-hexciri-opencode fails bash -n"
  bash "$HEXCIRI_REPO_ROOT/v2/tests/theme-opencode-hook-test.sh" "$HEXCIRI_REPO_ROOT" || unit_die "$UNIT_ID" "opencode theme hook test failed"
  info "  opencode: theme hook validated (cli.json + themes/hexciri.json, legacy tui.json)"
fi
