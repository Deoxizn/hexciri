#!/usr/bin/env bash
# Validation for the workspace-layout-default hardening (block37, #25472).
# Usage: workspace-layout-default-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: workspace-layout-default-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
TARGET="$FORK_OUT/bin/hexciri-hyprland-workspace-layout-default"
[ -f "$TARGET" ] || { echo "FAIL: missing $TARGET" >&2; exit 1; }
[ -x "$TARGET" ] || { echo "FAIL: $TARGET not executable" >&2; exit 1; }
bash -n "$TARGET" || { echo "FAIL: $TARGET fails bash -n" >&2; exit 1; }

# Required hardening lines and default-before-prune order.
grep -Fq 'mkdir -p "$MODES_DIR" || exit 1' "$TARGET" || { echo "FAIL: mkdir guard missing" >&2; exit 1; }
grep -Fq 'current=$(hexciri-hyprland-workspace-layout-current "$workspace") || exit 1' "$TARGET" || { echo "FAIL: current guard missing" >&2; exit 1; }
grep -Fq '>"$MODES_DIR/$workspace.lua" || exit 1' "$TARGET" || { echo "FAIL: workspace mode write guard missing" >&2; exit 1; }
grep -Fq 'grep -qx -- "$workspace" <<<"$busy" || rm -f "$mode_file" || exit 1' "$TARGET" || { echo "FAIL: prune guard missing" >&2; exit 1; }
grep -Fq 'printf '\''o.workspace_mode({ default = "%s" })\n'\'' "$1" >"$DEFAULT_FILE" || exit 1' "$TARGET" || { echo "FAIL: default write guard missing" >&2; exit 1; }
default_line=$(grep -nF 'o.workspace_mode({ default = "%s" })' "$TARGET" | head -n1 | cut -d: -f1)
trim_line=$(grep -nF 'for mode_file in "$MODES_DIR"' "$TARGET" | head -n1 | cut -d: -f1)
[ -n "$default_line" ] && [ -n "$trim_line" ] && [ "$default_line" -lt "$trim_line" ] || {
  echo "FAIL: default.lua must be written before empty workspace overrides are pruned" >&2
  exit 1
}

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/stub"
cat > "$tmp/stub/hyprctl" <<'SH'
#!/bin/bash
case "$1 $2" in
  "workspaces -j") echo '[{"id":1,"windows":1}]' ;;
  "clients -j") echo '[{"workspace":{"name":"special:minimized"},"tags":["hexciri-minimized-from-2"]}]' ;;
  *) exit 1 ;;
esac
SH
cat > "$tmp/stub/hexciri-hyprland-workspace-layout-current" <<'SH'
#!/bin/bash
if [[ ${FAKE_CURRENT_FAIL:-0} == "1" ]]; then exit 7; fi
echo dwindle
SH
cat > "$tmp/stub/hexciri-i18n" <<'SH'
#!/bin/bash
echo layout
SH
cat > "$tmp/stub/hexciri-notification-send" <<'SH'
#!/bin/bash
echo 42
SH
cat > "$tmp/stub/hexciri-restart-hyprctl" <<'SH'
#!/bin/bash
exit 0
SH
cat > "$tmp/stub/hexciri-shell" <<'SH'
#!/bin/bash
exit 0
SH
chmod +x "$tmp/stub/"*

run_target() {
  local home="$1" state="$2"
  shift 2
  HOME="$home" XDG_STATE_HOME="$state" PATH="$tmp/stub:$FORK_OUT/bin:$PATH" FAKE_CURRENT_FAIL="${FAKE_CURRENT_FAIL:-0}" "$TARGET" "$@"
}

# Success path: busy workspace 1 gets its layout saved, busy workspace 2 keeps
# its existing override, empty workspace 3's override is pruned, default saved.
home="$tmp/home"; state="$tmp/state"
modes="$state/hexciri/workspace-layouts"
mkdir -p "$home" "$modes"
printf 'o.workspace_mode({ workspace = "2", mode = "floating" })\n' > "$modes/2.lua"
printf 'o.workspace_mode({ workspace = "3", mode = "floating" })\n' > "$modes/3.lua"
run_target "$home" "$state" scrolling >/dev/null
grep -Fq 'o.workspace_mode({ default = "scrolling" })' "$modes/default.lua" || { echo "FAIL: default.lua not written" >&2; exit 1; }
[ -f "$modes/1.lua" ] && grep -Fq 'workspace = "1", mode = "dwindle"' "$modes/1.lua" || { echo "FAIL: busy workspace override not saved" >&2; exit 1; }
grep -Fq 'workspace = "2", mode = "floating"' "$modes/2.lua" || { echo "FAIL: busy workspace override changed" >&2; exit 1; }
[ ! -e "$modes/3.lua" ] || { echo "FAIL: empty workspace override not pruned" >&2; exit 1; }

# mkdir failure must stop the script.
state2="$tmp/state2"
mkdir -p "$state2/hexciri"
touch "$state2/hexciri/workspace-layouts"
if run_target "$home" "$state2" scrolling >/dev/null 2>&1; then
  echo "FAIL: mkdir failure was ignored" >&2
  exit 1
fi

# A failing current-layout lookup must stop before writing that workspace or
# the default.
state3="$tmp/state3"
mkdir -p "$home" "$state3/hexciri/workspace-layouts"
if FAKE_CURRENT_FAIL=1 run_target "$home" "$state3" scrolling >/dev/null 2>&1; then
  echo "FAIL: current-layout failure was ignored" >&2
  exit 1
fi
[ ! -e "$state3/hexciri/workspace-layouts/1.lua" ] || { echo "FAIL: workspace override written after current failure" >&2; exit 1; }
[ ! -e "$state3/hexciri/workspace-layouts/default.lua" ] || { echo "FAIL: default written after current failure" >&2; exit 1; }

# Losing the default write must not prune empty workspace overrides first.
state4="$tmp/state4"
modes4="$state4/hexciri/workspace-layouts"
mkdir -p "$home" "$modes4"
printf 'o.workspace_mode({ workspace = "1", mode = "dwindle" })\n' > "$modes4/1.lua"
printf 'o.workspace_mode({ workspace = "3", mode = "floating" })\n' > "$modes4/3.lua"
mkdir "$modes4/default.lua"
if run_target "$home" "$state4" scrolling >/dev/null 2>&1; then
  echo "FAIL: default write failure was ignored" >&2
  exit 1
fi
[ -f "$modes4/3.lua" ] || { echo "FAIL: empty override pruned even though default write failed" >&2; exit 1; }

echo "workspace-layout-default hardening checks passed"
