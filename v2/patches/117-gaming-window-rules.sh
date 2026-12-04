#!/usr/bin/env bash
# Hexciri fork patch 117: gaming window rules (upstream #20451, #20552,
# #20792, #20938, #21283, #21619, 2026-11-27..2026-12-04).
# Upstream (basecamp/omarchy, quattro branch, range 1da3ffd..8b52200e):
#   a1d7fc1a8 #20451 Start Steam games under Proton fullscreen
#   690ded58a #20552 Tile main Steam window and fullscreen native Linux Steam games
#   d385937af #20792 Float Proton games instead of forcing them fullscreen
#   f72858ea3 #20938 Tag game windows and keep the touchpad live while typing in them
#   952b9dd31 #21283 Tag Proton games launched outside Steam, and keep every game from idling
#   f16e924a0 #21619 Hide an idle cursor while a game has focus
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries.
#
# What the six commits do, in order:
#   #20451: steam_app_<appid> (Proton) windows start fullscreen + idle_inhibit.
#   #20552: main Steam client tiles (title "^Steam$") instead of floating
#     centered 1100x700; secondary Steam windows still float; native Linux
#     Steam games (own window class, SteamGameId in /proc/<pid>/environ)
#     are tagged +steam-game and fullscreened on window.open, skipping the
#     client, steam_app_*, browsers/terminals cold-started from a game, and
#     floating dialogs. Adds o.has_tag() to helpers.lua and uses it in
#     workspace-modes.lua claim_opened().
#   #20792: Proton steam_app windows float instead of forcing fullscreen.
#   #20938: new default/hypr/apps/games.lua tags every game window +game
#     (content-type "game", steam_app_<id>, Minecraft, RetroArch, Game Vibes
#     webapp classes; native Steam games tagged from steam.lua), and turns
#     input.touchpad.disable_while_typing off while a game has focus,
#     restoring the configured value on focus loss / reload.
#   #21283: steam_proton windows (Proton run outside Steam: Epic, Heroic,
#     Lutris) are tagged +game too; idle_inhibit moves off the steam.lua
#     rules onto one games.lua rule ({ tag = "game" }, idle_inhibit
#     fullscreen), so every game stays awake when fullscreen.
#   #21619: while a game has focus the idle cursor hides after 2s of no
#     mouse movement and returns on movement; a user-set cursor timeout is
#     left alone. (Manual note in manual/26-gaming.md, not in FORK_OUT,
#     not ported.)
#
# PREREQUISITE NOTE: the assigned cluster is the five items (tag games,
# touchpad, Steam fullscreen/tiling, idle cursor, Proton outside Steam),
# which is five named commits if #20451 + #20552 are counted as the one
# "Steam fullscreen/tiling" item. #20792 is a sixth commit in the same
# hunk, and #21283's diff context requires it: #21283 edits the
# steam_app line from "{ float = true, idle_inhibit = ... }" to
# "{ float = true }", which only exists after #20792 changed
# #20451's fullscreen to float. Porting #21283 without #20792 would
# ship Proton games forced fullscreen, a behavior upstream reverted
# inside this same range. So this patch applies #20792's single-line
# change as a documented prerequisite of #21283, and the steam.lua
# result matches the upstream post-commit (8b52200e) content exactly.
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * NO apps.lua edit. Upstream #20938 adds "games" to a static module
#     list in default/hypr/apps.lua, but that list comes from upstream
#     c8217b831 (#20131), whose apps.lua hunk fork patch 31 DELIBERATELY
#     left out. The fork pin 94a8c3c still loads apps/ with
#     require_all.files(), which requires every *.lua in the directory
#     in sorted order. Creating default/hypr/apps/games.lua is enough;
#     it is picked up automatically. No games.lua exists in the fork.
#   * steam.lua "omarchy-mode-opened" -> "hexciri-mode-opened". The
#     fork-shell rename map rewrites the generic "omarchy-" prefix, so
#     the live fork's workspace-modes.lua OPENED_TAG is
#     "hexciri-mode-opened"; checking the upstream literal would never
#     match. One line, in the window.open handler only.
#   * workspace-modes.lua claim_opened() keeps "% 5". Upstream at
#     8b52200e reads "% CASCADE_SLOTS", from 02aa81bf4 (cascade floating
#     windows, #20795), which is NOT in this cluster. The port matches
#     #20552's post-image for this hunk (% 5, loop replaced by the
#     o.has_tag call), not the 8b52200e text.
#   * helpers.lua o.has_tag() is appended after transparent_window, the
#     same position as upstream. Anchor uses the RENAMED comment
#     ("Hexciri's standard ...", the rename map rewrites "Omarchy" ->
#     "Hexciri"), because patches run on the already-renamed FORK_OUT.
#   * test/shell.d/* changes in #20552, #20938, #21619 are not ported:
#     test/ is not in FORK_OUT.
#
# CONFLICT / pin analysis: the fork pin 94a8c3c (2026-11-23) predates
# all six commits (2026-11-27..2026-12-04), so none of this is in the
# fork yet. No existing fork patch touches apps.lua, apps/steam.lua,
# apps/games.lua, helpers.lua, or workspace-modes.lua (checked 2026-12-04
# across all 109 live patch files; patch 31 mentions apps.lua only in a
# comment about the skipped static-list hunk, patch 06 edits
# apps/system.lua only). Nothing to rework against.
#
# This patch edits FORK_OUT/default/hypr/apps/games.lua (new),
# FORK_OUT/default/hypr/apps/steam.lua (rewrite),
# FORK_OUT/default/hypr/helpers.lua (append o.has_tag), and
# FORK_OUT/default/hypr/workspace-modes.lua (claim_opened). Edits are
# written atomically (temp file in the same directory + rename, mode
# preserved; new file created 0644), like patch 112 does for install.sh
# and patch 116 does for looknfeel.lua. On a tree that already matches
# the upstream post-commit lines it is a no-op. A present file whose
# anchors drifted dies loud, so a real upstream drift fails instead of
# shipping half-patched.
#
# Standalone: bash v2/patches/117-gaming-window-rules.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-117/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream files (with the fork-shell
# rename map applied), and checks the changed lines match the upstream
# post-commit (8b52200e) content exactly (steam.lua byte-identical to
# the renamed upstream post-commit file, games.lua byte-identical to
# upstream), a second run is a no-op, and a drifted tree dies nonzero.
# No lua/luac on the VM, so byte-identity with the upstream post-commit
# lines is the check (same as patches 115/116).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "117-gaming-window-rules.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "117-gaming-window-rules.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. games.lua: new file, byte-identical to upstream @8b52200e (#20938 + #21283 + #21619) ---
step "Adding the game window rules (upstream #20938, #21283, #21619)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 117 games.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/apps/games.lua"

GAMES_LUA = r'''-- Every game window carries the "game" tag, so rules for games (here and in
-- the user's own config) target { tag = "game" } instead of a list of classes.
-- Windows that declare the game content type are tagged directly; most games
-- run under Xwayland and never do, so known game classes are listed too.
-- Native Linux Steam games are tagged from SteamGameId in steam.lua.
-- Proton names a game's window steam_app_<id> when Steam gives it an app id,
-- and steam_proton when another launcher (Epic, Heroic, Lutris) runs it.
o.window({ content = "game" }, { tag = "+game" })
o.window("^steam_app_\\d+$", { tag = "+game" })
o.window("^steam_proton$", { tag = "+game" })
o.window("^(com\\.mojang\\.minecraft|Minecraft\\*? \\d.*)$", { tag = "+game" })
o.window("^com\\.libretro\\.RetroArch$", { tag = "+game" })
o.window("^chrome-127\\.0\\.0\\.1__game-vibes-Default$", { tag = "+game" })
o.window("^chrome-_.*_Games_vibes_index\\.html-Default$", { tag = "+game" })

-- Keep the screen awake while any game is fullscreen.
o.window({ tag = "game" }, { idle_inhibit = "fullscreen" })

-- Two settings change while a game has focus, and go back to whatever the
-- config set once it loses focus.
--
-- Holding movement keys pauses the touchpad while typing, which leaves aiming
-- or looking around with it dead in games, so that is turned off.
--
-- A game played with a controller never moves the mouse or presses a key, so
-- nothing hides a cursor parked on top of it. It hides once the mouse has been
-- still for a moment and shows again when the mouse moves. A cursor timeout
-- the user set themselves is left alone.
local CURSOR_HIDE_SECONDS = 2
local typing_setting, cursor_setting = nil, nil

local function follow_focus(window)
  local in_game = window ~= nil and o.has_tag(window, "game")

  if in_game and typing_setting == nil then
    typing_setting = hl.get_config("input.touchpad.disable_while_typing")
    cursor_setting = hl.get_config("cursor.inactive_timeout")
    if typing_setting then
      hl.config({ input = { touchpad = { disable_while_typing = false } } })
    end
    if cursor_setting == 0 then
      hl.config({ cursor = { inactive_timeout = CURSOR_HIDE_SECONDS } })
    end
  elseif not in_game and typing_setting ~= nil then
    if typing_setting then
      hl.config({ input = { touchpad = { disable_while_typing = true } } })
    end
    if cursor_setting == 0 then
      hl.config({ cursor = { inactive_timeout = 0 } })
    end
    typing_setting, cursor_setting = nil, nil
  end
end

hl.on("window.active", follow_focus)

-- A reload applies the configured value again, even with a game focused.
hl.on("config.reloaded", function()
  typing_setting, cursor_setting = nil, nil
  follow_focus(hl.get_active_window())
end)
'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text):
    d = os.path.dirname(path)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".games.117.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, 0o644)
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
    if existing == GAMES_LUA:
        print("games.lua already present, skipping")
        sys.exit(0)
    _die("games.lua exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, GAMES_LUA)
print("patched: games.lua created (%d lines)" % len(GAMES_LUA.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. steam.lua: pin 3-line version -> upstream @8b52200e, one fork adaptation ---
# (#20451 Proton fullscreen, #20552 tile client + native games, #20792 float
# Proton games, #20938 tag native games +game, #21283 idle_inhibit to games.lua)
step "Rewriting the Steam window rules (upstream #20451, #20552, #20792, #20938, #21283)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 117 steam.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/apps/steam.lua"

STEAM_LUA = r'''-- Float Steam's secondary windows (Friends List, Settings, dialogs, etc.),
-- while tiling the main Steam client so it has no duplicate titlebar and
-- never sits on top of tiled games.
o.window("steam", { float = true, idle_inhibit = "fullscreen" })
o.window({ class = "steam", title = "^Steam$" }, { tile = true })
o.window({ class = "steam", title = "Friends List" }, { size = { 460, 800 } })

-- Games running under Proton get class steam_app_<appid>. Float them
-- rather than tiling them beside other windows. Battle.net's launcher
-- (steam_app_battlenet) keeps its own float rules.
o.window("^steam_app_\\d+$", { float = true })

-- Native Linux Steam games keep their own window class rather than
-- steam_app_<appid>, so they would open tiled beside other windows.
-- Steam exports SteamGameId to every game it launches (never to the Steam
-- client itself), so fullscreen non-floating game windows as they open and
-- tag them as games (see games.lua, which also keeps them from idling).

local function steam_game_id(pid)
  local file = pid and pid > 0 and io.open("/proc/" .. tostring(pid) .. "/environ", "rb")
  if not file then
    return nil
  end
  local env = "\0" .. (file:read("*a") or "")
  file:close()
  local id = env:match("%zSteamGameId=(%d+)%z")
  return id ~= "0" and id or nil
end

hl.on("window.open", function(window)
  local class = window.class or ""
  -- steam_app_* has its own rules above; skip the client without a /proc read.
  if class == "steam" or class:match("^steam_app_") then
    return
  end

  -- Ignore browsers and terminals cold-started from a game (they inherit SteamGameId).
  if o.has_tag(window, "chromium-based-browser") or o.has_tag(window, "firefox-based-browser") or o.has_tag(window, "terminal") then
    return
  end

  -- Leave dialogs and windows that floated on their own alone, while still
  -- catching normal windows that a floating workspace rule floated.
  if window.floating and not o.has_tag(window, "hexciri-mode-opened") then
    return
  end

  if not steam_game_id(window.pid) then
    return
  end

  hl.dispatch(hl.dsp.window.tag({ tag = "+steam-game", window = window }))
  hl.dispatch(hl.dsp.window.tag({ tag = "+game", window = window }))
  if (window.fullscreen or 0) == 0 then
    hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "set", window = window }))
  end
end)
'''

STEAM_PIN = """o.window("steam", { float = true, idle_inhibit = "fullscreen" })
o.window({ class = "steam", title = "Steam" }, { center = true, size = { 1100, 700 } })
o.window({ class = "steam", title = "Friends List" }, { size = { 460, 800 } })
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".steam.117.", suffix=".tmp")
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
        existing = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if existing == STEAM_LUA:
    print("steam.lua already present, skipping")
    sys.exit(0)
if existing != STEAM_PIN:
    _die("steam.lua is neither the pinned version nor the post-commit version, live file drifted")

_atomic_write(target, STEAM_LUA)
print("patched: steam.lua rewritten (%d lines)" % len(STEAM_LUA.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. helpers.lua: append o.has_tag after transparent_window (#20552) ---
step "Adding o.has_tag to helpers.lua (upstream #20552)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 117 helpers.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# Anchor is the RENAMED text: the fork-shell rename map rewrites "Omarchy"
# to "Hexciri" before patches run, so the live file says Hexciri's here.
TAIL_ANCHOR = """-- Opt a window in to Hexciri's standard active/inactive transparency. The tag
-- lets Appearance > Windows > Window Opacity turn these windows opaque or glassy.
function o.transparent_window(match, opacity)
  o.window(match, { opacity = opacity or "0.985 0.96", tag = "+transparent-window" })
end
"""

HAS_TAG = """
-- Dynamic tags carry their name; rule-applied tags carry a trailing "*".
function o.has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag == name or tag == name .. "*" then
      return true
    end
  end
  return false
end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".helpers.117.", suffix=".tmp")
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

if "function o.has_tag(window, name)" in raw:
    if raw.count("function o.has_tag(window, name)") != 1:
        _die("o.has_tag occurs more than once, live file drifted")
    if not raw.endswith(TAIL_ANCHOR + HAS_TAG):
        _die("o.has_tag present but not appended after transparent_window, live file drifted")
    print("helpers.lua already present, skipping")
    sys.exit(0)

if not raw.endswith(TAIL_ANCHOR):
    _die("helpers.lua does not end with the transparent_window block, live file drifted")

_atomic_write(target, raw + HAS_TAG)
print("patched: o.has_tag appended to helpers.lua")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. workspace-modes.lua: claim_opened loop -> o.has_tag (#20552) ---
step "Using o.has_tag in workspace-modes.lua claim_opened (upstream #20552)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 117 workspace-modes.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

# Matches #20552's post-image for this hunk. Upstream at 8b52200e reads
# "% CASCADE_SLOTS" here, from 02aa81bf4 (#20795, not in this cluster),
# so the port keeps the pinned "% 5".
OLD_CLAIM = """local function claim_opened(window)
  for _, tag in ipairs(window.tags or {}) do
    if tag == OPENED_TAG or tag == OPENED_TAG .. "*" then
      set_claimed(window, true)
      -- The next window the rule opens steps on from this one.
      cascade = (cascade + 1) % 5
      sync_open_rules()
      return
    end
  end
end
"""

NEW_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % 5
    sync_open_rules()
  end
end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".workspace-modes.117.", suffix=".tmp")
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

if NEW_CLAIM in raw:
    if raw.count(NEW_CLAIM) != 1:
        _die("new claim_opened occurs more than once, live file drifted")
    if OLD_CLAIM in raw:
        _die("both old and new claim_opened present, live file drifted")
    print("workspace-modes.lua already present, skipping")
    sys.exit(0)

if OLD_CLAIM not in raw:
    _die("pinned claim_opened block not found, live file drifted")
if raw.count(OLD_CLAIM) != 1:
    _die("pinned claim_opened block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_CLAIM, NEW_CLAIM, 1))
print("patched: claim_opened uses o.has_tag in workspace-modes.lua")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'gaming-window-rules patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 117: gaming window rules (game tag, touchpad live in games, Steam tile/fullscreen/float, idle cursor hides in games, Proton outside Steam; upstream #20451, #20552, #20792, #20938, #21283, #21619)"
