#!/usr/bin/env bash
# Unit 00-compat-alias: Compat alias: OMARCHY_PATH is a runtime alias for HEXCIRI_PATH. (legacy patch 00).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-00}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
bootstrap_ok() {
  local _f="$1" _n
  [ -f "$_f" ] || return 1
  [ -s "$_f" ] || return 1
  _n="$(wc -c < "$_f" 2>/dev/null | tr -d ' ')"
  [ "${_n:-0}" -ge 500 ] || return 1
  grep -q 'package.path' "$_f" 2>/dev/null || return 1
  grep -q 'HEXCIRI_PATH' "$_f" 2>/dev/null || return 1
  return 0
}
hyprlua_ok() {
  local _f="$1" _n
  [ -f "$_f" ] || return 1
  [ -s "$_f" ] || return 1
  _n="$(wc -c < "$_f" 2>/dev/null | tr -d ' ')"
  [ "${_n:-0}" -ge 1000 ] || return 1
  grep -q 'require("default.hypr.helpers")' "$_f" 2>/dev/null || return 1
  return 0
}


# --- Wire the compat alias in, before placement ---
# This was the missing step in Phase 1. Wiring happens on the fork output
# (user-owned temp dir), so placement then copies wired files to their targets.

step "Wiring hexciri-compat into launch-shell, env-bootstrap, and Hyprland Lua"

LAUNCH_SHELL="$FORK_OUT/bin/hexciri-launch-shell"
ENV_BOOTSTRAP="$FORK_OUT/default/bash/env-bootstrap"
HEXCIRI_LUA="$FORK_OUT/default/hypr/hexciri.lua"

if [ -f "$LAUNCH_SHELL" ]; then
  if head -1 "$LAUNCH_SHELL" | grep -q 'bash'; then
    python3 - "$LAUNCH_SHELL" <<'PY' >>"$_patch_log"
import sys
path = sys.argv[1]
line = 'source "$(dirname "$0")/hexciri-compat.sh" 2>/dev/null || source "/usr/share/hexciri/bin/hexciri-compat.sh" 2>/dev/null || true'
with open(path) as f:
    lines = f.read().splitlines()
if any("hexciri-compat.sh" in l for l in lines):
    print("launch-shell: compat source already present, skipping")
else:
    lines.insert(1, line)
    with open(path, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("launch-shell: inserted compat source after shebang")
PY
    bash -n "$LAUNCH_SHELL" || die "bash -n failed on wired $LAUNCH_SHELL"
    info "Wired: hexciri-compat.sh sourced from hexciri-launch-shell"
  else
    warn "hexciri-launch-shell is not a bash script, skipping compat source insertion. Check its shebang manually."
  fi
else
  warn "hexciri-launch-shell not found in fork output, skipping compat wiring for it."
fi

if [ -f "$ENV_BOOTSTRAP" ]; then
  if ! grep -q 'hexciri-compat.sh' "$ENV_BOOTSTRAP"; then
    {
      echo ""
      echo "# Hexiri compat alias: OMARCHY_PATH is a runtime alias for HEXCIRI_PATH."
      echo 'source "/usr/share/hexciri/bin/hexciri-compat.sh" 2>/dev/null || true'
    } >> "$ENV_BOOTSTRAP"
    info "Wired: hexciri-compat.sh sourced from default/bash/env-bootstrap"
  else
    info "env-bootstrap: compat source already present, skipping"
  fi
elif [ -e "$ENV_BOOTSTRAP" ]; then
  warn "default/bash/env-bootstrap is not a regular file, skipping compat wiring for it."
else
  warn "default/bash/env-bootstrap not found in fork output, skipping compat wiring for it."
fi

if [ -f "$HEXCIRI_LUA" ]; then
  python3 - "$HEXCIRI_LUA" <<'PY' >>"$_patch_log"
import sys
path = sys.argv[1]
line = 'pcall(require, "default.hypr.hexciri-compat")'
with open(path) as f:
    content = f.read()
if "hexciri-compat" in content:
    print("hexciri.lua: compat require already present, skipping")
else:
    with open(path, "w") as f:
        f.write(line + "\n" + content)
    print("hexciri.lua: inserted compat require as first line")
# Hexciri custom binds (2026-11-24, Devi: Super+Ctrl+S bind never
# registered): default/hypr/bindings/hexciri.lua is placed but nothing
# in upstream's load chain requires default.hypr.bindings (the
# require_all loader), so the file never executed and none of its binds
# (Settings, web search, calculator, monocle, Brave incognito,
# Messenger, screen record) registered. Require it explicitly here,
# after the applications require. Do NOT require the whole
# bindings.lua loader: it would double-register every bindings file
# hexciri.lua already requires individually.
_anchor = 'require_optional.module("default.hypr.bindings.applications")'
_bindline = 'require("default.hypr.bindings.hexciri")  -- Hexciri custom binds: Super+Ctrl+S Settings, Super+Shift+C calculator, monocle cycle, Brave incognito, Messenger, screen record'
with open(path) as f:
    _c = f.read()
if "default.hypr.bindings.hexciri" in _c:
    print("hexciri.lua: custom binds require already present, skipping")
elif _c.count(_anchor) == 1:
    with open(path, "w") as f:
        f.write(_c.replace(_anchor, _anchor + "\n" + _bindline, 1))
    print("hexciri.lua: custom binds require inserted after applications require")
else:
    print("WARN: applications require anchor not unique in hexciri.lua (count %d), custom binds NOT wired" % _c.count(_anchor))
PY
  # Syntax-only check: parse the file, never execute it. luac -p is the
  # correct tool for that. The old check used
  #   lua5.1 -e 'assert(loadfile(arg[1]))' file
  # which is a false failure: with -e, lua sets global arg to nil, so
  # arg[1] errors with "attempt to index global 'arg' (a nil value)"
  # on every file, even a syntactically valid one. It also made the
  # luac branch unreachable, since lua5.1 is installed whenever luac is.
  if command -v luac5.1 >/dev/null 2>&1; then
    luac5.1 -p "$HEXCIRI_LUA" || die "Lua syntax check failed on wired $HEXCIRI_LUA"
    info "Wired: hexciri-compat.lua required from default/hypr/hexciri.lua (luac5.1 syntax OK)"
  elif command -v luac >/dev/null 2>&1; then
    luac -p "$HEXCIRI_LUA" || die "Lua syntax check failed on wired $HEXCIRI_LUA"
    info "Wired: hexciri-compat.lua required from default/hypr/hexciri.lua (luac syntax OK)"
  elif command -v lua5.1 >/dev/null 2>&1; then
    # No luac: loadfile() parses without executing. Pass the path via an
    # env var, not arg[1], because arg is nil under lua -e.
    HEXCIRI_LUA_CHECK="$HEXCIRI_LUA" lua5.1 -e 'assert(loadfile(os.getenv("HEXCIRI_LUA_CHECK")))' || die "Lua syntax check failed on wired $HEXCIRI_LUA"
    info "Wired: hexciri-compat.lua required from default/hypr/hexciri.lua (lua5.1 syntax OK)"
  else
    warn "No luac5.1/luac/lua5.1 binary found, skipping Lua syntax check on wired hexciri.lua."
  fi
else
  die "default/hypr/hexciri.lua not found in fork output, cannot wire compat require."
fi

# Defence in depth for the emergency-mode bug: bootstrap.lua is dofile'd by
# config/hypr/hyprland.lua BEFORE it requires default.hypr.omarchy, so a
# package.preload alias there catches any require of the old module name
# that the rewrite above missed, e.g. in a user config or a third-party
# module, and resolves it to default.hypr.hexciri. No file named omarchy
# is created. This runs from tty with no GUI, like the rest of the installer.
BOOTSTRAP_LUA="$FORK_OUT/default/hypr/bootstrap.lua"
if [ -f "$BOOTSTRAP_LUA" ]; then
  python3 - "$BOOTSTRAP_LUA" <<'PY' >>"$_patch_log"
import os, sys
path = sys.argv[1]
alias = (
    '\n-- Hexiri compat: legacy module name default.hypr.omarchy resolves to\n'
    '-- default.hypr.hexciri. This is the defence in depth for the Hyprland\n'
    '-- emergency mode on the first live boot, when hyprland.lua still\n'
    '-- required the old name after the file had been renamed.\n'
    'package.preload["default.hypr.omarchy"] = function() return require("default.hypr.hexciri") end\n'
    'package.preload["omarchy.current.theme.hyprland"] = function() return require("hexciri.current.theme.hyprland") end\n'
)
with open(path) as f:
    content = f.read()
if 'package.preload["default.hypr.omarchy"]' in content:
    print("bootstrap.lua: legacy module preload alias already present, skipping")
else:
    # Atomic write (2026-11-24, second breakage): a plain open(path, "w")
    # truncates the file first, so any failure mid-write leaves a
    # 0-byte bootstrap.lua that passes every -f check and bricks the
    # next boot. Write to a temp file and rename into place instead.
    tmp = path + ".hexciri-tmp"
    with open(tmp, "w") as f:
        f.write(content.rstrip("\n") + "\n" + alias)
    os.replace(tmp, path)
    print("bootstrap.lua: added legacy module preload alias for default.hypr.omarchy")
PY
  # Verify the wired file, don't trust the write: a corrupt bootstrap.lua
  # here ships straight into the installed tree and bricks the next boot.
  if ! bootstrap_ok "$BOOTSTRAP_LUA" || ! grep -q 'package.preload\["default.hypr.omarchy"\]' "$BOOTSTRAP_LUA"; then
    die "wired bootstrap.lua is missing, empty or truncated after the preload alias patch, refusing to continue with a broken fork."
  fi
  if command -v luac5.1 >/dev/null 2>&1; then
    luac5.1 -p "$BOOTSTRAP_LUA" && info "bootstrap.lua preload alias added (luac5.1 syntax OK)" || die "luac5.1 syntax check failed on wired bootstrap.lua, refusing to ship a broken Hyprland config."
  elif command -v luac >/dev/null 2>&1; then
    luac -p "$BOOTSTRAP_LUA" && info "bootstrap.lua preload alias added (luac syntax OK)" || die "luac syntax check failed on wired bootstrap.lua, refusing to ship a broken Hyprland config."
  else
    info "bootstrap.lua preload alias added, no luac binary to syntax-check it with."
  fi
else
  die "default/hypr/bootstrap.lua not found in fork output, cannot wire the legacy module preload alias. Refusing to continue with a broken fork."
fi

# mise is gone from Hexciri (2026-12-21): its command wrappers and shims must
# not stay on PATH, where they would shadow pacman's node/gh.
python3 - "$FORK_OUT/default/bash/env-bootstrap" <<'PYEOF'
import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
start = s.find("# mise's command wrappers must precede")
end_marker = "unset omarchy_wrapper_dir omarchy_wrapper_path omarchy_remaining_path omarchy_path_entry\n"
if start != -1:
    end = s.find(end_marker, start)
    if end == -1:
        sys.exit("env-bootstrap: mise wrapper block has no end")
    s = s[:start] + s[end + len(end_marker):]
    with open(path, "w") as f:
        f.write(s)
shim = ('case ":$PATH:" in\n'
        '  *":$HOME/.local/share/mise/shims:"*) ;;\n'
        '  *) PATH="${PATH:+$PATH:}$HOME/.local/share/mise/shims" ;;\n'
        'esac\n')
if shim in s:
    s = s.replace(shim, "", 1)
    s = s.replace("# what lets login shells (ssh, bash -lc) and the uwsm session find mise-managed\n"
                  "# tools without an interactive rc. Keep these directories in sync with the PAM\n",
                  "# what lets login shells (ssh, bash -lc) and the uwsm session find user tools\n"
                  "# without an interactive rc. Keep these directories in sync with the PAM\n", 1)
    with open(path, "w") as f:
        f.write(s)
print("env-bootstrap: mise wrappers and shims removed")
PYEOF
