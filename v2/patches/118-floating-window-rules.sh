#!/usr/bin/env bash
# Hexciri fork patch 118: floating window rules (upstream #20778, #20787,
# #20791, #20792, #20795, #20801, #21091, 2026-11-27..2026-12-04).
# Upstream (basecamp/omarchy, quattro branch, range 1da3ffd..8b52200e):
#   02aa81bf4 #20801 Cascade floating windows down from the centre so none
#                     opens under the bar
#   cd5958025 #20795 Float a workspace's windows where they were tiled
#   d385937af #20792 Float Proton games instead of forcing them fullscreen
#   4872d13eb #20791 Have the titlebars draw their buttons' icons
#   c0f16f36e #21091 Give titlebar buttons no face of their own
#   476eaece0 #20778 Add a tile button to floating window titlebars
#   1fa1edbdf #20787 Leave the close button out of GTK and Firefox header bars
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries.
#
# What the seven commits do, in order:
#   #20778: new bin/omarchy-hyprland-window-tile (tiles a floating window,
#     first run only hints Super + T is the way back), a tile button row in
#     the floating titlebars, two i18n keys (window.tiled, window.tiledHint),
#     and a manual note (manual/04-navigation.md, not in FORK_OUT, not
#     ported).
#   #20787: GTK/Firefox header bars lose their close button: a first-run
#     gsettings step (install/user/first-run/gtk-window-buttons.sh) plus a
#     migration for existing installs, and helpers.lua stops treating GNOME
#     header-bar apps (Disks, Papers) as self-framed, so they take the
#     Hyprland titlebar like any other window.
#   #20791: titlebar buttons get a shape (close/tile/maximize/minimize)
#     drawn by the titlebar plugin; the icon text stays for a plugin from
#     before the shapes. The tile icon changes from the Nerd Font glyph to
#     the plain ◫.
#   #20792: Proton steam_app windows float instead of forcing fullscreen.
#     ALREADY SHIPPED by patch 117 (steam.lua post-image has
#     { float = true }); nothing to do here, listed so the cluster is
#     accounted for in full.
#   #20795: floating a workspace keeps its windows where they were tiled
#     (inset a little, lowered for the titlebar); a window that had nearly
#     the whole screen, or one scrolled out of view, takes the mode's own
#     centred size instead, cascaded. Adds the TITLEBAR_HEIGHT /
#     CASCADE_STEP / CASCADE_SLOTS / IN_PLACE_INSET / LONE_SHARE constants,
#     usable_area(), cascade_offset(), and place(window, spot); the open
#     rule position and claim_opened step from the same cascade.
#   #20801: the cascade starts at the centre and only goes down (a step up
#     would lift the titlebar under the bar on a short screen), and the
#     cascade narrows from 7 slots to 4.
#   #21091: titlebar buttons have no face of their own: the button
#     background goes transparent and inactive_button_color is dropped, so
#     no box shows wherever the window is not fully opaque.
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * Patch order matters: patch 117 runs first and rewrote claim_opened()
#     to the o.has_tag form with "% 5". This patch's #20795 hunk changes
#     that "% 5" to "% CASCADE_SLOTS" on the post-117 text, as upstream
#     at 8b52200e reads it.
#   * The constants land after the TITLEBARS line, not after a TITLEBAR_TAG
#     line: the fork pin has no TITLEBAR_TAG (that comes from a different
#     upstream commit, not in this cluster), and neither does this patch
#     add the titlebar-tag window rule, the bar_app_icon options, the
#     Chromium csd / pip / overlay no_bar rules, the follow-mouse removal,
#     or the titlebars-on-every-load rework. Those are other commits in the
#     same range and are NOT ported here; the sim checks the patched file
#     differs from the pin only by this cluster's hunks.
#   * helpers.lua #20787 comment drops the ", except a browser set to use
#     the system title bar..." clause: that clause describes #20557
#     (Chromium system title bar), which is after the fork pin and not in
#     this cluster. "Omarchy's empty GTK button layout" reads "Hexciri's"
#     after the rename map.
#   * bin file is created as bin/hexciri-hyprland-window-tile (patches run
#     on the already-renamed FORK_OUT), mode 0755: the installer chmods
#     bin/* BEFORE patches run (patches 101/102 precedent), so a
#     patch-created bin file must chmod itself. The "# omarchy:summary"
#     marker lines stay as-is: the rename map has no omarchy: rule, and
#     the sibling hexciri-hyprland-window-minimize keeps them too.
#   * The tile script is #20778's version, not the 8b52200e file: a later
#     commit in the range added the Tiny notification-id guard, which is
#     not in this cluster.
#   * NOT ported (no FORK_OUT home): #20778's manual/04-navigation.md
#     note and #20787's docs/file-layout.md line (manual/ and docs/ are
#     not in FORK_OUT, patch 117 precedent); #20787's first-run script
#     install/user/first-run/gtk-window-buttons.sh, its
#     provision-first-run step, and its migration
#     migrations/1795967957.sh (the fork has no install/user/first-run/
#     provisioning tree and no migrations runner; patches 40/96/97 note
#     this, patches 86/94 port migrations inline in install.sh). The
#     gsettings default for fresh installs and the migration for existing
#     installs still need that inline install.sh follow-up: until it
#     lands, GTK/Firefox keep their own header-bar close button, and
#     Disks/Papers gain a Hyprland titlebar above their own header bar
#     (double header) from the helpers.lua hunk alone.
#   * test/shell.d/* changes in #20778, #20791, #20795, #21091 are not
#     ported: test/ is not in FORK_OUT.
#
# CONFLICT / pin analysis: the fork pin 94a8c3c (2026-11-23) predates all
# seven commits (2026-11-27..2026-12-04), so none of this is in the fork
# yet. No existing fork patch touches workspace-modes.lua except patch
# 117 (claim_opened, reworked against above), and none touches
# helpers.lua self_framed_apps, bin/hexciri-hyprland-window-tile, or
# the window.tiled i18n keys (checked 2026-12-04 across all live patch
# files). Nothing else to rework against.
#
# This patch edits FORK_OUT/default/hypr/workspace-modes.lua (place /
# cascade / titlebar buttons), FORK_OUT/default/hypr/helpers.lua
# (self_framed_apps), FORK_OUT/bin/hexciri-hyprland-window-tile (new),
# and FORK_OUT/default/i18n/en/cli.json (window.tiled keys). Edits are
# written atomically (temp file in the same directory + rename, mode
# preserved; new files created with their final mode), like patch 112
# does for install.sh and patch 117 does for games.lua. On a tree that
# already matches the upstream post-commit lines it is a no-op. A
# present file whose anchors drifted dies loud, so a real upstream drift
# fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/118-floating-window-rules.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-118/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream files (with the fork-shell
# rename map applied, then patch 117 applied first, as MANIFEST order
# requires), and checks the changed lines match the upstream post-commit
# (8b52200e) content for this cluster's hunks, a second run is a no-op,
# and a drifted tree dies nonzero. No lua/luac on the VM, so
# byte-identity with the upstream post-commit lines is the check (same
# as patches 115/116/117).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "118-floating-window-rules.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "118-floating-window-rules.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. workspace-modes.lua: #20795 place/cascade + #20801 cascade-from-centre
#     + #20778 tile button + #20791 button shapes + #21091 faceless buttons ---
step "Floating window rules in workspace-modes.lua (upstream #20778, #20791, #20795, #20801, #21091)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 118 workspace-modes.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

OLD_CONSTANTS_ANCHOR = """local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
"""

NEW_CONSTANTS = """local TITLEBARS = "/usr/lib/hexciri-hyprland-titlebars/titlebars.so"
local TITLEBAR_HEIGHT = 30
local CASCADE_STEP = 36
local CASCADE_SLOTS = 4
local IN_PLACE_INSET = 10
local LONE_SHARE = 0.8
"""

OLD_PLACE = """-- A window the mode floats opens at a comfortable size in the middle of its
-- monitor, each one stepped from the last so a workspace floated all at once does
-- not leave every window stacked exactly on the one beneath it.
local function place(window)
  local monitor = window.monitor
  if not monitor or not monitor.width then
    return
  end

  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)

  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end

  local reserved = monitor.reserved or {}
  width = width - (reserved.left or 0) - (reserved.right or 0)
  height = height - (reserved.top or 0) - (reserved.bottom or 0)

  hl.dispatch(hl.dsp.window.resize({
    x = math.min(1100, math.floor(width * 0.64)),
    y = math.min(760, math.floor(height * 0.68)),
    relative = false,
    window = window,
  }))
  hl.dispatch(hl.dsp.window.center({ window = window }))

  cascade = (cascade + 1) % 5
  hl.dispatch(hl.dsp.window.move({ x = cascade * 24 - 48, y = cascade * 24 - 48, relative = true, window = window }))
end
"""

NEW_PLACE = """-- How far a cascaded window sits from the centre of its monitor, each one a
-- step down and to the right of the last. A step clears the titlebar of the
-- window beneath. The cascade starts at the centre and only goes down: a step
-- up would lift the titlebar under the bar on a short screen.
local function cascade_offset()
  return cascade * CASCADE_STEP
end

-- The part of a monitor windows have to themselves, in the layout's own
-- coordinates.
local function usable_area(monitor)
  local width = math.floor(monitor.width / monitor.scale)
  local height = math.floor(monitor.height / monitor.scale)

  if (monitor.transform or 0) % 2 == 1 then
    width, height = height, width
  end

  local reserved = monitor.reserved or {}
  return {
    x = (monitor.x or 0) + (reserved.left or 0),
    y = (monitor.y or 0) + (reserved.top or 0),
    width = width - (reserved.left or 0) - (reserved.right or 0),
    height = height - (reserved.top or 0) - (reserved.bottom or 0),
  }
end

-- A workspace floated with windows on it keeps its arrangement: each window
-- comes loose where it was tiled, drawn in a little and lowered to make room
-- for its titlebar, so nothing lands on top of anything else.
--
-- That only holds for a window sharing the screen. One that had nearly all of
-- it -- alone, as a full column, or just carried in to a workspace where
-- nothing else is tiled -- and one not wholly in view take a comfortable size
-- in the middle instead, stepped from the last so they do not stack exactly on
-- each other.
local function place(window, spot)
  local monitor = window.monitor
  if not monitor or not monitor.width then
    return
  end

  local area = usable_area(monitor)
  local in_view = spot.x >= area.x and spot.x + spot.width <= area.x + area.width
    and spot.y >= area.y and spot.y + spot.height <= area.y + area.height
  local fills = spot.width > area.width * LONE_SHARE and spot.height > area.height * LONE_SHARE

  if in_view and not fills then
    local titlebar = hl.plugin and hl.plugin.hyprbars and TITLEBAR_HEIGHT or 0
    hl.dispatch(hl.dsp.window.resize({
      x = spot.width - IN_PLACE_INSET * 2,
      y = spot.height - IN_PLACE_INSET * 2 - titlebar,
      relative = false,
      window = window,
    }))
    hl.dispatch(hl.dsp.window.move({
      x = spot.x + IN_PLACE_INSET,
      y = spot.y + IN_PLACE_INSET + titlebar,
      relative = false,
      window = window,
    }))
    return
  end

  hl.dispatch(hl.dsp.window.resize({
    x = math.min(1100, math.floor(area.width * 0.64)),
    y = math.min(760, math.floor(area.height * 0.68)),
    relative = false,
    window = window,
  }))
  hl.dispatch(hl.dsp.window.center({ window = window }))

  local step = cascade_offset()
  hl.dispatch(hl.dsp.window.move({ x = step, y = step, relative = true, window = window }))
  cascade = (cascade + 1) % CASCADE_SLOTS
end
"""

OLD_FLOAT = """-- Every tiled window is claimed before any of them is floated: floating one
-- member of a group floats the rest, and a single pass would then find those
-- already floating and leave them to be stranded when the mode ends.
local function float_for_mode(windows)
  local claiming = {}

  for _, window in ipairs(windows) do
    set_on_floating_workspace(window, true)

    if not window.floating and (window.fullscreen or 0) == 0 then
      set_claimed(window, true)
      table.insert(claiming, window)
    end
  end

  for _, window in ipairs(claiming) do
    set_floating(window, true)
    place(window)
  end
end
"""

NEW_FLOAT = """-- Every tiled window is claimed before any of them is floated: floating one
-- member of a group floats the rest, and a single pass would then find those
-- already floating and leave them to be stranded when the mode ends. Each
-- one's tiled spot is read then too, as the rest of the workspace is laid out
-- again each time a window leaves it.
local function float_for_mode(windows)
  local claiming = {}

  for _, window in ipairs(windows) do
    set_on_floating_workspace(window, true)

    if not window.floating and (window.fullscreen or 0) == 0 then
      set_claimed(window, true)
      table.insert(claiming, {
        window = window,
        spot = { x = window.at.x, y = window.at.y, width = window.size.x, height = window.size.y },
      })
    end
  end

  for _, claim in ipairs(claiming) do
    set_floating(claim.window, true)
    place(claim.window, claim.spot)
  end
end
"""

OLD_OPEN_POSITION = """local function open_position()
  local step = cascade * 24 - 48
  return string.format("(monitor_w-%s)/2+(%d) (monitor_h-%s)/2+(%d)", OPEN_WIDTH, step, OPEN_HEIGHT, step)
end
"""

NEW_OPEN_POSITION = """local function open_position()
  local step = cascade_offset()
  return string.format("(monitor_w-%s)/2+(%d) (monitor_h-%s)/2+(%d)", OPEN_WIDTH, step, OPEN_HEIGHT, step)
end
"""

# Post-patch-117 text: claim_opened already uses o.has_tag with "% 5".
OLD_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % 5
    sync_open_rules()
  end
end
"""

NEW_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % CASCADE_SLOTS
    sync_open_rules()
  end
end
"""

OLD_BAR_HEIGHT = """        bar_height = 30,
"""

NEW_BAR_HEIGHT = """        bar_height = TITLEBAR_HEIGHT,
"""

OLD_INACTIVE_BUTTON = """        inactive_button_color = colors.titlebar,
"""

OLD_BUTTONS = """  for _, button in ipairs({
    { icon = "×", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    { icon = "□", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", " .. window .. " })'" },
    -- Minimized windows wait in the dock, which brings them back.
    { icon = "−", action = "hexciri-hyprland-window-minimize %WINDOW%" },
  }) do
    hl.plugin.hyprbars.add_button({
      bg_color = colors.titlebar,
      fg_color = colors.foreground,
      size = 20,
      icon = button.icon,
      action = button.action,
    })
  end
"""

NEW_BUTTONS = """  -- The titlebars draw each shape themselves, in one frame with one stroke. The
  -- icon is the text a plugin from before the shapes shows in its place. A
  -- button has no face of its own: one in the bar's color is a second layer of
  -- it, which shows as a box wherever the window isn't fully opaque.
  for _, button in ipairs({
    { icon = "×", shape = "close", action = "hyprctl dispatch 'hl.dsp.window.close({ " .. window .. " })'" },
    -- Tiling takes the titlebar away, so Super + T is the way back.
    { icon = "◫", shape = "tile", action = "hexciri-hyprland-window-tile %WINDOW%" },
    { icon = "□", shape = "maximize", action = "hyprctl dispatch 'hl.dsp.window.fullscreen({ mode = \\"maximized\\", action = \\"toggle\\", " .. window .. " })'" },
    -- Minimized windows wait in the dock, which brings them back.
    { icon = "−", shape = "minimize", action = "hexciri-hyprland-window-minimize %WINDOW%" },
  }) do
    hl.plugin.hyprbars.add_button({
      bg_color = "rgba(00000000)",
      fg_color = colors.foreground,
      size = 20,
      icon = button.icon,
      shape = button.shape,
      action = button.action,
    })
  end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".workspace-modes.118.", suffix=".tmp")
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

pairs = [
    ("constants", OLD_CONSTANTS_ANCHOR, NEW_CONSTANTS),
    ("place", OLD_PLACE, NEW_PLACE),
    ("float_for_mode", OLD_FLOAT, NEW_FLOAT),
    ("open_position", OLD_OPEN_POSITION, NEW_OPEN_POSITION),
    ("claim_opened", OLD_CLAIM, NEW_CLAIM),
    ("bar_height", OLD_BAR_HEIGHT, NEW_BAR_HEIGHT),
    ("buttons", OLD_BUTTONS, NEW_BUTTONS),
]

# The constants pair's old anchor is the first line of its new text, so
# whole-block presence cannot tell applied from pristine there: use
# distinct markers instead.
NEW_MARKERS = [
    "local CASCADE_SLOTS = 4\n",
    "local function place(window, spot)",
    "spot = { x = window.at.x",
    "local step = cascade_offset()",
    "cascade = (cascade + 1) % CASCADE_SLOTS",
    "bar_height = TITLEBAR_HEIGHT,",
    'shape = "tile"',
]
OLD_BLOCKS = [OLD_PLACE, OLD_FLOAT, OLD_OPEN_POSITION, OLD_CLAIM, OLD_BAR_HEIGHT, OLD_BUTTONS]

if (all(m in raw for m in NEW_MARKERS)
        and all(b not in raw for b in OLD_BLOCKS)
        and OLD_INACTIVE_BUTTON not in raw
        and "cascade * 24 - 48" not in raw):
    print("workspace-modes.lua already present, skipping")
    sys.exit(0)

# A half-applied tree is a drifted tree: die instead of mixing states.
PIN_CLAIM = """local function claim_opened(window)
  for _, tag in ipairs(window.tags or {}) do
"""
if PIN_CLAIM in raw:
    _die("workspace-modes.lua still has the pre-patch-117 claim_opened, run patch 117 first")
if any(m in raw for m in NEW_MARKERS) or any(b not in raw for b in OLD_BLOCKS):
    _die("workspace-modes.lua is half-applied, live file drifted")

out = raw
for name, old, new in pairs:
    if out.count(old) != 1:
        _die("workspace-modes.lua %s anchor occurs %d times, want exactly 1" % (name, out.count(old)))
    out = out.replace(old, new, 1)

# inactive_button_color is a single-line delete, not a pair.
if out.count(OLD_INACTIVE_BUTTON) != 1:
    _die("workspace-modes.lua inactive_button_color anchor occurs %d times, want exactly 1" % out.count(OLD_INACTIVE_BUTTON))
out = out.replace(OLD_INACTIVE_BUTTON, "", 1)

_atomic_write(target, out)
print("patched: workspace-modes.lua floating rules (place/cascade/titlebar buttons)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. helpers.lua: #20787 stops treating GNOME header-bar apps as self-framed ---
step "Leaving GNOME header-bar apps to the Hyprland titlebar (upstream #20787)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 118 helpers.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# Pinned comment: the fork pin predates #20557, so it has no ", except a
# browser set to use the system title bar..." clause. The new comment drops
# that clause too; only the fork's own reality is described.
OLD_SELF_FRAMED = """-- Apps that draw their own header with a close button: those browsers and GNOME
-- apps with a header bar. Floating workspaces give them no titlebar. Web apps
-- keep theirs, having no tab strip to drag the window by.
--
-- Their maximize button stays off (GNOME's default button layout) and their
-- maximize requests stay suppressed: Hyprland reports every app as maximized and
-- takes any maximize request as a toggle, so Chrome's request to return to
-- "maximized" after leaving fullscreen would maximize a normal window.
o.self_framed_apps = "(" .. o.chromium_browsers .. "|org\\\\.gnome\\\\.(DiskUtility|Papers))"
"""

NEW_SELF_FRAMED = """-- Apps that draw their own header with a close button: those browsers.
-- Floating workspaces give them no titlebar. Web apps keep theirs, having no
-- tab strip to drag the window by. GTK apps with a header bar are not here:
-- Hexciri's empty GTK button layout leaves them no close button, so they take
-- the titlebar like any other window.
--
-- Their maximize requests stay suppressed: Hyprland reports every app as
-- maximized and takes any maximize request as a toggle, so Chrome's request to
-- return to "maximized" after leaving fullscreen would maximize a normal window.
o.self_framed_apps = o.chromium_browsers
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".helpers.118.", suffix=".tmp")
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

if NEW_SELF_FRAMED in raw:
    if raw.count(NEW_SELF_FRAMED) != 1:
        _die("new self_framed_apps occurs more than once, live file drifted")
    if OLD_SELF_FRAMED in raw:
        _die("both old and new self_framed_apps present, live file drifted")
    print("helpers.lua already present, skipping")
    sys.exit(0)

if OLD_SELF_FRAMED not in raw:
    _die("pinned self_framed_apps block not found, live file drifted")
if raw.count(OLD_SELF_FRAMED) != 1:
    _die("pinned self_framed_apps block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_SELF_FRAMED, NEW_SELF_FRAMED, 1))
print("patched: self_framed_apps is Chromium browsers only in helpers.lua")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. bin/hexciri-hyprland-window-tile: new file, #20778 as renamed ---
step "Adding the tile-a-window helper (upstream #20778)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 118 window-tile edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-window-tile"

# #20778's version, renamed: the 8b52200e file carries a later commit's Tiny
# notification-id guard, which is not in this cluster. The "# omarchy:"
# marker lines stay: the rename map has no omarchy: rule, and the sibling
# hexciri-hyprland-window-minimize keeps them too.
TILE_SH = r'''#!/bin/bash

# omarchy:summary=Tile a floating window
# omarchy:args=[window-address]

# The active window when given no address. This is what the titlebar's tile
# button runs. A dispatch that fails tiled nothing, so it says nothing either.
if [[ -n ${1:-} ]]; then
  hyprctl dispatch "hl.dsp.window.float({ action = \"off\", window = \"address:$1\" })" >/dev/null || exit 1
else
  hyprctl dispatch 'hl.dsp.window.float({ action = "off" })' >/dev/null || exit 1
fi

# A tiled window has no titlebar, so no button to float it again with. The
# first time says which key does, and never again.
HINTED="${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/window-tile-hinted"

if [[ ! -e $HINTED ]] && hexciri-notification-send -g 󱂬 "$(hexciri-i18n window.tiled)" "$(hexciri-i18n window.tiledHint)" >/dev/null; then
  mkdir -p "$(dirname "$HINTED")" && touch "$HINTED"
fi
'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".window-tile.118.", suffix=".tmp")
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
    if existing == TILE_SH:
        if stat.S_IMODE(os.stat(target).st_mode) != 0o755:
            os.chmod(target, 0o755)
            print("patched: hexciri-hyprland-window-tile mode fixed to 0755")
            sys.exit(0)
        print("hexciri-hyprland-window-tile already present, skipping")
        sys.exit(0)
    _die("hexciri-hyprland-window-tile exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, TILE_SH, 0o755)
print("patched: hexciri-hyprland-window-tile created (%d lines)" % len(TILE_SH.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. default/i18n/en/cli.json: #20778 window.tiled keys ---
step "Adding the tile hint strings (upstream #20778)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 118 cli.json edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/cli.json"

OLD_SQUARE = """  "window.squareOff": "Disable single-window square aspect ratio",
  "window.squareOn": "Enable single-window square aspect ratio",
"""

NEW_SQUARE = """  "window.squareOff": "Disable single-window square aspect ratio",
  "window.squareOn": "Enable single-window square aspect ratio",
  "window.tiled": "Window tiled",
  "window.tiledHint": "Float it again using Super + T.",
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".cli-json.118.", suffix=".tmp")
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

if '"window.tiled": "Window tiled",' in raw:
    # NEW_SQUARE contains OLD_SQUARE as its first lines, so whole-block
    # presence cannot tell applied from pristine: check the new keys.
    if raw.count('"window.tiled": "Window tiled",') != 1:
        _die("window.tiled key occurs more than once, live file drifted")
    if raw.count('"window.tiledHint": "Float it again using Super + T.",') != 1:
        _die("window.tiledHint key occurs more than once, live file drifted")
    print("cli.json already present, skipping")
    sys.exit(0)

if OLD_SQUARE not in raw:
    _die("pinned window.square block not found, live file drifted")
if raw.count(OLD_SQUARE) != 1:
    _die("pinned window.square block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_SQUARE, NEW_SQUARE, 1))
print("patched: window.tiled keys added to cli.json")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'floating-window-rules patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 118: floating window rules (float where tiled, cascade from centre, tile button + shapes, faceless titlebar buttons, GTK header-bar apps take the titlebar; upstream #20778, #20787, #20791, #20792, #20795, #20801, #21091)"
