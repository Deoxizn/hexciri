#!/usr/bin/env bash
# Hexciri fork patch 124: 4.6 dock rework, titlebars half (upstream #20529,
# #20646, #20726, 2026-11-28). The dock half of the same cluster is patch
# 123; 124 has no hard dependency on 123 (123 alone degrades gracefully:
# iconCandidates falls back to application-x-executable, which is in 123,
# if the hexciri icon template here is not yet installed).
# Upstream (basecamp/omarchy, quattro branch, range 1da3ffd..8b52200e):
#   eb3bc1d86 #20529 Floating titlebars everywhere, and a dock on every workspace
#   355d11a8b #20646 Skip the hyprbars app icon option when the loaded plugin predates it
#   fe3d72194 #20726 Show only app icons in floating titlebars and theme the Omarchy icon
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries.
#
# What the three commits do, net effect:
#   #20529: titlebars on every window, not just floating workspaces.
#     workspace-modes.lua gains TITLEBAR_TAG = "hexciri-titlebar", the
#     hyprbars workspace_tag becomes that tag, every window is tagged
#     with it, and titlebars() runs on every config load (M.apply) so
#     titlebars appear on already-open windows after an update.
#     Exclusions: self-framed apps, pip tag, WebcamOverlay, Hermes HUD.
#     helpers.lua gains brave-origin in chromium_browsers (Brave Origin
#     is the fork's browser) and the system-title-bar comment change.
#   #20646: hyprbars guard. No-op in the fork on its own: the pin has
#     no `bar_app_icon = true,` line for it to guard (that line arrived
#     between pin and #20646 via #20557, which is not ported).
#   #20726: titlebars show only app icons (has_app_icon guard: a
#     titlebar over an app's own frame would be a second header, so
#     bar_title_enabled = not has_app_icon, bar_app_icon =
#     has_app_icon or nil), and the Omarchy icon is themed (new
#     hexciri.svg.tpl in arcade + papercraft, the Omarchy maze mark
#     renamed).
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * #20557 Chromium titlebar is NOT ported (non-cluster): no csd
#     rule for chromium_browsers, and the titlebars() comment keeps
#     eb3bc1d86's 2-line form, not #20557's 5-line form. The fork has
#     no `bar_app_icon = true,` line at all, so #20726's guarded form
#     is added fresh after the guard comment (which #20646 added).
#   * #20770 follow-mouse removal is NOT ported (non-cluster):
#     workspace-modes.lua keeps the follow-mouse input block
#     (local input, update_input, workspace.active / monitor.focused
#     hooks, update_input() calls in o.workspace_mode and M.apply).
#   * Reworked against the 117/118-patched base: 118 changed the
#     button shapes and the tile icon inside titlebars() (button
#     shapes, hexciri-hyprland-window-tile); base and post agree
#     there, so the hunks land cleanly. 117's claim_opened tag check
#     (o.has_tag) is untouched.
#   * helpers.lua: only the chromium_browsers hunk is ported. The
#     second hunk in the same base->post diff (o.shell_shortcuts =
#     true + the shell_shortcuts guard in shell_dispatcher) is a
#     non-cluster commit and is NOT ported.
#
# REWORK vs earlier fork patches (checked 2026-12-04 across all live
# patch files):
#   * Patch 117 (workspace modes) and patch 118 (titlebars/buttons)
#     both touch workspace-modes.lua; this patch's hunks are the
#     TITLEBAR_TAG block, the titlebars() rework, and the M.apply /
#     set_up_floating call changes, all disjoint from 117/118's button
#     and mode regions. The sim applies 117/118 first.
#   * No other live patch touches helpers.lua or the icon templates.
#
# This patch edits FORK_OUT/default/hypr/helpers.lua (brave-origin in
# chromium_browsers) and FORK_OUT/default/hypr/workspace-modes.lua
# (titlebars everywhere) and creates
# FORK_OUT/icons/arcade/hexciri.svg.tpl and
# FORK_OUT/icons/papercraft/hexciri.svg.tpl. Hunks are applied
# bottom-to-top per file, so no replacement disturbs a later anchor.
# Edits are written atomically (temp file in the same directory +
# rename, mode preserved; new files created with their final mode),
# like patch 112 does for install.sh and patch 118 does for its files.
# On a tree that already matches the upstream post-commit lines it is
# a no-op. A present file whose anchors drifted dies loud, so a real
# upstream drift fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/124-titlebars.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-121/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream files (with the fork rename
# map applied, then patches 117 and 118 applied first, as MANIFEST
# order requires; patch 123 is applied before 124 in the sim too),
# and checks the changed lines match the upstream post-commit
# (8b52200e) content for this cluster's hunks, a second run is a
# no-op, and a drifted tree dies nonzero. No QML toolchain on the VM,
# so byte-identity with the upstream post-commit lines is the check
# (same as patches 115/116/117/118/120).


set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "124-titlebars.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "124-titlebars.sh: $1" >&2; exit 1; }
CHANGED=0


# --- default/hypr/helpers.lua ---
step "Brave Origin in the Chromium browser list (upstream #20529)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 124 default/hypr/helpers.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# hunk 1 (eb3bc1d86): o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivald
OLD_0 = r"""
-- Chromium-based browsers. Rule classes match the whole name, so their web apps
-- (chrome-<host>_<path>-<profile>) aren't included.
o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-browser|[mM]icrosoft-edge|Vivaldi-stable|helium)"

-- Apps that draw their own header with a close button: those browsers.
-- Floating workspaces give them no titlebar. Web apps keep theirs, having no
-- tab strip to drag the window by. GTK apps with a header bar are not here:
-- Hexciri's empty GTK button layout leaves them no close button, so they take
-- the titlebar like any other window.
--
-- Their maximize requests stay suppressed: Hyprland reports every app as
-- maximized and takes any maximize request as a toggle, so Chrome's request to
"""

NEW_0 = r"""
-- Chromium-based browsers. Rule classes match the whole name, so their web apps
-- (chrome-<host>_<path>-<profile>) aren't included.
o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)"

-- Apps that draw their own header with a close button: those browsers.
-- Floating workspaces give them no titlebar, except a browser set to use the
-- system title bar, which then has no frame of its own. Web apps keep theirs,
-- having no tab strip to drag the window by. GTK apps with a header bar are not
-- here: Hexciri's empty GTK button layout leaves them no close button, so they
-- take the titlebar like any other window.
--
-- Their maximize requests stay suppressed: Hyprland reports every app as
-- maximized and takes any maximize request as a toggle, so Chrome's request to
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: helpers.lua brave-origin")
else:
    print("default/hypr/helpers.lua already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/hypr/workspace-modes.lua ---
step "Titlebars on every window (upstream #20529, #20726)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 124 default/hypr/workspace-modes.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

# hunk 1 (eb3bc1d86, fe3d72194): -- mode floated it or it was floating already. Shadows and full opacity follow
OLD_0 = r"""-- plugged in performs, none of which a table on this side would do.
--
-- Every window on a floating workspace also carries a second tag, whether the
-- mode floated it or it was floating already. Titlebars, shadows, and full
-- opacity follow that tag, so a dialog on a floating workspace can be dragged by
-- its titlebar too, and a window carried out to a tiled one loses it.

require("default.hypr.helpers")
local paths = require("default.hypr.paths")
"""

NEW_0 = r"""-- plugged in performs, none of which a table on this side would do.
--
-- Every window on a floating workspace also carries a second tag, whether the
-- mode floated it or it was floating already. Shadows and full opacity follow
-- that tag, so a window carried out to a tiled workspace loses them.
--
-- Titlebars are not tied to the mode: every floating window gets one, on any
-- workspace, so a dialog or a window floated with Super + T can be dragged by
-- it too.

require("default.hypr.helpers")
local paths = require("default.hypr.paths")
"""

# hunk 2 (eb3bc1d86, fe3d72194): local TITLEBAR_TAG = "hexciri-titlebar"
OLD_1 = r"""local OPEN_RULE = "hexciri-floating-open-"
local LAST_WORKSPACE = 2147483647
local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
"""

NEW_1 = r"""local OPEN_RULE = "hexciri-floating-open-"
local LAST_WORKSPACE = 2147483647
local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_TAG = "hexciri-titlebar"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
"""

# hunk 3 (eb3bc1d86, fe3d72194): }
OLD_2 = r"""  }
end

-- Titlebars come from hexciri-hyprland-titlebars, loaded once something floats.
-- The plugin reloads the config once it is in, which is the pass that finds its
-- options here. Its options reset on every load, so it draws nothing until enabled.
local function titlebars_installed()
  local file = io.open(TITLEBARS, "r")
  if not file then
"""

NEW_2 = r"""  }
end

-- Titlebars come from hexciri-hyprland-titlebars, loaded on every config load.
-- The plugin reloads the config once it is in, which is the pass that finds its
-- options here. Its options reset on every load, so it draws nothing until enabled.
--
-- The plugin draws a bar only on a floating window with its tag, and every
-- window carries the tag, so tiling a window takes its titlebar away and
-- floating it brings it back.
local function titlebars_installed()
  local file = io.open(TITLEBARS, "r")
  if not file then
"""

# hunk 4 (eb3bc1d86, fe3d72194): local colors = theme_colors()
OLD_3 = r"""
  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]

  hl.config({
    plugin = {
"""

NEW_3 = r"""
  local colors = theme_colors()
  local window = [[window = "address:%WINDOW%"]]
  local has_app_icon = hl.get_config("plugin.hyprbars.bar_app_icon") ~= nil

  hl.config({
    plugin = {
"""

# hunk 5 (eb3bc1d86, fe3d72194): plugin = {
OLD_4 = r"""    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = WORKSPACE_TAG,
        bar_height = TITLEBAR_HEIGHT,
        bar_color = colors.titlebar,
        col = { text = colors.foreground },
"""

NEW_4 = r"""    plugin = {
      hyprbars = {
        enabled = true,
        workspace_tag = TITLEBAR_TAG,
        bar_height = TITLEBAR_HEIGHT,
        bar_color = colors.titlebar,
        col = { text = colors.foreground },
"""

# hunk 6 (eb3bc1d86, fe3d72194): bar_text_size = 12,
OLD_5 = r"""        bar_text_size = 12,
        bar_text_weight = "normal",
        bar_text_align = "left",
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
"""

NEW_5 = r"""        bar_text_size = 12,
        bar_text_weight = "normal",
        bar_text_align = "left",
        bar_title_enabled = not has_app_icon,
        -- During an upgrade the loaded plugin can predate this option.
        bar_app_icon = has_app_icon or nil,
        bar_buttons_alignment = "right",
        bar_part_of_window = true,
        bar_precedence_over_border = true,
"""

# hunk 7 (eb3bc1d86, fe3d72194): },
OLD_6 = r"""    },
  })

  -- A titlebar over an app's own frame would be a second header.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
"""

NEW_6 = r"""    },
  })

  hl.window_rule({ match = { class = ".*" }, tag = "+" .. TITLEBAR_TAG })

  -- A titlebar over an app's own frame would be a second header, and overlays
  -- meant to sit on top of everything else stay bare.
  hl.window_rule({ match = { class = o.self_framed_apps }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { tag = "pip" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^WebcamOverlay-(small|medium|large)$" }, ["hyprbars:no_bar"] = true })
  hl.window_rule({ match = { class = "^Hermes$", title = "^Hermes HUD$" }, ["hyprbars:no_bar"] = true })

  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
"""

# hunk 8 (eb3bc1d86, fe3d72194): (deletion)
OLD_7 = r"""  end
end

-- Hyprland unloads a plugin the config stops asking for, and bringing this one
-- back costs a cascade of reloads, so once in it stays asked for all session.
local function titlebars_loaded()
  for _, plugin in ipairs(hl.get_loaded_plugins and hl.get_loaded_plugins() or {}) do
    if plugin.name == "hyprbars" then
      return true
    end
  end

  return false
end

-- Runs once every saved mode has loaded. A reload is a fresh start on this side
-- but not for the windows, so each one is brought in line with the modes as they
-- now stand: moving the default away from floating has to give back what it
"""

NEW_7 = r"""  end
end

-- Runs once every saved mode has loaded. A reload is a fresh start on this side
-- but not for the windows, so each one is brought in line with the modes as they
-- now stand: moving the default away from floating has to give back what it
"""

# hunk 9 (eb3bc1d86, fe3d72194): if anything_floats() then
OLD_8 = r"""
  if anything_floats() then
    set_up_floating()
  elseif titlebars_loaded() and titlebars_installed() then
    hl.plugin.load(TITLEBARS)
  end
end

-- What floating workspaces need on top of the rest of the config: shadows,
-- opaque windows, and titlebars. Run while the config loads when something
-- floats already, and otherwise the moment a workspace starts floating, so
-- Super + L brings titlebars without reloading Hyprland.
set_up_floating = function()
  if floating_ready then
    return
"""

NEW_8 = r"""
  if anything_floats() then
    set_up_floating()
  end

  titlebars()
end

-- What floating workspaces need on top of the rest of the config: shadows and
-- opaque windows. Run while the config loads when something floats already,
-- and otherwise the moment a workspace starts floating, so Super + L brings
-- them without reloading Hyprland.
set_up_floating = function()
  if floating_ready then
    return
"""

# hunk 10 (eb3bc1d86, fe3d72194): else
OLD_9 = r"""  else
    o.window({ tag = WORKSPACE_TAG }, { opacity = "1.0 override 1.0 override" })
  end

  titlebars()
end

return M
"""

NEW_9 = r"""  else
    o.window({ tag = WORKSPACE_TAG }, { opacity = "1.0 override 1.0 override" })
  end
end

return M
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'local TITLEBAR_TAG = "hexciri-titlebar"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '        bar_title_enabled = not has_app_icon,'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: workspace-modes.lua titlebars everywhere")
else:
    print("default/hypr/workspace-modes.lua already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- icons/arcade/hexciri.svg.tpl: new file (upstream #20726) ---
step "Adding icons/arcade/hexciri.svg.tpl (upstream #20726)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 124 icons/arcade/hexciri.svg.tpl edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/arcade/hexciri.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Hexciri</title>
  <desc>Hexciri's square maze mark in pixels, in the theme's main color.</desc>
  <path fill="{{ icon_main }}" d="M0 0H15V15H9V14H14V1H8V3H3V12H12V3H11V2H13V13H8V15H0ZM1 1V7H2V2H7V1ZM2 8H1V14H7V13H2Z" transform="translate(46 46) scale(28)"/>
</svg>
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == CONTENT:
        print("icons/arcade/hexciri.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/arcade/hexciri.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/arcade/hexciri.svg.tpl created (5 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- icons/papercraft/hexciri.svg.tpl: new file (upstream #20726) ---
step "Adding icons/papercraft/hexciri.svg.tpl (upstream #20726)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 124 icons/papercraft/hexciri.svg.tpl edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/papercraft/hexciri.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Hexciri</title>
  <desc>Hexciri's square maze mark in the theme's main color, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(88 88) scale(22.4)">
      <path d="M0 0H15V15H9V14H14V1H8V3H3V12H12V3H11V2H13V13H8V15H0ZM1 1V7H2V2H7V1ZM2 8H1V14H7V13H2Z" fill="{{ icon_shadow }}" transform="translate(0 .38)"/>
      <path d="M0 0H15V15H9V14H14V1H8V3H3V12H12V3H11V2H13V13H8V15H0ZM1 1V7H2V2H7V1ZM2 8H1V14H7V13H2Z" fill="url(#main)"/>
    </g>
  </g>
</svg>
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == CONTENT:
        print("icons/papercraft/hexciri.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/papercraft/hexciri.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/papercraft/hexciri.svg.tpl created (16 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'titlebars patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 124: 4.6 dock rework, titlebars half (titlebars on every window, app-icon-only titlebars, themed Hexciri icon; upstream #20529, #20726)"
