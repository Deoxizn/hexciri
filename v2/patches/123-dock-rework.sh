#!/usr/bin/env bash
# Hexciri fork patch 123: 4.6 dock rework, dock half (upstream #20529,
# #20569, #20567, #20572, #20646, #20726, #20751, #20759, #20761, #20765,
# #20779, #20782, #20796, #20816, #20889, #20981, #21098, #21224, #21145,
# #21346, #21203, 2026-11-28..2026-12-02). The titlebars half of the same
# cluster is patch 124.
# Renumbered 2026-12-04: this was patch 121 when written, but
# 121-monitor-mirror.sh and 122-monitor-boot-reapply.sh landed on nyx
# (HEAD fad82da0) while the sim ran. Both touch install.sh only (monitor
# mirror healing step, monitor boot-recovery step); neither touches a
# FORK_OUT file, and the live install.sh at fad82da0 is byte-identical
# to the one this patch was simmed against, so the renumber is clean.
# Upstream (basecamp/omarchy, quattro branch, range 1da3ffd..8b52200e):
#   eb3bc1d86 #20529 Floating titlebars everywhere, and a dock on every workspace
#   4212df48a #20569 Start the dock at the bottom again
#   a65cfcb5f #20567 Update default dock pinned apps
#   aaf366af0 #20572 Let the dock's visibility be chosen
#   355d11a8b #20646 Skip the hyprbars app icon option when the loaded plugin predates it
#   fe3d72194 #20726 Show only app icons in floating titlebars and theme the Omarchy icon
#   5dcc3c493 #20751 Use Omarchy icon and themed fallback for unclaimed dock windows
#   e3c73b38f #20759 Make the dock's apps button smaller than the app icons
#   f0f1d7294 #20761 Show the launcher icon in HEY and Zoom titlebars
#   7951abf00 #20765 Place the dock at once when switching workspaces
#   3191c7d19 #20779 Keep the dock as it was under a fullscreen window
#   6436f4ee5 #20782 Add omarchy refresh dock
#   e7f1cf6b8 #20796 Fold the dock's tiling toggle into its visibility, and list Dock under Menu Bar
#   f2d61dfc7 #20816 Remove Hype and Monologue from the default dock
#   7cbb69e09 #20889 Widen the area that reveals the dock and keeps it out
#   5b024bd9a #20981 Move the dock off a bottom bar, and hide it on desktops that tile by default
#   bf59c5123 #21098 Replace the dock's mist with an optional blurred backdrop
#   8210b67b7 #21224 Make the dock glassy by default, set like the bar's background
#   5742de23c #21145 Add Auto Dock: a glassy shelf only once the workspace has a window
#   088544af5 #21346 Let dock slots receive clicks at the screen edge
#   917d859e9 #21203 Preserve the fallback bar when editing dock pins
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries.
#
# What the cluster does, net effect (intermediate reverts inside the
# cluster are not ported: #20569 reverts #20529's dock-at-right in four
# places, #21224 renames #21098's backdrop to background glassy/none,
# #21145 renames that to auto, #20796 removes the tiling subcommand):
#   #20529: the foundation. Dock on every workspace (not just floating
#     ones): autohide becomes a tiling toggle, position default moves to
#     right, the dock gains move props + DockMovePreview drag outline,
#     a mist Canvas behind it, submenus (position/layout), a minimized
#     windows dialog, and the layout-toggle bin gains direct mode set.
#     Titlebars move to every window (patch 124). The minimize bin gates
#     on tiling + floating instead of floating only.
#   #20569: dock back at the bottom (position default right -> bottom in
#     the bin, shell.json, DockModel.js, DockWindow.qml).
#   #20567 / #20816: upstream pinned-apps churn (add agent + Game Vibes,
#     remove hype/monologue). Fork no-op: patch 03 owns the pins.
#   #20572: visibility chooser: always / first-app / hidden, with
#     autohide read as hidden for legacy configs. DockModel
#     normalizeVisibility, Dock.qml visibility property, DockWindow
#     autohide formula + visibility submenu, menu/i18n rows.
#   #20646: hyprbars guard. No-op in the fork: the pin has no
#     `bar_app_icon = true,` line for it to guard (that line arrived
#     between pin and #20646 via #20557, which is not ported).
#   #20726: titlebars show only app icons; the Omarchy icon gets themed
#     (patch 124: hexciri.svg.tpl x2).
#   #20751: unclaimed dock windows use the Omarchy icon and a themed
#     application-x-executable fallback (iconCandidates, AppLibrary
#     iconSource rework + scan command, new svg.tpl x2).
#   #20759: the dock's apps button is smaller than the app icons.
#   #20761: HEY and Zoom titlebars show the launcher icon (Dock.qml
#     webAppEntries + DockModel webAppEntryId; the .desktop +
#     migration hunks are not ported, see below).
#   #20765: the dock places at once on workspace switch (tuckTarget /
#     placeTuck / settleWorkspace, NumberAnimation).
#   #20779: the dock keeps its place under a fullscreen window
#     (visible: window.present, covered(), placeDense/catchUpTuck).
#   #20782: `hexciri-dock defaults` + new bin/hexciri-refresh-dock +
#     DockModel orderKeepsPins + menu refresh row.
#   #20796: tiling toggle folds into visibility (new `off` value, which
#     restores minimized windows); minimize bin gates on visibility off;
#     menu dock block moves up, tiling rows removed, visibility.off row
#     added.
#   #20889: the edge trigger area that reveals the dock and keeps it out
#     is widened.
#   #20981: shell-config commit() writes through a linked shell.json;
#     the dock moves off a bottom bar and hides on desktops that tile
#     by default (the two migrations are not ported, see below).
#   #21098: the mist Canvas is replaced by an optional blurred backdrop
#     (dock-glassy.lua toggle + sync_glass + backdrop rows); the
#     hover-submenu timer is deleted (immediate open on hover).
#   #21224: backdrop becomes background (glassy/none), sync-glass gains
#     background + visibility, new sync-glass subcommand.
#   #21145: background gains `auto` (the default): the shelf is glassy
#     while a window is on the workspace, clear when empty. Shell.json
#     background glassy -> auto.
#   #21346: dock slots receive clicks at the screen edge (leftInset /
#     topInset, shelf and slot geometry rework).
#   #21203: editing dock pins preserves the fallback bar: shell-config
#     NORMALIZE only normalizes bar.layout when .bar is an object,
#     shell.qml gains effectiveBarConfig() + findEntryLocation.
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * Pin predates the cluster: the fork pin 94a8c3c (2026-11-23) is
#     before all 21 commits, so none of this is in the fork yet. The
#     sim proves the patched files differ from the pin only by this
#     cluster's hunks (plus the prior fork patches listed below).
#   * Menu lean (patch 02, 2026-11-24, Devi: dock settings live in
#     Hexciri Settings, not Super+Alt+Space): the position rows are NOT
#     re-added, and the dock block is NOT moved up (the top-bar position
#     rows it moved under are gone by the same lean). The visibility and
#     background rows ARE ported (no Settings UI covers them yet, and the
#     dock's own right-click submenu has them), as is the refresh row.
#   * Refresh row re-anchored: patch 52 moved update.config.* under
#     setup.config.factory-reset.*, so the refresh row lands as
#     setup.config.factory-reset.dock after factory-reset.shell, with
#     the i18n key to match. The fork's menu still carries orphaned
#     update.config.* i18n keys from patch 52; pre-existing, not mine.
#   * config/shell.json: dock.background "auto" via JSON (patch 120
#     precedent). Pins stay patch 03's list; position stays bottom.
#   * install.sh: refresh-dock is added to is_allowed_bin (the list has
#     refresh-shell/tmux/hyprsunset/applications/config but no
#     refresh-dock and no refresh-* glob), or the new
#     bin/hexciri-refresh-dock would never land in FORK_OUT. Atomic
#     write + bash -n validation, patch 112/114 style.
#   * #20769 layout-cycle reorder is NOT ported (non-cluster): the
#     cycle order stays eb3bc1d86's (next dwindle->scrolling->floating,
#     back dwindle->floating->scrolling) in the layout-toggle bin, the
#     DockWindow layout submenu, and the menu workspace-layout rows.
#   * #21552 echo removals are NOT ported (non-cluster): the four
#     `echo` lines in hexciri-dock (position set, pins set, pin,
#     unpin) are restored on top of the post-cluster file.
#   * #20923 launch-feedback Connections blocks are NOT ported
#     (non-cluster): Dock.qml and AppLibrary.qml keep their pin text.
#   * NOT ported (no FORK_OUT home): test/shell.d/*, manual/, docs/,
#     default/agents/skills/ (patch 120 precedent); the #20761
#     HEY.desktop + Zoom.desktop StartupWMClass hunks and migration
#     1795961905 (the fork ships only omarchy-browser, omarchy-terminal
#     and foot desktop files); migrations 1796068910 (dock to the right
#     when the bar is at the bottom) and 1796068911 (visibility hidden
#     unless workspaces float by default) from #20981 (the fork runs no
#     upstream migrations; existing users can run `hexciri dock
#     visibility hidden` once). The portable parts of #20761
#     (webAppEntries + webAppEntryId) ARE ported. Note: webAppEntryId
#     only claims `chrome-` prefixed classes; fork webapps use Brave
#     (e.g. Muse class brave-muse.ai__-Default), so HEY/Zoom-style
#     claiming does not fire for Brave webapps yet.
#   * The dock's mist (#21098) is dock work, not bar work (patch 120
#     notes); the mist Canvas eb3bc1d86 adds is removed again by
#     #21098 inside this same cluster, net zero.
#
# REWORK vs earlier fork patches (checked 2026-12-04 across all live
# patch files):
#   * Patch 03 (dock pinned list) rewrote config/shell.json once via
#     json.dump; this patch edits the same file with json.load/dump, so
#     its format is whatever 03 left, and the dock pins are validated
#     intact after the edit.
#   * Patch 20 (dock window matching) touches Dock.qml only
#     (activate() workspace threading, noAnim helper, bringForward
#     in-process dispatch + workspace arg + guards + minimized-from-*
#     tag removal). This patch keeps 20's activate/bringForward
#     byte-identical; no cluster commit touches them (only test-file
#     mentions in #20751). The sim applies 20 first and validates its
#     markers survive.
#   * Patch 23 (bringForward hex-address validation) and patch 25
#     (noAnim check/fallback) touch Dock.qml in regions disjoint from
#     this patch's hunks; the sim applies them first and validates.
#   * Patch 57 touches DockWindow.qml (visible: window.shown in the
#     PanelWindow header); #20779 supersedes it with visible:
#     window.present. The sim applies 57 first.
#   * Patch 14 (typo-search) owns MenuModel.js searchScore and the
#     typo apparatus; the cluster's only MenuModel.js hunk is the
#     GUARD_READERS edit. Upstream later REMOVED the whole typo-search
#     apparatus (#10457/#21612, not in this cluster, not ported); this
#     patch preserves it. The sim applies 14 first and validates the
#     typo functions survive.
#   * Patches 26/28 touch AppLibrary.qml (rescan queue, argv-safe
#     launch, icon-scan dirs, icon debounce, iconIndexScanCommand awk
#     rewrite); #20751's iconIndexScanCommand hunks are written against
#     28's NEW text, so they apply to the post-28 base. The sim applies
#     26/28 first.
#   * Patches 58/83 touch shell.qml (deferral gate, in-flight guard,
#     metadata-refresh guard, lazy widgets); #21203's three hunks are
#     disjoint (effectiveBarConfig, placement var, findEntryLocation).
#     The sim applies 58/83 first and validates their regions survive
#     byte-identical. #20244 (83's upstream) is not in the pin..post
#     range, so the fork is ahead of upstream @8b52200e there.
#   * Patches 117/118 touch workspace-modes.lua and helpers.lua
#     (titlebars(), button shapes, claim_opened); the titlebars half
#     is patch 124, reworked against that base.
#   * Patch 120 (clear-bar) touches config/shell.json (bar.background
#     "none") and shell.qml; disjoint from this patch's dock.background
#     and effectiveBarConfig hunks. The sim applies 120 first.
#   * Patch 02's menu lean removed appearance.dock.autohide /
#     always-on / position rows; this patch removes the floating-only
#     `when` from the appearance.dock parent and adds visibility +
#     background rows in its place. Patch 52's factory-reset rows are
#     the anchor for the refresh row. The sim applies 02/51/52 first.
#   * No other live patch touches DockModel.js, DockMovePreview.qml,
#     dock-glassy.lua, hexciri-refresh-dock, hexciri-dock,
#     hexciri-hyprland-window-minimize, hexciri-hyprland-workspace-
#     layout-toggle, hexciri-shell-config, hexciri-shell.lua,
#     PopupMenuRow.qml, the icon templates, or is_allowed_bin.
#
# This patch edits FORK_OUT/bin/hexciri-dock (visibility, background,
# defaults, sync-glass), FORK_OUT/bin/hexciri-hyprland-window-minimize
# (visibility-off gate), FORK_OUT/bin/hexciri-hyprland-workspace-layout-
# toggle (direct mode set), FORK_OUT/bin/hexciri-shell-config (symlink
# commit + fallback-bar NORMALIZE), FORK_OUT/config/shell.json
# (dock.background "auto"), FORK_OUT/default/hypr/apps/hexciri-shell.lua
# (dock-preview no-anim namespace), FORK_OUT/default/hexciri/hexciri-
# menu.jsonc (dock block rework + factory-reset.dock row),
# FORK_OUT/default/i18n/en/menu.json (dock keys + factory-reset.dock),
# FORK_OUT/default/i18n/en/shell.json (dock layout/position/visibility/
# background keys), FORK_OUT/shell/plugins/dock/Dock.qml (visibility,
# background/glassy/blurred, move props, webAppEntries, iconFor),
# FORK_OUT/shell/plugins/dock/DockModel.js (normalizeVisibility,
# nearestEdge, iconCandidates, webAppEntryId, orderKeepsPins),
# FORK_OUT/shell/plugins/dock/DockWindow.qml (auto shelf, visibility/
# present split, submenus, dock-move drag, edge clicks, tuck),
# FORK_OUT/shell/plugins/menu/MenuModel.js (GUARD_READERS only),
# FORK_OUT/shell/services/AppLibrary.qml (iconSource candidates),
# FORK_OUT/shell/shell.qml (effectiveBarConfig + findEntryLocation),
# FORK_OUT/shell/Ui/PopupMenuRow.qml (submenu support), and creates
# FORK_OUT/bin/hexciri-refresh-dock, FORK_OUT/default/hypr/toggles/
# dock-glassy.lua, FORK_OUT/shell/plugins/dock/DockMovePreview.qml,
# FORK_OUT/icons/arcade/application-x-executable.svg.tpl and
# FORK_OUT/icons/papercraft/application-x-executable.svg.tpl. It also
# edits INSTALLER_DIR/install.sh (refresh-dock in is_allowed_bin).
# Hunks are applied bottom-to-top per file, so no replacement disturbs
# a later anchor. Edits are written atomically (temp file in the same
# directory + rename, mode preserved; new files created with their final
# mode), like patch 112 does for install.sh and patch 118 does for its
# files. On a tree that already matches the upstream post-commit lines
# it is a no-op. A present file whose anchors drifted dies loud, so a
# real upstream drift fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/123-dock-rework.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-121/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream files (with the fork rename
# map applied, then patches 02, 03, 14, 16, 18, 20, 23, 24, 25, 26, 28,
# 43, 51, 52, 57, 58, 59, 82, 83, 117, 118, 120 applied first, as
# MANIFEST order requires), and checks the changed lines match the
# upstream post-commit (8b52200e) content for this cluster's hunks, a
# second run is a no-op, and a drifted tree dies nonzero. No QML
# toolchain on the VM, so byte-identity with the upstream post-commit
# lines is the check (same as patches 115/116/117/118/120).


set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "123-dock-rework.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "123-dock-rework.sh: $1" >&2; exit 1; }
CHANGED=0


# --- config/shell.json: default the dock background to "auto" (#21145) ---
# JSON edit, not a text anchor: patch 03 already rewrote this file
# once via json.dump, so its exact formatting is whatever 03 left.
step "Defaulting the shipped dock background to auto (upstream #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 config/shell.json edit failed"; }
import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/config/shell.json"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        cfg = json.load(f)
except FileNotFoundError:
    _die("%s not found in fork output" % target)
except ValueError as e:
    _die("%s does not parse: %s" % (target, e))

dock = cfg.get("dock")
if not isinstance(dock, dict):
    _die("config/shell.json has no dock object, live file drifted")
if dock.get("background") == "auto":
    print("config/shell.json already present, skipping")
    sys.exit(0)
if "background" in dock:
    _die("config/shell.json dock already has a background key, live file drifted")
# Insert after position, matching the upstream key order.
new_dock = {}
for k, v in dock.items():
    new_dock[k] = v
    if k == "position":
        new_dock["background"] = "auto"
if "background" not in new_dock:
    new_dock["background"] = "auto"
cfg["dock"] = new_dock
_atomic_write(target, json.dumps(cfg, indent=2) + "\n")
with open(target, encoding="utf-8") as f:
    after = json.load(f)
if after.get("dock", {}).get("background") != "auto":
    _die("config/shell.json dock background is not auto after edit")
# Patch 03 dock pins must survive the rewrite.
pins = ['io.github.lgse.Strata', 'spotify', 'brave-origin', 'dev.zed.Zed', 'kitty']
if after.get("dock", {}).get("pinned") != pins:
    _die("config/shell.json dock pins lost in the rewrite")
# Patch 120 bar background must survive the rewrite.
if after.get("bar", {}).get("background") != "none":
    _die("config/shell.json bar background lost in the rewrite")
print("patched: config/shell.json dock background is auto")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-dock ---
step "Rewriting hexciri-dock: visibility, background, defaults, sync-glass (upstream #20529, #20569, #20572, #20782, #20796, #21098, #21224, #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 bin/hexciri-dock edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-dock"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): # omarchy:summary=Configure the app dock
OLD_0 = r"""#!/bin/bash

# omarchy:summary=Configure the dock shown on floating workspaces
# omarchy:group=dock
# omarchy:subcommand=position [top|bottom|left|right] — Set the dock position, or print it when given none
# omarchy:subcommand=autohide [on|off|toggle] — Hide the dock until the pointer reaches its edge, or print the setting
# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
"""

NEW_0 = r"""#!/bin/bash

# omarchy:summary=Configure the app dock
# omarchy:group=dock
# omarchy:subcommand=position [top|bottom|left|right] — Set the dock position, or print it when given none
# omarchy:subcommand=visibility [always|first-app|hidden|off] — Keep the dock out always, until the workspace has a window, or only while the pointer is at its edge, or turn it off; prints the setting when given none
# omarchy:subcommand=background [auto|glassy|none] — Stand the dock's icons on a glassy shelf that blurs what is behind it: once the workspace has a window, always, or never; prints the setting when given none
# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): # omarchy:subcommand=defaults — Restore the default dock settings and pinned apps
OLD_1 = r"""# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
# omarchy:examples=hexciri dock position left | hexciri dock pin folio

set -euo pipefail
"""

NEW_1 = r"""# omarchy:subcommand=pinned [<desktop-id>...] — Set the pinned apps in dock order, or print them
# omarchy:subcommand=pin <desktop-id> — Keep an app in the dock
# omarchy:subcommand=unpin <desktop-id> — Remove an app from the dock
# omarchy:subcommand=defaults — Restore the default dock settings and pinned apps
# omarchy:examples=hexciri dock position left | hexciri dock visibility always | hexciri dock pin folio

set -euo pipefail
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): position [top|bottom|left|right]     Dock position; prints the current one
OLD_2 = r"""
  position [top|bottom|left|right]     Dock position; prints the current one
                                       when given none
  autohide [on|off|toggle]             Hide the dock until the pointer reaches
                                       its edge; prints on or off when given
                                       none
  pinned [<desktop-id>...]             Pinned desktop ids in dock order; prints
                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
"""

NEW_2 = r"""
  position [top|bottom|left|right]     Dock position; prints the current one
                                       when given none
  visibility [always|first-app|hidden|off]
                                       When the dock is out: always, until the
                                       workspace has a window, only while the
                                       pointer is at its edge, or never; prints
                                       the setting when given none
  background [auto|glassy|none]        Dock background: glassy stands the
                                       icons on a shelf that blurs what is
                                       behind the dock, none leaves them
                                       clear, and auto is clear until the
                                       workspace has a window; prints the
                                       setting when given none
  pinned [<desktop-id>...]             Pinned desktop ids in dock order; prints
                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): them one per line when given none
OLD_3 = r"""                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
  unpin <desktop-id>                   Remove an app from the dock
USAGE
}
"""

NEW_3 = r"""                                       them one per line when given none
  pin <desktop-id>                     Keep an app in the dock
  unpin <desktop-id>                   Remove an app from the dock
  defaults                             Restore the default dock settings and
                                       pinned apps
USAGE
}
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): echo "Dock position set to $position"
OLD_4 = r"""  echo "Dock position set to $position"
}

current_autohide() {
  jq -r 'if .dock.autohide == true then "on" else "off" end' "$(source_file)"
}

cmd_autohide() {
  if (( $# == 0 )); then
    current_autohide
    return
  fi
"""

NEW_4 = r"""  echo "Dock position set to $position"
}

# Minimized windows wait for the dock to bring them back, so with it turned off
# they return to the workspaces they left.
restore_minimized() {
  local address workspace
  while read -r address workspace; do
    hyprctl dispatch "hl.dsp.window.move({ workspace = \"$workspace\", follow = false, window = \"address:$address\" })" >/dev/null
  done < <(hyprctl clients -j 2>/dev/null | jq -r '.[]
    | select(.workspace.name == "special:minimized")
    | "\(.address) \(first((.tags // [])[] | select(test("^hexciri-minimized-from-[0-9]+$")) | sub("^hexciri-minimized-from-"; "")))"')
}

# A shell.json from before this setting said autohide, which hid the dock
# always; without either, the dock hides once its workspace has a window.
cmd_visibility() {
  if (( $# == 0 )); then
    jq -r '.dock.visibility // (if .dock.autohide == true then "hidden" else "first-app" end)' "$(source_file)"
    return
  fi
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): return
OLD_5 = r"""    return
  fi

  local value="$1"
  (( $# == 1 )) || fail "autohide takes a single value"
  if [[ $value == "toggle" ]]; then
    if [[ $(current_autohide) == "on" ]]; then
      value=off
    else
      value=on
    fi
  fi
  [[ $value =~ ^(on|off)$ ]] || fail "autohide must be on, off, or toggle"
  commit "$NORMALIZE | .dock.autohide = (\$value == \"on\")" --arg value "$value"
  echo "Dock auto-hide turned $value"
}

cmd_pinned() {
"""

NEW_5 = r"""    return
  fi

  local visibility="$1"
  (( $# == 1 )) || fail "visibility takes a single value"
  [[ $visibility =~ ^(always|first-app|hidden|off)$ ]] || fail "visibility must be always, first-app, hidden, or off"
  commit "$NORMALIZE | .dock.visibility = \$visibility | del(.dock.autohide)" --arg visibility "$visibility"
  [[ $visibility != "off" ]] || restore_minimized
  sync_glass
}

cmd_pinned() {
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): echo "Unpinned $id from the dock"
OLD_6 = r"""  echo "Unpinned $id from the dock"
}

command="${1:-}"
(( $# > 0 )) && shift
"""

NEW_6 = r"""  echo "Unpinned $id from the dock"
}

# Hyprland blurs behind the dock only while the dock-glassy toggle is on, so it
# follows a dock that is turned on and may show its shelf, reloading Hyprland
# only when it changes. The toggle sits where Hyprland reads it, under XDG_STATE_HOME, as the
# bar's does. A shell.json that can't be read changes nothing.
sync_glass() {
  local dir="${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/toggles/hypr"
  local flag="$dir/dock-glassy.lua"
  local background visibility

  background=$(cmd_background) && visibility=$(cmd_visibility) || return 1
  [[ -n $background && -n $visibility ]] || return 1
  if [[ $background != "none" && $visibility != "off" ]]; then
    [[ ! -f $flag ]] || return 0
    mkdir -p "$dir" && cp "$HEXCIRI_PATH/default/hypr/toggles/dock-glassy.lua" "$flag" || return 1
  else
    [[ -f $flag ]] || return 0
    rm -f "$flag" || return 1
  fi

  # The shell syncs as it starts, which an update does right after replacing
  # Hyprland's binary; that session picks the toggle up when it next reloads.
  HEXCIRI_RELOAD_SKIP_REPLACED=1 hexciri-restart-hyprctl
}

# The dock background is auto, glassy or none, and auto when never
# chosen. A shell.json from before it had one may say backdrop true or false
# instead, which is glassy or none, and setting a background drops it.
cmd_background() {
  if (( $# == 0 )); then
    jq -r '.dock.background // (if .dock.backdrop == false then "none" elif .dock.backdrop == true then "glassy" else "auto" end)' "$(source_file)"
    return
  fi

  local background="$1"
  (( $# == 1 )) || fail "background takes a single value"
  [[ $background =~ ^(auto|glassy|none)$ ]] || fail "background must be auto, glassy, or none"
  commit "$NORMALIZE | .dock.background = \$background | del(.dock.backdrop)" --arg background "$background"
  sync_glass
}

cmd_defaults() {
  (( $# == 0 )) || fail "defaults does not take arguments"
  commit "$NORMALIZE | .dock = \$defaults[0].dock" --slurpfile defaults "$DEFAULTS_FILE"
  sync_glass
}

command="${1:-}"
(( $# > 0 )) && shift
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): position) cmd_position "$@" ;;
OLD_7 = r"""
case "$command" in
  position) cmd_position "$@" ;;
  autohide) cmd_autohide "$@" ;;
  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
"""

NEW_7 = r"""
case "$command" in
  position) cmd_position "$@" ;;
  visibility) cmd_visibility "$@" ;;
  background) cmd_background "$@" ;;
  sync-glass) sync_glass || fail "could not change the blur behind the dock" ;;
  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): pinned) cmd_pinned "$@" ;;
OLD_8 = r"""  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
"""

NEW_8 = r"""  pinned) cmd_pinned "$@" ;;
  pin) cmd_pin "$@" ;;
  unpin) cmd_unpin "$@" ;;
  defaults) cmd_defaults "$@" ;;
  -h | --help | help) usage ;;
  *)
    usage >&2
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8)]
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
    _m = 'cmd_visibility() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'cmd_background() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'cmd_defaults() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-dock visibility/background/defaults/sync-glass")
else:
    print("bin/hexciri-dock already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-hyprland-window-minimize ---
step "Gating minimize on dock visibility off instead of floating only (upstream #20529, #20796)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 bin/hexciri-hyprland-window-minimize edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-window-minimize"

# hunk 1 (eb3bc1d86, e7f1cf6b8): # Without a dock there is nowhere to bring a window back from.
OLD_0 = r"""
[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1

# Only floating workspaces have the dock to bring a window back from.
[[ $(hexciri-hyprland-workspace-layout-current "$WORKSPACE") == "floating" ]] || exit 0

remember_minimized_from() {
  local address=$1 workspace=$2 clients tag
"""

NEW_0 = r"""
[[ -n $ADDRESS && $WORKSPACE =~ ^[0-9]+$ ]] || exit 1

# Without a dock there is nowhere to bring a window back from.
[[ $(hexciri-dock visibility) != "off" ]] || exit 0

remember_minimized_from() {
  local address=$1 workspace=$2 clients tag
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
    _m = '[[ $(hexciri-dock visibility) != "off" ]] || exit 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-hyprland-window-minimize visibility-off gate")
else:
    print("bin/hexciri-hyprland-window-minimize already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-hyprland-workspace-layout-toggle ---
step "Direct layout set in the workspace layout toggle (upstream #20529)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 bin/hexciri-hyprland-workspace-layout-toggle edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-workspace-layout-toggle"

# hunk 1 (eb3bc1d86): # omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating la
OLD_0 = r"""#!/bin/bash

# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts
# omarchy:args=[back]

# Layout changes replace one notification instead of stacking a new one for
# each press, so cycling through the layouts leaves a single, current one.
"""

NEW_0 = r"""#!/bin/bash

# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts, or set one
# omarchy:args=[back|dwindle|scrolling|floating]

# Layout changes replace one notification instead of stacking a new one for
# each press, so cycling through the layouts leaves a single, current one.
"""

# hunk 2 (eb3bc1d86): TARGET=${1:-next}
OLD_1 = r"""  fi
}

DIRECTION=${1:-next}
if [[ $DIRECTION != "next" && $DIRECTION != "back" ]]; then
  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back]" >&2
  exit 1
fi
"""

NEW_1 = r"""  fi
}

TARGET=${1:-next}
if [[ ! $TARGET =~ ^(next|back|dwindle|scrolling|floating)$ ]]; then
  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|scrolling|floating]" >&2
  exit 1
fi
"""

# hunk 3 (eb3bc1d86): if [[ $TARGET == "back" ]]; then
OLD_2 = r"""
CURRENT_MODE=$(hexciri-hyprland-workspace-layout-current)

if [[ $DIRECTION == "back" ]]; then
  case "$CURRENT_MODE" in
    dwindle) NEW_MODE=floating ;;
    floating) NEW_MODE=scrolling ;;
"""

NEW_2 = r"""
CURRENT_MODE=$(hexciri-hyprland-workspace-layout-current)

if [[ $TARGET == "back" ]]; then
  case "$CURRENT_MODE" in
    dwindle) NEW_MODE=floating ;;
    floating) NEW_MODE=scrolling ;;
"""

# hunk 4 (eb3bc1d86): floating) NEW_MODE=scrolling ;;
OLD_3 = r"""    floating) NEW_MODE=scrolling ;;
    *) NEW_MODE=dwindle ;;
  esac
else
  case "$CURRENT_MODE" in
    dwindle) NEW_MODE=scrolling ;;
    scrolling) NEW_MODE=floating ;;
"""

NEW_3 = r"""    floating) NEW_MODE=scrolling ;;
    *) NEW_MODE=dwindle ;;
  esac
elif [[ $TARGET == "next" ]]; then
  case "$CURRENT_MODE" in
    dwindle) NEW_MODE=scrolling ;;
    scrolling) NEW_MODE=floating ;;
"""

# hunk 5 (eb3bc1d86): scrolling) NEW_MODE=floating ;;
OLD_4 = r"""    scrolling) NEW_MODE=floating ;;
    *) NEW_MODE=dwindle ;;
  esac
fi

APPLY="o.workspace_mode({ workspace = \"$ACTIVE_WORKSPACE\", mode = \"$NEW_MODE\" })"
"""

NEW_4 = r"""    scrolling) NEW_MODE=floating ;;
    *) NEW_MODE=dwindle ;;
  esac
else
  NEW_MODE=$TARGET
fi

# A workspace asked for the layout it has is left alone.
if [[ $NEW_MODE == "$CURRENT_MODE" ]]; then
  exit 0
fi

APPLY="o.workspace_mode({ workspace = \"$ACTIVE_WORKSPACE\", mode = \"$NEW_MODE\" })"
"""

# hunk 6 (eb3bc1d86): notify_layout "$UNSAVED_MESSAGE"
OLD_5 = r"""  notify_layout "$UNSAVED_MESSAGE"
fi

# The bar shows the focused workspace's layout, and the dock shows on floating ones.
if (( APPLIED )); then
  hexciri-shell -q hexciri.workspaces refresh
  hexciri-shell -q hexciri.dock refresh
"""

NEW_5 = r"""  notify_layout "$UNSAVED_MESSAGE"
fi

# The bar shows the focused workspace's layout, and the dock follows it.
if (( APPLIED )); then
  hexciri-shell -q hexciri.workspaces refresh
  hexciri-shell -q hexciri.dock refresh
"""

# hunk 7 (eb3bc1d86): hexciri-shell -q hexciri.dock refresh
OLD_6 = r"""  hexciri-shell -q hexciri.dock refresh
fi

# A workspace starting to float sets up its titlebars as the mode applies. The
# titlebar plugin itself is only loaded while the config loads, so the first
# floating workspace of a session still needs a reload to bring it in.
if (( APPLIED )) && [[ $NEW_MODE == "floating" ]] && ! hyprctl plugin list -j 2>/dev/null | jq -e 'any(.[]?; .name == "hyprbars")' >/dev/null 2>&1; then
  hexciri-restart-hyprctl
fi
"""

NEW_6 = r"""  hexciri-shell -q hexciri.dock refresh
fi

# The titlebar plugin is loaded while the config loads, so a session whose config
# predates that, or that could not load it then, needs a reload to bring it in.
if (( APPLIED )) && [[ $NEW_MODE == "floating" ]] && ! hyprctl plugin list -j 2>/dev/null | jq -e 'any(.[]?; .name == "hyprbars")' >/dev/null 2>&1; then
  hexciri-restart-hyprctl
fi
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6)]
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
    _m = '# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts, or set one'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '# A workspace asked for the layout it has is left alone.'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-hyprland-workspace-layout-toggle direct mode set")
else:
    print("bin/hexciri-hyprland-workspace-layout-toggle already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-shell-config ---
step "Shell-config commit through symlinks and fallback-bar normalize (upstream #20981, #21203)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 bin/hexciri-shell-config edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-shell-config"

# hunk 1 (5b024bd9a, 917d859e9): # version=1, a plugins array, and, when it has a bar,
OLD_0 = r"""}

# jq pipeline that normalizes shell.json into a well-shaped object with
# version=1, bar.layout.{left,centerBegin,center,centerEnd,right} arrays, and
# plugins array. Every mutation pipes through this so downstream jq can assume
# structure.
NORMALIZE='
  def object_or_empty: if type == "object" then . else {} end;
  def array_or_empty: if type == "array" then . else [] end;
"""

NEW_0 = r"""}

# jq pipeline that normalizes shell.json into a well-shaped object with
# version=1, a plugins array, and, when it has a bar,
# bar.layout.{left,centerBegin,center,centerEnd,right} arrays. Every mutation
# pipes through this. A file without a bar keeps none, so the shell's fallback
# bar stays.
NORMALIZE='
  def object_or_empty: if type == "object" then . else {} end;
  def array_or_empty: if type == "array" then . else [] end;
"""

# hunk 2 (5b024bd9a, 917d859e9): def array_or_empty: if type == "array" then . else [] end;
OLD_1 = r"""  def array_or_empty: if type == "array" then . else [] end;
  object_or_empty
  | .version = 1
  | .bar = (.bar | object_or_empty)
  | .bar.layout = (.bar.layout | object_or_empty)
  | .bar.layout.left = (.bar.layout.left | array_or_empty)
  | .bar.layout.centerBegin = (.bar.layout.centerBegin | array_or_empty)
  | .bar.layout.center = (.bar.layout.center | array_or_empty)
  | .bar.layout.centerEnd = (.bar.layout.centerEnd | array_or_empty)
  | .bar.layout.right = (.bar.layout.right | array_or_empty)
  | .plugins = (.plugins | array_or_empty)
'
"""

NEW_1 = r"""  def array_or_empty: if type == "array" then . else [] end;
  object_or_empty
  | .version = 1
  | if (.bar | type) == "object" then
      .bar.layout = (.bar.layout | object_or_empty)
      | .bar.layout.left = (.bar.layout.left | array_or_empty)
      | .bar.layout.centerBegin = (.bar.layout.centerBegin | array_or_empty)
      | .bar.layout.center = (.bar.layout.center | array_or_empty)
      | .bar.layout.centerEnd = (.bar.layout.centerEnd | array_or_empty)
      | .bar.layout.right = (.bar.layout.right | array_or_empty)
    else
      del(.bar)
    end
  | .plugins = (.plugins | array_or_empty)
'
"""

# hunk 3 (5b024bd9a, 917d859e9): local program="$1" target
OLD_2 = r"""trap cleanup_shell_config_tmp EXIT

commit() {
  local program="$1"
  shift
  mkdir -p "$(dirname "$CONFIG_FILE")"
  _SHELL_CONFIG_TMP=$(mktemp)
  jq -S -e "$@" "$program" "$(source_file)" >"$_SHELL_CONFIG_TMP" || fail "could not update shell config"
  mv "$_SHELL_CONFIG_TMP" "$CONFIG_FILE"
  _SHELL_CONFIG_TMP=""
  refresh_shell_config
}
"""

NEW_2 = r"""trap cleanup_shell_config_tmp EXIT

commit() {
  local program="$1" target
  shift
  mkdir -p "$(dirname "$CONFIG_FILE")"
  # A shell.json linked from dotfiles is written where it points, so it stays a link,
  # unless the link is dangling or read-only, when it is replaced as before.
  target=$(readlink -f "$CONFIG_FILE" 2>/dev/null) || target=""
  [[ -n $target && -w $(dirname "$target") ]] || target="$CONFIG_FILE"
  _SHELL_CONFIG_TMP=$(mktemp "$target.XXXXXX")
  jq -S -e "$@" "$program" "$(source_file)" >"$_SHELL_CONFIG_TMP" || fail "could not update shell config"
  mv "$_SHELL_CONFIG_TMP" "$target"
  _SHELL_CONFIG_TMP=""
  refresh_shell_config
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2)]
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
    _m = '      del(.bar)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  target=$(readlink -f "$CONFIG_FILE" 2>/dev/null) || target=""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-shell-config symlink commit + fallback-bar normalize")
else:
    print("bin/hexciri-shell-config already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/hypr/apps/hexciri-shell.lua ---
step "Dock-preview namespace in the shell no-anim layer rule (upstream #20529)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 default/hypr/apps/hexciri-shell.lua edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/apps/hexciri-shell.lua"

# hunk 1 (eb3bc1d86): hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-
OLD_0 = r"""-- animations. Overlays open as soon as their scale is ready, without a
-- compositor fade or slide. Panels keep their own QML opacity transition
-- for normal open/close, and skip it for panel handoff.
hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-apps)$" }, no_anim = true, animation = "none" })

-- A boot intro hands the desktop between OWE's video layer and the shell's
-- background layer. The media fades itself, so a compositor fade on either
"""

NEW_0 = r"""-- animations. Overlays open as soon as their scale is ready, without a
-- compositor fade or slide. Panels keep their own QML opacity transition
-- for normal open/close, and skip it for panel handoff.
hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-preview|hexciri-dock-apps)$" }, no_anim = true, animation = "none" })

-- A boot intro hands the desktop between OWE's video layer and the shell's
-- background layer. The media fades itself, so a compositor fade on either
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
    _m = 'hexciri-dock-preview'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-shell.lua dock-preview namespace")
else:
    print("default/hypr/apps/hexciri-shell.lua already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/hexciri/hexciri-menu.jsonc ---
step "Dock block rework in the menu: visibility + background rows, refresh row (upstream #20529, #20572, #20782, #20796, #21098, #21224, #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 default/hexciri/hexciri-menu.jsonc edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hexciri/hexciri-menu.jsonc"

# hunk 1 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-s
OLD_0 = r"""  "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-screensaver text"},
  "appearance.branding.screensaver.image": {"icon":"","label":"Set From Image","action":"hexciri-branding-screensaver image"},
  "appearance.branding.screensaver.default": {"icon":"","label":"Restore Default","action":"hexciri-branding-screensaver reset"},
  "appearance.dock": {"icon":"󱂩","label":"Dock","when":"[[ $(hexciri-hyprland-workspace-layout-current) == \"floating\" ]]"},
  "appearance.workspace-layout": {"icon":"󱂬","label":"Workspace Layout","title":"Default Workspace Layout"},
  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"dwindle\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},
  "appearance.workspace-layout.scrolling": {"icon":"󰝥","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"scrolling\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},
"""

NEW_0 = r"""  "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-screensaver text"},
  "appearance.branding.screensaver.image": {"icon":"","label":"Set From Image","action":"hexciri-branding-screensaver image"},
  "appearance.branding.screensaver.default": {"icon":"","label":"Restore Default","action":"hexciri-branding-screensaver reset"},
  "appearance.dock": {"icon":"󱂩","label":"Dock"},
  "appearance.dock.visibility": {"icon":"󰈈","label":"Dock Visibility"},
  "appearance.dock.visibility.always": {"icon":"󰈈","label":"Show Dock","checked":"[[ $(hexciri-dock visibility) == \"always\" ]]","action":"hexciri-dock visibility always"},
  "appearance.dock.visibility.first-app": {"icon":"󰖯","label":"Hide Dock on App","checked":"[[ $(hexciri-dock visibility) == \"first-app\" ]]","action":"hexciri-dock visibility first-app"},
  "appearance.dock.visibility.hidden": {"icon":"󰈉","label":"Hide Dock","checked":"[[ $(hexciri-dock visibility) == \"hidden\" ]]","action":"hexciri-dock visibility hidden"},
  "appearance.dock.visibility.off": {"icon":"󰅖","label":"Disable Dock","checked":"[[ $(hexciri-dock visibility) == \"off\" ]]","action":"hexciri-dock visibility off"},
  "appearance.dock.background": {"icon":"󰂵","label":"Dock Background"},
  "appearance.dock.background.auto": {"icon":"󰁨","label":"Auto Dock","checked":"[[ $(hexciri-dock background) == \"auto\" ]]","action":"hexciri-dock background auto"},
  "appearance.dock.background.glassy": {"icon":"󰂵","label":"Glassy Dock","checked":"[[ $(hexciri-dock background) == \"glassy\" ]]","action":"hexciri-dock background glassy"},
  "appearance.dock.background.clear": {"icon":"󰝣","label":"Clear Dock","checked":"[[ $(hexciri-dock background) == \"none\" ]]","action":"hexciri-dock background none"},
  "appearance.workspace-layout": {"icon":"󱂬","label":"Workspace Layout","title":"Default Workspace Layout"},
  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"dwindle\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},
  "appearance.workspace-layout.scrolling": {"icon":"󰝥","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"scrolling\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},
"""

# hunk 2 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-f
OLD_1 = r"""  "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprsunset"},
  "setup.config.factory-reset.tmux": {"icon":"","label":"Tmux","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-tmux"},
  "setup.config.factory-reset.shell": {"icon":"󰍜","label":"Shell","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-shell"},
  "setup.config.factory-reset.all": {"icon":"","label":"All configs","action":"hexciri-launch-floating-terminal-with-presentation hexciri-reinstall-configs"},
  "setup.keyboard": {"icon":"","label":"Keyboard"},
  "setup.keyboard.keybindings": {"icon":"","label":"Keybindings","when":"[[ -f ~/.config/hypr/bindings.lua ]]","action":"hexciri-launch-editor \"$HOME/.config/hypr/bindings.lua\""},
"""

NEW_1 = r"""  "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprsunset"},
  "setup.config.factory-reset.tmux": {"icon":"","label":"Tmux","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-tmux"},
  "setup.config.factory-reset.shell": {"icon":"󰍜","label":"Shell","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-shell"},
  "setup.config.factory-reset.dock": {"icon":"󱂩","label":"Dock","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-dock"},
  "setup.config.factory-reset.all": {"icon":"","label":"All configs","action":"hexciri-launch-floating-terminal-with-presentation hexciri-reinstall-configs"},
  "setup.keyboard": {"icon":"","label":"Keyboard"},
  "setup.keyboard.keybindings": {"icon":"","label":"Keybindings","when":"[[ -f ~/.config/hypr/bindings.lua ]]","action":"hexciri-launch-editor \"$HOME/.config/hypr/bindings.lua\""},
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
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
    _m = '"appearance.dock.visibility.always"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"setup.config.factory-reset.dock"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-menu.jsonc dock block + factory-reset.dock row")
else:
    print("default/hexciri/hexciri-menu.jsonc already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/i18n/en/menu.json ---
step "Dock keys in menu i18n (upstream #20529, #20572, #20782, #20796, #21098, #21224, #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 default/i18n/en/menu.json edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/menu.json"

# hunk 1 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "appearance.dock": {
OLD_0 = r"""  "appearance.dock": {
    "label": "Dock"
  },
  "appearance.dock.autohide": {
    "label": "Auto-hide Dock"
  },
  "appearance.dock.always-on": {
    "label": "Always-on Dock"
  },
  "appearance.dock.position": {
    "label": "Dock Position"
  },
  "appearance.dock.position.top": {
    "label": "Top Dock"
"""

NEW_0 = r"""  "appearance.dock": {
    "label": "Dock"
  },
  "appearance.dock.position": {
    "label": "Dock Position"
  },
  "appearance.dock.visibility": {
    "label": "Dock Visibility"
  },
  "appearance.dock.visibility.always": {
    "label": "Show Dock"
  },
  "appearance.dock.visibility.first-app": {
    "label": "Hide Dock on App"
  },
  "appearance.dock.visibility.hidden": {
    "label": "Hide Dock"
  },
  "appearance.dock.visibility.off": {
    "label": "Disable Dock"
  },
  "appearance.dock.background": {
    "label": "Dock Background"
  },
  "appearance.dock.background.auto": {
    "label": "Auto Dock"
  },
  "appearance.dock.background.clear": {
    "label": "Clear Dock"
  },
  "appearance.dock.background.glassy": {
    "label": "Glassy Dock"
  },
  "appearance.dock.position.top": {
    "label": "Top Dock"
"""

# hunk 2 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "update.config.shell": {
OLD_1 = r"""  "update.config.shell": {
    "label": "Shell"
  },
  "update.hardware.audio": {
    "label": "Audio"
  },
"""

NEW_1 = r"""  "update.config.shell": {
    "label": "Shell"
  },
  "setup.config.factory-reset.dock": {
    "label": "Dock"
  },
  "update.hardware.audio": {
    "label": "Audio"
  },
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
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
    _m = '"appearance.dock.background.auto": {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"setup.config.factory-reset.dock": {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: menu.json dock keys")
else:
    print("default/i18n/en/menu.json already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/i18n/en/shell.json ---
step "Dock layout/position/visibility/background keys in shell i18n (upstream #20529, #20572, #21098, #21224, #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 default/i18n/en/shell.json edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"

# hunk 1 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "diskSpeedtest.failed": "Disk speed test failed",
OLD_0 = r"""  "diskSpeedtest.failed": "Disk speed test failed",
  "diskSpeedtest.read": "READ",
  "diskSpeedtest.write": "WRITE",
  "dock.autoHide": "Auto-hide",
  "dock.keepInDock": "Keep in Dock",
  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
"""

NEW_0 = r"""  "diskSpeedtest.failed": "Disk speed test failed",
  "diskSpeedtest.read": "READ",
  "diskSpeedtest.write": "WRITE",
  "dock.keepInDock": "Keep in Dock",
  "dock.layout": "Layout",
  "dock.layoutFloating": "Floating",
  "dock.layoutScrolling": "Scrolling",
  "dock.layoutTiling": "Tiling",
  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
"""

# hunk 2 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "dock.newWindow": "New Window",
OLD_1 = r"""  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
  "dock.positionBottom": "Bottom",
  "dock.positionLeft": "Left",
  "dock.positionRight": "Right",
"""

NEW_1 = r"""  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
  "dock.position": "Position",
  "dock.positionBottom": "Bottom",
  "dock.positionLeft": "Left",
  "dock.positionRight": "Right",
"""

# hunk 3 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "dock.removeFromDock": "Remove from Dock",
OLD_2 = r"""  "dock.removeFromDock": "Remove from Dock",
  "dock.searchApps": "Search apps…",
  "dock.uninstall": "Uninstall",
  "dropbox.commandFailed": "Dropbox command failed",
  "dropbox.daysAgo": "%1d ago",
  "dropbox.hoursAgo": "%1h ago",
"""

NEW_2 = r"""  "dock.removeFromDock": "Remove from Dock",
  "dock.searchApps": "Search apps…",
  "dock.uninstall": "Uninstall",
  "dock.visibility": "Visibility",
  "dock.visibilityAlways": "Always on",
  "dock.visibilityFirstApp": "First app hides",
  "dock.visibilityHidden": "Always hidden",
  "dropbox.commandFailed": "Dropbox command failed",
  "dropbox.daysAgo": "%1d ago",
  "dropbox.hoursAgo": "%1h ago",
"""

# hunk 4 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "wifiqr.generating": "Generating QR code…",
OLD_3 = r"""  "wifiqr.generating": "Generating QR code…",
  "wifiqr.passwordFailed": "Could not read the Wi-Fi password",
  "wifiqr.scanToJoin": "Scan to join this network",
  "wifiqr.showPassword": "Show password"
}
"""

NEW_3 = r"""  "wifiqr.generating": "Generating QR code…",
  "wifiqr.passwordFailed": "Could not read the Wi-Fi password",
  "wifiqr.scanToJoin": "Scan to join this network",
  "wifiqr.showPassword": "Show password",
  "dock.background": "Background",
  "dock.backgroundAuto": "Auto",
  "dock.backgroundClear": "Clear",
  "dock.backgroundGlassy": "Glassy"
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3)]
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
    _m = '"dock.visibilityAlways": "Always on",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"dock.backgroundGlassy": "Glassy"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.json dock keys")
else:
    print("default/i18n/en/shell.json already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/dock/Dock.qml ---
step "Dock visibility, background, move props, webapp entries (upstream #20529, #20569, #20572, #20751, #20759, #20761, #20782, #20796, #21098, #21224, #21145)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/plugins/dock/Dock.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/Dock.qml"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): // An app dock: pinned apps, running apps, and a grid of every app. A floating
OLD_0 = r"""import qs.Commons
import "DockModel.js" as DockModel

// An app dock that shows on floating workspaces. A floating workspace has no
// tiles to hand the apps out, so the dock gives back a place to find them:
// pinned apps, running apps, and a grid of every app.
Item {
  id: root
"""

NEW_0 = r"""import qs.Commons
import "DockModel.js" as DockModel

// An app dock: pinned apps, running apps, and a grid of every app. A floating
// workspace has no tiles to hand the apps out, so the dock is a place to find
// them there. Tiled workspaces get it too, unless turned off. It stays out
// on an empty workspace and hides once there is a window, and it is where
// minimized windows wait.
Item {
  id: root
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock 
OLD_1 = r"""  readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock ? shell.defaultsConfig.dock : ({})
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property bool autohide: dockConfig.autohide === true

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
"""

NEW_1 = r"""  readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock ? shell.defaultsConfig.dock : ({})
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property string visibility: DockModel.normalizeVisibility(dockConfig.visibility, dockConfig.autohide)
  // Auto unless set to glassy or none, or turned on or off as the
  // backdrop it used to be.
  readonly property string background: dockConfig.background || (dockConfig.backdrop === false ? "none" : dockConfig.backdrop === true ? "glassy" : "auto")
  // Hyprland blurs behind the dock only while its toggle follows a dock that is
  // turned on and may show its shelf, so whatever wrote shell.json, the shell
  // brings it along, from its first start onwards.
  readonly property bool blurred: background !== "none" && visibility !== "off"
  onBlurredChanged: Util.execDetached("hexciri-dock sync-glass")

  // A dock being dragged by its apps button: the screen it is on, the edge it
  // would land on, and its size, for the outline that previews the move.
  property var moveScreen: null
  property string moveEdge: ""
  property real moveLength: 0
  property real moveThickness: 0

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): property var order: []
OLD_2 = r"""  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  property var pendingPins: null
  onDockConfigChanged: pendingPins = null

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
"""

NEW_2 = r"""  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  // Pins saved from outside the dock in another order, such as a reset to the
  // defaults, take over from the session's order.
  property var pendingPins: null
  onDockConfigChanged: {
    if (!pendingPins && !DockModel.orderKeepsPins(order, DockModel.pinnedIds(dockConfig, defaultDockConfig))) order = []
    pendingPins = null
  }

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): return out
OLD_3 = r"""    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
"""

NEW_3 = r"""    return out
  }

  // Entries that name a web app's window, which can claim that app's other
  // windows.
  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (String(entry.startupClass || "").indexOf("chrome-") === 0)
        out.push({ id: entry.id, startupClass: entry.startupClass })
    }
    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): function entryForAppId(appId) {
OLD_4 = r"""  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries)
    return id ? DesktopEntries.byId(id) : null
  }
"""

NEW_4 = r"""  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries) || DockModel.webAppEntryId(appId, root.webAppEntries)
    return id ? DesktopEntries.byId(id) : null
  }
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): var toplevels = Hyprland.toplevels.values
OLD_5 = r"""    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId || toplevel.parent) continue
      var entry = root.entryForAppId(toplevel.appId)
      var workspace = toplevels[i].workspace
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
"""

NEW_5 = r"""    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId) continue
      var workspace = toplevels[i].workspace
      var minimized = !!workspace && DockModel.isMinimizedWorkspace(workspace.name)
      // A dialog belongs to its parent's window and has no place of its own,
      // unless it is minimized: the dock is then the only way back to it.
      if (toplevel.parent && !minimized) continue
      var entry = root.entryForAppId(toplevel.appId)
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
OLD_6 = r"""        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: !!workspace && DockModel.isMinimizedWorkspace(workspace.name),
        address: toplevels[i].address,
        toplevel: toplevel
      })
"""

NEW_6 = r"""        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: minimized,
        address: toplevels[i].address,
        toplevel: toplevel
      })
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): function iconFor(item) {
OLD_7 = r"""
  function iconFor(item) {
    var entry = entryFor(item)
    var icon = entry && entry.icon ? entry.icon : (item ? item.key : "")
    return root.appLibrary ? root.appLibrary.iconSource(icon) : Quickshell.iconPath(icon, true)
  }

  function launch(item) {
"""

NEW_7 = r"""
  function iconFor(item) {
    var entry = entryFor(item)
    var candidates = DockModel.iconCandidates(entry ? entry.icon : "", item ? item.key : "")
    if (root.appLibrary) return root.appLibrary.iconSource(candidates)
    for (var i = 0; i < candidates.length; i++) {
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function launch(item) {
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): }
OLD_8 = r"""  }

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the clicked dock's workspace.
  function bringForward(window) {
    if (!window) return
    var address = String(window.address || "").trim()
"""

NEW_8 = r"""  }

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the workspace in front of the user.
  function bringForward(window) {
    if (!window) return
    var address = String(window.address || "").trim()
"""

# hunk 10 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): Component.onCompleted: {
OLD_9 = r"""  Component.onCompleted: {
    refresh()
    syncItemModel()
  }

  Process {
"""

NEW_9 = r"""  Component.onCompleted: {
    refresh()
    syncItemModel()
    Util.execDetached("hexciri-dock sync-glass")
  }

  Process {
"""

# hunk 11 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): }
OLD_10 = r"""    }
  }

  AppGrid {
    id: appGrid
    appLibrary: root.appLibrary
"""

NEW_10 = r"""    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DockMovePreview {
        required property var modelData

        screen: modelData
        showOn: modelData
        dock: root
      }
    }
  }

  AppGrid {
    id: appGrid
    appLibrary: root.appLibrary
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10)]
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
    _m = '  readonly property string visibility: DockModel.normalizeVisibility(dockConfig.visibility, dockConfig.autohide)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  readonly property string background: dockConfig.background || (dockConfig.backdrop === false ? "none" : dockConfig.backdrop === true ? "glassy" : "auto")'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  onBlurredChanged: Util.execDetached("hexciri-dock sync-glass")'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: Dock.qml visibility/background/move/webapps")
else:
    print("shell/plugins/dock/Dock.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/dock/DockModel.js ---
step "Dock model: visibility normalize, edge, icon candidates, webapp ids, pin order (upstream #20529, #20569, #20572, #20751, #20761, #20782)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/plugins/dock/DockModel.js edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/DockModel.js"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): var position = String(value || "").trim().toLowerCase()
OLD_0 = r"""function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

function isVertical(position) {
"""

NEW_0 = r"""function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

// When the dock is out: always, until the workspace has a window, only while
// the pointer is at its edge, or never. A config from before this setting said
// autohide instead, which hid it always.
var VISIBILITIES = ["always", "first-app", "hidden", "off"]

function normalizeVisibility(value, autohide) {
  var visibility = String(value || "").trim().toLowerCase()
  if (VISIBILITIES.indexOf(visibility) >= 0) return visibility
  return autohide === true ? "hidden" : "first-app"
}

// The screen edge a point is closest to, for the dock dragged by its apps
// button. The bar's edge is left out: the dock would sit on top of the bar.
function nearestEdge(x, y, width, height, excluded) {
  var distances = { left: x, right: width - x, top: y, bottom: height - y }
  var best = ""
  for (var i = 0; i < POSITIONS.length; i++) {
    var edge = POSITIONS[i]
    if (edge === excluded) continue
    if (!best || distances[edge] < distances[best]) best = edge
  }
  return best
}

function isVertical(position) {
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j]
OLD_1 = r"""    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// The launcher's Terminal and Browser open the default terminal and browser,
"""

NEW_1 = r"""    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// A web app's window is named after the address it opened at, and its launcher
// names only the window the app starts at. One opened further into the app,
// such as HEY's compose window from an email link or a Zoom meeting, is no
// entry's class, so the entry whose own window is on the same host claims it.
// Entries are { id, startupClass }.
function webAppEntryId(appId, entries) {
  var id = String(appId || "")
  var end = id.indexOf("__")
  if (id.indexOf("chrome-") !== 0 || end <= "chrome-".length) return ""
  var host = id.slice(0, end + 2)
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].startupClass || "").indexOf(host) === 0) return list[i].id
  }
  return ""
}

// Icon names to try for a dock slot in order, matching the titlebars plugin:
// the claiming entry's icon if it has one, else the window's app id, and for
// unclaimed Hexciri windows (org.hexciri.<name> or Hexciri) the suffix and
// then Hexciri's own icon.
function iconCandidates(entryIcon, key) {
  var icon = String(entryIcon || "").trim()
  if (icon) return [icon]
  var id = String(key || "").trim()
  if (!id) return []
  var names = [id]
  if (id.indexOf("org.hexciri.") === 0) {
    var suffix = id.slice("org.hexciri.".length)
    if (suffix && suffix !== "hexciri") names.push(suffix)
    names.push("hexciri")
  } else if (id.toLowerCase() === "hexciri" && id !== "hexciri") {
    names.push("hexciri")
  }
  return names
}

// The launcher's Terminal and Browser open the default terminal and browser,
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): if (!placed[items[k].key]) result.push(items[k])
OLD_2 = r"""    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// The order with key moved to index, counted once key has left its old slot.
"""

NEW_2 = r"""    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// Whether the session order still shows the pins in the order they are saved
// in. Pins set from outside the dock, such as a reset to the defaults, can
// disagree with it.
function orderKeepsPins(order, pins) {
  var items = (pins || []).map(function(key) { return { key: key } })
  var shown = orderItems(items, order)
  for (var i = 0; i < shown.length; i++) {
    if (shown[i].key !== pins[i]) return false
  }
  return true
}

// The order with key moved to index, counted once key has left its old slot.
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): module.exports = {
OLD_3 = r"""if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    isVertical: isVertical,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
"""

NEW_3 = r"""if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    normalizeVisibility: normalizeVisibility,
    isVertical: isVertical,
    nearestEdge: nearestEdge,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): isDockWindow: isDockWindow,
OLD_4 = r"""    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
"""

NEW_4 = r"""    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    webAppEntryId: webAppEntryId,
    iconCandidates: iconCandidates,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): standInKey: standInKey,
OLD_5 = r"""    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
"""

NEW_5 = r"""    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderKeepsPins: orderKeepsPins,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5)]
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
    _m = 'function normalizeVisibility(value, autohide) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'function orderKeepsPins(order, pins) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'function iconCandidates(entryIcon, key) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: DockModel.js normalizeVisibility/iconCandidates/orderKeepsPins")
else:
    print("shell/plugins/dock/DockModel.js already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/dock/DockWindow.qml ---
step "Dock window: auto shelf, visibility/present split, submenus, move drag, edge clicks, tuck (upstream #20529, #20569, #20572, #20759, #20765, #20779, #20796, #20889, #21098, #21224, #21145, #21346)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/plugins/dock/DockWindow.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/DockWindow.qml"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // One screen's dock. Mapped only while this screen is on a workspace that has
OLD_0 = r"""import qs.Ui
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a floating workspace
// so tiled workspaces do not hold a live layer surface and dmabuf swapchain.
PanelWindow {
  id: window
  visible: window.shown
  // Right-to-left languages read this window mirrored.
  Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }
"""

NEW_0 = r"""import qs.Ui
import "DockModel.js" as DockModel

// One screen's dock. Mapped only while this screen is on a workspace that has
// one, so a session with the tiled dock turned off holds no live layer surface
// and dmabuf swapchain on its tiled workspaces. Under a fullscreen window it
// stays mapped and as it was, since the compositor keeps it out of sight:
// mapping it again would bring the dock in several frames late on the way
// back to a workspace that shows it.
PanelWindow {
  id: window
  visible: window.present
  // Right-to-left languages read this window mirrored.
  Binding { target: window.contentItem; property: "LayoutMirroring.enabled"; value: Commons.I18n.rightToLeft }
  Binding { target: window.contentItem; property: "LayoutMirroring.childrenInherit"; value: true }
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): readonly property int workspaceId: workspace ? workspace.id : -1
OLD_1 = r"""  readonly property int workspaceId: workspace ? workspace.id : -1
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
"""

NEW_1 = r"""  readonly property int workspaceId: workspace ? workspace.id : -1
  // The most fullscreen window on the workspace, as Hyprland counts it: 1 is
  // maximized, and 2 or 3 fullscreen.
  readonly property int fullscreenMode: currentFullscreenMode()

  function currentFullscreenMode() {
    var mode = 0
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_2 = r"""    }
    return mode
  }
  readonly property bool shown: !!dock && dock.isFloating(workspaceId) && fullscreenMode < 2
  // With auto-hide on, the dock waits off screen until the pointer reaches its
  // edge, and stays while the pointer, a menu, or a drag still needs it. A
  // maximized window hides the dock the same way, so it can still be called up.
  readonly property bool autohide: !!dock && (dock.autohide || fullscreenMode === 1)
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked

  readonly property int gap: Style.spacing.xs
"""

NEW_2 = r"""    }
    return mode
  }

  // Whether a fullscreen window is over the dock, worked out afresh: asked in
  // the middle of a switch of workspace, the properties above may not have
  // caught up with it yet.
  function covered() {
    return currentFullscreenMode() >= 2
  }
  readonly property bool floating: !!dock && dock.isFloating(workspaceId)
  // Whether the workspace has a window on it. One minimized to the dock waits
  // on a workspace of its own, so it does not count.
  readonly property bool occupied: {
    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      if (toplevels[i].workspace && toplevels[i].workspace.id === workspaceId) return true
    }
    return false
  }
  // An auto dock is glassy once its workspace has a window, and clear on
  // the wallpaper of an empty one.
  readonly property bool glassy: !!dock && (dock.background === "glassy" || (dock.background === "auto" && occupied))
  readonly property bool present: !!dock && dock.visibility !== "off" && (floating || !!workspace)
  readonly property bool shown: present && fullscreenMode < 2
  // A hidden dock waits off screen until the pointer reaches its edge, and
  // stays while the pointer, a menu, or a drag still needs it. As it comes, the
  // dock stays out on an empty workspace, where it is the way to start
  // something, and hides once the workspace has a window. It can also be set to
  // stay out always or to hide always. A maximized window hides it either way,
  // so it can still be called up.
  readonly property bool autohide: !!dock && (dock.visibility === "hidden" || fullscreenMode === 1 || (dock.visibility === "first-app" && occupied))
  property bool revealed: false
  readonly property bool menuOpen: menuItem !== null || settingsMenu
  readonly property bool tucked: autohide && !(revealed || menuOpen || dragging || movingDock || holdOpen || insertIndex >= 0)
  readonly property bool contentShown: shown && !tucked

  readonly property int gap: Style.spacing.xs
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): readonly property int gap: Style.spacing.xs
OLD_3 = r"""
  readonly property int gap: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Each app has a square slot with its icon in the middle, and the slots run
  // straight to the edge of the dock.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Room inward of the dock for its menus: the tallest, the apps button's,
"""

NEW_3 = r"""
  readonly property int gap: Style.spacing.xs
  readonly property int iconSize: Math.round(36 * Style.fontScale)
  // Each slot includes the gap at the screen edge. These offsets keep the
  // icons and shelf inset when the extra space comes before them.
  readonly property int iconInset: Style.spacing.md
  readonly property int slotSize: iconSize + iconInset * 2
  readonly property int leftInset: position === "left" ? gap : 0
  readonly property int topInset: position === "top" ? gap : 0
  // An app that is starting pulses down to this.
  readonly property real pulseOpacity: 0.7
  // Room inward of the dock for its menus: the tallest, the apps button's,
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Room inward of the dock for its menus: the tallest, the apps button's,
OLD_4 = r"""  // Room inward of the dock for its menus: the tallest, the apps button's,
  // has five rows.
  readonly property int popupRoom: Style.spacing.popupRowHeight * 5 + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap * 2
  // Icons pop away from the screen edge.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
"""

NEW_4 = r"""  // Room inward of the dock for its menus: the tallest, the apps button's,
  // has five rows.
  readonly property int popupRoom: Style.spacing.popupRowHeight * 5 + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap * 2
  // A submenu opens beside the menu, which a vertical dock needs the width for.
  // It is as wide as the widest choice any of the submenus holds, so none is
  // clipped by the window, and the window does not resize as one opens.
  readonly property int submenuRoom: Math.max(Style.space(140), Math.ceil(submenu.widestOf(false))) + Style.spacing.sm * 2 + Style.normalBorderWidth * 2 + gap
  // Icons pop away from the screen edge.
  readonly property int popOrigin: position === "top" ? Item.Top
    : position === "left" ? Item.Left
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): property point dropPoint
OLD_5 = r"""  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: against its edge, clear of the space
"""

NEW_5 = r"""  property point dropPoint
  // Where an app dragged in from the app grid would land, or -1.
  property int insertIndex: -1
  // The apps button dragged toward another screen edge moves the dock there,
  // to any edge but the bar's.
  property bool movingDock: false
  // A dock that has just moved stays out a moment, auto-hide or not, so it is
  // seen to have arrived rather than vanishing as it lands.
  property bool holdOpen: false

  function holdOpenBriefly() {
    window.holdOpen = true
    holdTimer.restart()
  }

  // A move asked for here: by the drag or the Position menu. The saved
  // position lands a moment later, so the dock is held open from the request
  // and again from its arrival. A position that arrives unasked, as the saved
  // one does at startup, holds nothing open.
  property bool moveRequested: false

  function moveTo(edge) {
    window.moveRequested = true
    window.holdOpenBriefly()
    Util.execDetached("hexciri-dock position " + edge)
  }

  onPositionChanged: {
    if (!window.moveRequested) return
    window.moveRequested = false
    window.holdOpenBriefly()
  }

  Timer {
    id: holdTimer
    interval: 1000
    onTriggered: {
      window.holdOpen = false
      if (window.autohide) hideTimer.restart()
    }
  }

  // The edge the pointer is nearest while the dock is dragged, shown by the
  // outline that previews the move.
  function trackMove(point) {
    if (!window.dock) return
    window.dock.moveScreen = window.screen
    window.dock.moveLength = window.vertical ? body.height : body.width
    window.dock.moveThickness = window.slotSize
    window.dock.moveEdge = DockModel.nearestEdge(point.x, point.y, window.screen.width, window.screen.height, window.barEdge)
  }

  function endMove() {
    window.movingDock = false
    if (!window.dock) return
    window.dock.moveEdge = ""
    window.dock.moveScreen = null
  }
  // The bar's edge, which the dock keeps off. A hidden bar holds none.
  readonly property string barEdge: dock && dock.shell && dock.shell.bar && !dock.shell.bar.barHidden ? String(dock.shell.bar.position || "top") : ""

  // Where this window sits on its screen, which a point from the app grid's
  // fullscreen surface is given in: against its edge, clear of the space
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): if (window.autohide) hideTimer.restart()
OLD_6 = r"""    if (window.autohide) hideTimer.restart()
  }

  // The slot a point along the dock falls before, counting from the first app.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
"""

NEW_6 = r"""    if (window.autohide) hideTimer.restart()
  }

  // The slot a point along the dock falls before, counting from the first app,
  // which comes after the apps button.
  function slotIndexAt(point) {
    var along = window.vertical ? point.y : point.x
    var first = window.slotSize
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_7 = r"""  }
  property var menuItem: null
  property Item menuSlot: null
  // The apps button's menu: where the dock sits and whether it hides.
  property bool settingsMenu: false

  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)
  onShownChanged: {
"""

NEW_7 = r"""  }
  property var menuItem: null
  property Item menuSlot: null
  // The apps button's menu: where the dock sits, the layout, and when the dock
  // is out. Each opens its choices in a submenu beside it, on hover as a menu
  // bar's do, or on a click.
  property bool settingsMenu: false
  property string openSubmenu: ""
  // Whether the submenu opens on the near side of the menu, for the rows'
  // marks to point that way.
  readonly property bool submenuBefore: submenu.x < menu.x

  onWorkspaceIdChanged: if (dock) dock.readMode(workspaceId)
  onShownChanged: {
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): onShownChanged: {
OLD_8 = r"""  onShownChanged: {
    if (shown) return
    closeMenu()
    window.revealed = false
  }
  Component.onCompleted: if (dock) dock.readMode(workspaceId)
"""

NEW_8 = r"""  onShownChanged: {
    if (shown) return
    closeMenu()
    endMove()
    window.revealed = false
  }
  Component.onCompleted: if (dock) dock.readMode(workspaceId)
"""

# hunk 10 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): function openSettingsMenu(slot) {
OLD_9 = r"""
  function openSettingsMenu(slot) {
    window.menuItem = null
    window.settingsMenu = true
    window.menuSlot = slot
  }

  function settleShifts() {
"""

NEW_9 = r"""
  function openSettingsMenu(slot) {
    window.menuItem = null
    window.openSubmenu = ""
    window.settingsMenu = true
    window.menuSlot = slot
  }

  // The layout picked here goes to the workspace the dock is on and becomes
  // the default every workspace uses, as under Appearance > Workspace Layout.
  // Other workspaces with windows on them keep the layout they have. The
  // layout commands act on the focused workspace, so a choice on another
  // screen's dock focuses that screen first. The default is saved only when
  // it changes, as saving it reloads Hyprland, and not at all for a workspace
  // that cannot take a layout, such as a named one.
  function setLayout(mode) {
    var command = "hexciri-hyprland-workspace-layout-toggle " + mode
      + " && if [[ $(hexciri-hyprland-workspace-layout-default) != \"" + mode + "\" ]]; then hexciri-hyprland-workspace-layout-default " + mode + "; fi"
    if (window.monitor && !window.monitor.focused)
      command = "hyprctl dispatch " + Util.shellQuote("hl.dsp.focus({ monitor = \"" + window.monitor.name + "\" })") + " >/dev/null && { " + command + "; }"
    Util.execDetached(command)
  }

  function settleShifts() {
"""

# hunk 11 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): function closeMenu() {
OLD_10 = r"""  function closeMenu() {
    window.menuItem = null
    window.settingsMenu = false
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }
"""

NEW_10 = r"""  function closeMenu() {
    window.menuItem = null
    window.settingsMenu = false
    window.openSubmenu = ""
    window.menuSlot = null
    if (window.autohide) hideTimer.restart()
  }
"""

# hunk 12 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): if (window.position === "left") return body.x + body.width + window.gap
OLD_11 = r"""    if (window.position === "left") return body.x + body.width + window.gap
    if (window.position === "right") return body.x - window.gap - popup.width
    return Math.max(window.gap, Math.min(window.width - popup.width - window.gap, center - popup.width / 2))
  }

  function popupY(slot, popup) {
"""

NEW_11 = r"""    if (window.position === "left") return body.x + body.width + window.gap
    if (window.position === "right") return body.x - window.gap - popup.width
    return Math.max(window.gap, Math.min(window.width - popup.width - window.gap, center - popup.width / 2))
  }

  // A submenu sits beside the menu, away from the dock, with its first row
  // level with the row that opened it, as far as the room inward of the dock
  // allows. It overlaps the menu by a border, as macOS's do, so the two share
  // one edge rather than standing a sliver apart.
  function submenuX(popup) {
    var after = menu.x + menu.width - Style.normalBorderWidth
    var before = menu.x - popup.width + Style.normalBorderWidth
    if (window.position === "left") return after
    if (window.position === "right") return before
    if (Commons.I18n.rightToLeft) return before >= window.gap ? before : after
    return after + popup.width <= window.width - window.gap ? after : before
  }

  function submenuY(row, popup) {
    if (!row) return 0
    var top = menu.y + menuColumn.y + row.y - popup.contentTopInset
    var low = window.position === "top" ? body.y + body.height + window.gap : window.gap
    var high = window.position === "bottom" ? body.y - window.gap - popup.height : window.height - popup.height - window.gap
    return Math.max(low, Math.min(high, top))
  }

  function popupY(slot, popup) {
"""

# hunk 13 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): right: window.position !== "left"
OLD_12 = r"""    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom

  mask: Region {
"""

NEW_12 = r"""    right: window.position !== "left"
  }

  implicitWidth: window.vertical ? window.gap + window.slotSize + window.popupRoom + window.submenuRoom : 0
  implicitHeight: window.vertical ? 0 : window.gap + window.slotSize + window.popupRoom

  mask: Region {
"""

# hunk 14 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Region { item: window.shown && window.autohide ? edgeTrigger : null }
OLD_13 = r"""
    Region { item: window.shown && window.autohide ? edgeTrigger : null }
    Region { item: menu.visible ? menu : null }
  }

  onAutohideChanged: window.revealed = false
"""

NEW_13 = r"""
    Region { item: window.shown && window.autohide ? edgeTrigger : null }
    Region { item: menu.visible ? menu : null }
    Region { item: submenu.visible ? submenu : null }
  }

  onAutohideChanged: window.revealed = false
"""

# hunk 15 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Long enough to cross a gap between the edge and the icons, no longer.
OLD_14 = r"""    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging) window.revealed = false
    }
  }
"""

NEW_14 = r"""    // Long enough to cross a gap between the edge and the icons, no longer.
    interval: 150
    onTriggered: {
      if (!bodyHover.hovered && !edgeHover.hovered && !window.menuOpen && !window.dragging && !window.movingDock && !window.holdOpen) window.revealed = false
    }
  }
"""

# hunk 16 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_15 = r"""    }
  }

  // The strip along the screen edge that brings an auto-hidden dock back.
  Item {
    id: edgeTrigger
"""

NEW_15 = r"""    }
  }

  // The zone that brings an auto-hidden dock back and keeps it out. Tucked, it
  // is a strip along the screen edge, running past both ends of the dock so a
  // pointer aimed at the last icon still lands in it. Out, it reaches around
  // the dock by half its depth, so a pointer straying just off the icons does
  // not send the dock away.
  Item {
    id: edgeTrigger
"""

# hunk 17 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Item {
OLD_16 = r"""  Item {
    id: edgeTrigger

    readonly property int depth: window.gap + Style.spacing.xxs

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : body.x
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : body.y
    width: window.vertical ? depth : body.width
    height: window.vertical ? body.height : depth

    HoverHandler {
      id: edgeHover
"""

NEW_16 = r"""  Item {
    id: edgeTrigger

    readonly property int margin: Math.round((window.slotSize + window.gap) / 2)
    readonly property int depth: window.tucked ? (window.gap + Style.spacing.xxs) * 2 : window.gap + window.slotSize + margin
    readonly property int length: (window.vertical ? body.height : body.width) + margin * 2

    x: window.position === "left" ? 0 : window.position === "right" ? window.width - depth : body.x - margin
    y: window.position === "top" ? 0 : window.position === "bottom" ? window.height - depth : body.y - margin
    width: window.vertical ? depth : length
    height: window.vertical ? length : depth

    HoverHandler {
      id: edgeHover
"""

# hunk 18 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): onCleared: window.closeMenu()
OLD_17 = r"""    onCleared: window.closeMenu()
  }

  Item {
    id: body

    // The strip keeps its order in every language, like the bar: drags and
    // drops reckon slots along x from the first app. Only the menu mirrors.
"""

NEW_17 = r"""    onCleared: window.closeMenu()
  }

  // A glassy dock stands its icons on a see-through shelf of the theme's
  // background, which Hyprland blurs behind (the dock-glassy toggle, as for a
  // glassy bar); a clear one leaves them bare on whatever is under them. An
  // auto dock goes by its workspace having a window and not by what the
  // dock is over: any choice made by that was wrong on some window.
  //
  // The shelf belongs to the dock, and slides and dims with it. It wraps the
  // icons and not the slots the icons sit in, so it is slim and stands clear
  // of the screen edge, with more room past the ends than across: equal
  // room looks tighter at the ends, where the icons' own shapes fall away.
  // Along a side it is as wide as the slots: icons are as wide as they get
  // more often than as tall, and a slim shelf pinches them.
  Rectangle {
    readonly property int inset: window.iconInset - Style.spacing.sm
    readonly property int past: Style.spacing.xxs

    id: shelf

    // The window that makes an auto dock glassy can also send the dock
    // off, and the shelf would flash onto it as it left. A dock on its way out
    // stays as it was, and has the shelf the next time it comes. Asked once
    // everything the window changes has settled, in whichever order the
    // bindings update.
    property bool on: false
    readonly property bool leaving: window.tucked && body.tuck < body.tuckTarget

    function place() {
      if (!(window.glassy && leaving)) on = window.glassy
    }

    onLeavingChanged: place()
    Component.onCompleted: place()

    Connections {
      target: window
      function onGlassyChanged() { Qt.callLater(shelf.place) }
    }

    visible: on && window.present && body.tuck < window.slotSize + window.gap
    opacity: body.opacity
    color: Util.alpha(Commons.Color.background, 0.35)
    radius: Math.round(window.slotSize * 0.2)
    x: window.vertical ? body.x + window.leftInset : body.x - past
    y: window.vertical ? body.y - past : body.y + window.topInset + inset
    width: window.vertical ? window.slotSize : body.width + past * 2
    height: window.vertical ? body.height + past * 2 : window.slotSize - inset * 2
  }

  Item {
    id: body

    // Dimmed while the dock is being dragged to another edge.
    opacity: window.movingDock ? 0.45 : 1
    Behavior on opacity { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

    // The strip keeps its order in every language, like the bar: drags and
    // drops reckon slots along x from the first app. Only the menu mirrors.
"""

# hunk 19 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): width: slots.implicitWidth
OLD_18 = r"""    width: slots.implicitWidth
    height: slots.implicitHeight
    // How far the dock is tucked past its edge. Auto-hide slides it, but only
    // while the dock is on screen: arriving on a floating workspace shows it
    // where it belongs at once.
    property real tuck: window.tucked ? window.slotSize + window.gap : 0

    // Tucking away is quicker than coming back. A gentler curve than
    // Style.easeOut, which crosses the short slide in a frame or two.
    Behavior on tuck {
      id: tuckMotion
      enabled: window.shown
      NumberAnimation {
        duration: Style.duration(tuckMotion.targetValue > 0 ? 120 : 180)
        easing.type: Easing.OutCubic
      }
    }
"""

NEW_18 = r"""    width: slots.implicitWidth
    height: slots.implicitHeight
    // How far the dock is tucked past its edge. Auto-hide slides it, but only
    // on the workspace it was already out on: a dock that was not shown, or
    // one arriving with a switch of workspace, is where it belongs at once.
    // Switching happens all day, and a dock sliding off as the windows come
    // in says nothing about where either went.
    readonly property real tuckTarget: window.tucked ? window.slotSize + window.gap : 0
    property real tuck: 0
    // The workspace the dock has been placed on. It follows a switch only
    // once everything the switch changes has settled, so whatever comes of
    // the switch finds the two apart, in whichever order the bindings update.
    property int tuckWorkspace: -1

    // Under a fullscreen window the dock is out of sight and stays where it
    // was on the workspace before. The compositor brings a layer it hid back
    // as last drawn, some frames before the shell can draw it again, and the
    // workspace gone back to is most often the one just left: tucked here, the
    // wallpaper would stand without its dock for those frames.
    function placeTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      if (window.present && tuckWorkspace === window.workspaceId) {
        tuckMotion.to = tuckTarget
        tuckMotion.start()
      } else {
        tuck = tuckTarget
      }
    }
"""

# hunk 20 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_19 = r"""      }
    }

    x: window.position === "left" ? window.gap - tuck
      : window.position === "right" ? window.width - width - window.gap + tuck
      : Math.round((window.width - width) / 2)
    y: window.position === "top" ? window.gap - tuck
      : window.position === "bottom" ? window.height - height - window.gap + tuck
      : Math.round((window.height - height) / 2)

    HoverHandler {
"""

NEW_19 = r"""      }
    }

    function catchUpTuck() {
      if (window.covered()) return
      tuckMotion.stop()
      tuck = tuckTarget
    }

    function settleWorkspace() {
      tuckWorkspace = window.workspaceId
    }

    onTuckTargetChanged: placeTuck()
    Component.onCompleted: {
      settleWorkspace()
      tuck = tuckTarget
    }

    Connections {
      target: window
      function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
      function onShownChanged() { body.catchUpTuck() }
    }

    // Tucking away is quicker than coming back, though not so quick that the
    // dock seems to vanish rather than slide off. A gentler curve than
    // Style.easeOut, which crosses the short slide in a frame or two.
    NumberAnimation {
      id: tuckMotion
      target: body
      property: "tuck"
      duration: Style.duration(tuckMotion.to > 0 ? 156 : 180)
      easing.type: Easing.OutCubic
    }

    x: window.position === "left" ? -tuck
      : window.position === "right" ? window.width - width + tuck
      : Math.round((window.width - width) / 2)
    y: window.position === "top" ? -tuck
      : window.position === "bottom" ? window.height - height + tuck
      : Math.round((window.height - height) / 2)

    HoverHandler {
"""

# hunk 21 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): property bool pressed: mouse.pressed
OLD_20 = r"""    property bool pressed: mouse.pressed
    property alias mouse: mouse

    width: window.slotSize
    height: window.slotSize

    MouseArea {
      id: mouse
"""

NEW_20 = r"""    property bool pressed: mouse.pressed
    property alias mouse: mouse

    width: window.slotSize + (window.vertical ? window.gap : 0)
    height: window.slotSize + (window.vertical ? 0 : window.gap)

    MouseArea {
      id: mouse
"""

# hunk 22 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): id: appsSlot
OLD_21 = r"""    id: appsSlot

    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0

    Behavior on displayedShift {
      enabled: window.animateShifts
"""

NEW_21 = r"""    id: appsSlot

    property real displayedShift: window.insertIndex >= 0 ? -window.slotSize / 2 : 0
    property point pressPoint
    property bool dragged: false

    mouse.cursorShape: window.movingDock ? Qt.ClosedHandCursor : Qt.PointingHandCursor

    // Where the pointer is on the screen, which the dock's edge is chosen by.
    function screenPoint(event) {
      var at = window.origin()
      var point = appsSlot.mapToItem(window.contentItem, event.x, event.y)
      return Qt.point(at.x + point.x, at.y + point.y)
    }

    // Only the left button drags; another pressed meanwhile is no part of it.
    // A drag dropped away from the button is followed by no click to clear
    // its mark, so any press outside a drag starts clean.
    mouse.onPressed: function(event) {
      if (!window.movingDock) appsSlot.dragged = false
      if (event.button === Qt.LeftButton) appsSlot.pressPoint = Qt.point(event.x, event.y)
    }

    // Past a short way from where it was pressed, the press is a move of the
    // whole dock rather than a click. From then on the dock dims and an
    // outline shows the edge it would land on.
    mouse.onPositionChanged: function(event) {
      if (!(appsSlot.mouse.pressedButtons & Qt.LeftButton)) return
      if (!window.movingDock) {
        if (Math.hypot(event.x - appsSlot.pressPoint.x, event.y - appsSlot.pressPoint.y) < Style.space(6)) return
        window.closeMenu()
        appsSlot.dragged = true
        window.movingDock = true
      }
      window.trackMove(appsSlot.screenPoint(event))
    }

    mouse.onReleased: function(event) {
      if (!window.movingDock || event.button !== Qt.LeftButton) return
      window.trackMove(appsSlot.screenPoint(event))
      var edge = window.dock ? window.dock.moveEdge : ""
      window.endMove()
      if (edge && edge !== window.position) window.moveTo(edge)
      else if (window.autohide) hideTimer.restart()
    }

    mouse.onCanceled: {
      window.endMove()
      if (window.autohide) hideTimer.restart()
    }

    Behavior on displayedShift {
      enabled: window.animateShifts
"""

# hunk 23 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_22 = r"""    }

    mouse.onClicked: function(event) {
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
"""

NEW_22 = r"""    }

    mouse.onClicked: function(event) {
      // A drag ends in a release over the button, which is not a click on it.
      if (appsSlot.dragged) {
        appsSlot.dragged = false
        return
      }
      if (event.button === Qt.RightButton) {
        window.openSettingsMenu(appsSlot)
        return
"""

# hunk 24 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // rather than taken from a font, so its edges stay crisp on the
OLD_23 = r"""    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: appsSlot.hovered ? 1.15 : 1
"""

NEW_23 = r"""    // rather than taken from a font, so its edges stay crisp on the
    // transparent dock and it fills its slot like the app icons beside it.
    Item {
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      scale: appsSlot.hovered ? 1.15 : 1
"""

# hunk 25 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } 
OLD_24 = r"""      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Grid {
        readonly property int square: Math.round(window.iconSize * 0.22)
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text
"""

NEW_24 = r"""      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

      Grid {
        // Snapped to device pixels, so a scaled display can use its half steps.
        readonly property real square: Math.round(window.iconSize * 0.185 * Screen.devicePixelRatio) / Screen.devicePixelRatio
        // A theme change fades it with the bar's palette.
        property color tint: Commons.Color.bar.text
"""

# hunk 26 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): anchors.centerIn: parent
OLD_25 = r"""
        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.1)

        Repeater {
          model: 9
"""

NEW_25 = r"""
        anchors.centerIn: parent
        columns: 3
        spacing: Math.round(window.iconSize * 0.09)

        Repeater {
          model: 9
"""

# hunk 27 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): // Apps are drawn in full, running or not, and one that is starting pulses.
OLD_26 = r"""
    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      x: window.iconInset
      y: window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
"""

NEW_26 = r"""
    // Apps are drawn in full, running or not, and one that is starting pulses.
    AppIcon {
      x: window.leftInset + window.iconInset
      y: window.topInset + window.iconInset
      width: window.iconSize
      height: window.iconSize
      source: window.dock && appSlot.modelData ? window.dock.iconFor(appSlot.modelData) : ""
"""

# hunk 28 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): y: menu.contentTopInset
OLD_27 = r"""      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      Repeater {
        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

        // Each row acts, then closes the menu: the actions read its item.
        delegate: PopupMenuRow {
          required property var modelData

          visible: window.settingsMenu
          text: modelData[1]
          checked: window.position === modelData[0]
          onTriggered: {
            Util.execDetached("hexciri-dock position " + modelData[0])
            window.closeMenu()
          }
        }
      }

      PopupMenuRow {
"""

NEW_27 = r"""      y: menu.contentTopInset
      width: menu.width - menu.contentLeftInset - menu.contentRightInset

      PopupMenuRow {
        id: positionRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.position")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "position"
        onHoveredChanged: if (hovered) window.openSubmenu = "position"
        onTriggered: window.openSubmenu = "position"
      }

      PopupMenuRow {
"""

# hunk 29 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): }
OLD_28 = r"""      }

      PopupMenuRow {
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.autoHide")
        checked: window.autohide
        onTriggered: {
          Util.execDetached("hexciri-dock autohide " + (window.autohide ? "off" : "on"))
          window.closeMenu()
        }
      }

      PopupMenuRow {
"""

NEW_28 = r"""      }

      PopupMenuRow {
        id: layoutRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.layout")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "layout"
        onHoveredChanged: if (hovered) window.openSubmenu = "layout"
        onTriggered: window.openSubmenu = "layout"
      }

      PopupMenuRow {
        id: visibilityRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.visibility")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "visibility"
        onHoveredChanged: if (hovered) window.openSubmenu = "visibility"
        onTriggered: window.openSubmenu = "visibility"
      }

      PopupMenuRow {
        id: backgroundRow
        visible: window.settingsMenu
        text: Commons.I18n.t("dock.background")
        submenu: true
        submenuBefore: window.submenuBefore
        highlighted: window.openSubmenu === "background"
        onHoveredChanged: if (hovered) window.openSubmenu = "background"
        onTriggered: window.openSubmenu = "background"
      }

      PopupMenuRow {
"""

# hunk 30 (eb3bc1d86, 4212df48a, aaf366af0, e3c73b38f, 7951abf00, 3191c7d19, e7f1cf6b8, 7cbb69e09, bf59c5123, 8210b67b7, 5742de23c, 088544af5): BorderSurface {
OLD_29 = r"""      }
    }
  }
}
"""

NEW_29 = r"""      }
    }
  }

  BorderSurface {
    id: submenu

    // Wide enough for its longest choice with its tick, which a translation
    // can make longer than any in English: of the choices showing, or of every
    // submenu's.
    function widestOf(showing) {
      var width = 0
      for (var i = 0; i < submenuColumn.children.length; i++) {
        var choice = submenuColumn.children[i]
        if ((choice.visible || !showing) && choice.contentWidth > width) width = choice.contentWidth
      }
      return width
    }
    readonly property Item row: window.openSubmenu === "position" ? positionRow
      : window.openSubmenu === "layout" ? layoutRow
      : window.openSubmenu === "visibility" ? visibilityRow
      : window.openSubmenu === "background" ? backgroundRow
      : null

    visible: menu.visible && window.settingsMenu && !!row
    width: Math.max(Style.space(140), Math.ceil(widestOf(true))) + padding * 2
    height: submenuColumn.implicitHeight + padding * 2
    x: window.submenuX(submenu)
    y: window.submenuY(row, submenu)
    radius: Style.cornerRadius
    color: Commons.Color.popups.background
    borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Style.normalBorderWidth)
    padding: Style.spacing.sm

    Column {
      id: submenuColumn
      x: submenu.contentLeftInset
      y: submenu.contentTopInset
      width: submenu.width - submenu.contentLeftInset - submenu.contentRightInset

      Repeater {
        model: [["top", Commons.I18n.t("dock.positionTop")], ["bottom", Commons.I18n.t("dock.positionBottom")], ["left", Commons.I18n.t("dock.positionLeft")], ["right", Commons.I18n.t("dock.positionRight")]]

        // Each row acts, then closes the menu: the actions read its item.
        delegate: PopupMenuRow {
          required property var modelData

          // The bar's edge is no place for the dock, so it isn't offered.
          visible: window.openSubmenu === "position" && modelData[0] !== window.barEdge
          text: modelData[1]
          checked: window.position === modelData[0]
          onTriggered: {
            if (modelData[0] !== window.position) window.moveTo(modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")], ["floating", Commons.I18n.t("dock.layoutFloating")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "layout"
          text: modelData[1]
          // The layout of the workspace being looked at, which picking one
          // switches along with the default.
          checked: !!window.dock && (window.dock.modes[window.workspaceId] || "dwindle") === modelData[0]
          onTriggered: {
            window.setLayout(modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["always", Commons.I18n.t("dock.visibilityAlways")], ["first-app", Commons.I18n.t("dock.visibilityFirstApp")], ["hidden", Commons.I18n.t("dock.visibilityHidden")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "visibility"
          text: modelData[1]
          checked: !!window.dock && window.dock.visibility === modelData[0]
          onTriggered: {
            Util.execDetached("hexciri-dock visibility " + modelData[0])
            window.closeMenu()
          }
        }
      }

      Repeater {
        model: [["auto", Commons.I18n.t("dock.backgroundAuto")], ["glassy", Commons.I18n.t("dock.backgroundGlassy")], ["none", Commons.I18n.t("dock.backgroundClear")]]

        delegate: PopupMenuRow {
          required property var modelData

          visible: window.openSubmenu === "background"
          text: modelData[1]
          checked: !!window.dock && window.dock.background === modelData[0]
          onTriggered: {
            Util.execDetached("hexciri-dock background " + modelData[0])
            window.closeMenu()
          }
        }
      }
    }
  }
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10), (OLD_11, NEW_11), (OLD_12, NEW_12), (OLD_13, NEW_13), (OLD_14, NEW_14), (OLD_15, NEW_15), (OLD_16, NEW_16), (OLD_17, NEW_17), (OLD_18, NEW_18), (OLD_19, NEW_19), (OLD_20, NEW_20), (OLD_21, NEW_21), (OLD_22, NEW_22), (OLD_23, NEW_23), (OLD_24, NEW_24), (OLD_25, NEW_25), (OLD_26, NEW_26), (OLD_27, NEW_27), (OLD_28, NEW_28), (OLD_29, NEW_29)]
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
    _m = '  visible: window.present'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    id: shelf'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    function placeTuck() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: DockWindow.qml auto shelf + submenus + move + tuck")
else:
    print("shell/plugins/dock/DockWindow.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/menu/MenuModel.js ---
step "Dock commands in the menu guard readers (upstream #20529)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/plugins/menu/MenuModel.js edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/menu/MenuModel.js"

# hunk 1 (eb3bc1d86): "hexciri-default-terminal",
OLD_0 = r"""  "hexciri-default-terminal",
  "hexciri-default-dictation",
  "hexciri-dns",
  "hexciri-dock autohide",
  "hexciri-dock position",
  "hexciri-hyprland-corners",
  "hexciri-hyprland-window-transparency",
  "hexciri-hyprland-workspace-layout-default",
"""

NEW_0 = r"""  "hexciri-default-terminal",
  "hexciri-default-dictation",
  "hexciri-dns",
  "hexciri-dock background",
  "hexciri-dock position",
  "hexciri-dock visibility",
  "hexciri-hyprland-corners",
  "hexciri-hyprland-window-transparency",
  "hexciri-hyprland-workspace-layout-default",
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
    _m = '  "hexciri-dock background",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  "hexciri-dock visibility",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: MenuModel.js GUARD_READERS dock background/visibility")
else:
    print("shell/plugins/menu/MenuModel.js already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/services/AppLibrary.qml ---
step "Themed icon candidates in the app library (upstream #20751)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/services/AppLibrary.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/services/AppLibrary.qml"

# hunk 1 (5dcc3c493): }
OLD_0 = r"""  }

  function iconSource(icon) {
    var value = String(icon || "")
    if (value.length === 0) return Quickshell.iconPath("application-x-executable", true)
    if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
    if (value.charAt(0) === "/") return Util.fileUrl(value)
    // Prefer the context-limited app/device index. An unconstrained themed
    // lookup can resolve an app name such as "zoom" to an action icon instead.
    var found = root.iconIndex[value]
    var revision = root.themeRevision
    if (found) return Util.fileUrl(found) + (found.indexOf(root.userIconsPath) === 0 ? "?theme=" + revision : "")
    var themed = Quickshell.iconPath(value, true)
    if (themed.length > 0) return themed
    return Quickshell.iconPath("application-x-executable", true)
  }

  // The shell may start before first-install packages have finished placing
"""

NEW_0 = r"""  }

  function iconSource(icon) {
    var revision = root.themeRevision
    function indexedUrl(name) {
      var path = root.iconIndex && Object.prototype.hasOwnProperty.call(root.iconIndex, name) ? root.iconIndex[name] : ""
      return path ? Util.fileUrl(path) + (path.indexOf(root.userIconsPath) === 0 ? "?theme=" + revision : "") : ""
    }
    function lookup(name) {
      var value = String(name || "")
      if (value.length === 0) return ""
      if (value.indexOf("file://") === 0 || value.indexOf("image://") === 0) return value
      if (value.charAt(0) === "/") return Util.fileUrl(value)
      // Prefer the context-limited app/device index. An unconstrained themed
      // lookup can resolve an app name such as "zoom" to an action icon instead.
      var found = indexedUrl(value)
      if (found) return found
      return Quickshell.iconPath(value, true)
    }
    var candidates = Array.isArray(icon) ? icon : [icon]
    for (var i = 0; i < candidates.length; i++) {
      var resolved = lookup(candidates[i])
      if (resolved.length > 0) return resolved
    }
    return indexedUrl("application-x-executable") || Quickshell.iconPath("application-x-executable", true)
  }

  // The shell may start before first-install packages have finished placing
"""

# hunk 2 (5dcc3c493): function iconIndexScanCommand() {
OLD_1 = r"""  function iconIndexScanCommand() {
    // List one winning app/device icon per basename across the XDG icon dirs
    // and /usr/share/pixmaps as "<path>" lines. Some desktop entries, such as
    // Print Settings, use device icons like "printer" instead of app icons.
    // Deduplicating in awk keeps SVG ahead of PNG, preserves XDG directory
    // precedence, picks the largest PNG size within a directory, and avoids
    // streaming thousands of shadowed duplicates into QML.
    return [
      'dirs=("$HOME/.icons" "${XDG_DATA_HOME:-$HOME/.local/share}/icons");',
      'IFS=":" read -ra xdg_dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}";',
"""

NEW_1 = r"""  function iconIndexScanCommand() {
    // List one winning app/device icon per basename across the XDG icon dirs
    // and /usr/share/pixmaps as "<path>" lines. Some desktop entries, such as
    // Print Settings, use device icons like "printer" instead of app icons,
    // and the generic application-x-executable fallback PNG lives under
    // mimetypes (where Qt's Adwaita lookup otherwise picks the 16x16 PNG, and
    // Adwaita's scalable SVG uses nested clipPaths that QtSvg misrenders).
    // Deduplicating in awk keeps SVG ahead of PNG, preserves XDG directory
    // precedence, prefers Adwaita/AdwaitaLegacy/hicolor over unrelated themes
    // within a directory, picks the largest PNG size, and avoids streaming
    // thousands of shadowed duplicates into QML.
    return [
      'dirs=("$HOME/.icons" "${XDG_DATA_HOME:-$HOME/.local/share}/icons");',
      'IFS=":" read -ra xdg_dirs <<< "${XDG_DATA_DIRS:-/usr/local/share:/usr/share}";',
"""

# hunk 3 (5dcc3c493): 'for d in "${xdg_dirs[@]}"; do [[ -n $d ]] && dirs+=("$d/icons"); done;',
OLD_2 = r"""      'for d in "${xdg_dirs[@]}"; do [[ -n $d ]] && dirs+=("$d/icons"); done;',
      '{',
      '  for base in "${dirs[@]}"; do',
      '    [[ -d $base ]] && find "$base" \\( -path "*/apps/*" -o -path "*/devices/*" \\) \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null;',
      '    echo;',
      '  done;',
      '  find /usr/share/pixmaps -maxdepth 1 \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null;',
"""

NEW_2 = r"""      'for d in "${xdg_dirs[@]}"; do [[ -n $d ]] && dirs+=("$d/icons"); done;',
      '{',
      '  for base in "${dirs[@]}"; do',
      '    [[ -d $base ]] && find "$base" \\( \\( -path "*/apps/*" -o -path "*/devices/*" \\) \\( -name "*.svg" -o -name "*.png" \\) -o \\( -path "*/mimetypes/*" -name "application-x-executable.png" \\) \\) 2>/dev/null;',
      '    echo;',
      '  done;',
      '  find /usr/share/pixmaps -maxdepth 1 \\( -name "*.svg" -o -name "*.png" \\) 2>/dev/null;',
"""

# hunk 4 (5dcc3c493): '  name = $0; sub(/^.*\\//, "", name); sub(/\\.[^.]+$/, "", name);',
OLD_3 = r"""      '  name = $0; sub(/^.*\\//, "", name); sub(/\\.[^.]+$/, "", name);',
      '  if (!length(name)) next;',
      '  is_png = !/\\.svg$/;',
      '  sz = is_png && match($0, /\\/[0-9]+x[0-9]+[@\\/]/) ? substr($0, RSTART + 1) + 0 : 0;',
      '  if (!(name in best)) {',
      '    order[++count] = name;',
"""

NEW_3 = r"""      '  name = $0; sub(/^.*\\//, "", name); sub(/\\.[^.]+$/, "", name);',
      '  if (!length(name)) next;',
      '  is_png = !/\\.svg$/;',
      '  tier = ($0 ~ /\\/(Adwaita|AdwaitaLegacy|hicolor)\\//) ? 0 : ($0 ~ /\\/HighContrast\\//) ? 2 : 1;',
      '  sz = is_png && match($0, /\\/[0-9]+x[0-9]+[@\\/]/) ? substr($0, RSTART + 1) + 0 : 0;',
      '  if (!(name in best)) {',
      '    order[++count] = name;',
"""

# hunk 5 (5dcc3c493): '  sz = is_png && match($0, /\\/[0-9]+x[0-9]+[@\\/]/) ? substr($0, RSTART + 1) + 0 : 0;',
OLD_4 = r"""      '  sz = is_png && match($0, /\\/[0-9]+x[0-9]+[@\\/]/) ? substr($0, RSTART + 1) + 0 : 0;',
      '  if (!(name in best)) {',
      '    order[++count] = name;',
      '    best[name] = $0; best_png[name] = is_png; best_dir[name] = dir; best_sz[name] = sz;',
      '  } else if (!is_png) {',
      '    if (best_png[name]) { best[name] = $0; best_png[name] = 0; best_dir[name] = dir; best_sz[name] = 0 }',
      '  } else if (best_png[name] && (dir < best_dir[name] || (dir == best_dir[name] && sz > best_sz[name]))) {',
      '    best[name] = $0; best_dir[name] = dir; best_sz[name] = sz;',
      '  }',
      '}',
      'END {',
"""

NEW_4 = r"""      '  sz = is_png && match($0, /\\/[0-9]+x[0-9]+[@\\/]/) ? substr($0, RSTART + 1) + 0 : 0;',
      '  if (!(name in best)) {',
      '    order[++count] = name;',
      '    best[name] = $0; best_png[name] = is_png; best_dir[name] = dir; best_tier[name] = tier; best_sz[name] = sz;',
      '  } else if (!is_png) {',
      '    if (best_png[name] || (dir == best_dir[name] && tier < best_tier[name])) { best[name] = $0; best_png[name] = 0; best_dir[name] = dir; best_tier[name] = tier; best_sz[name] = 0 }',
      '  } else if (best_png[name] && (dir < best_dir[name] || (dir == best_dir[name] && (tier < best_tier[name] || (tier == best_tier[name] && sz > best_sz[name]))))) {',
      '    best[name] = $0; best_dir[name] = dir; best_tier[name] = tier; best_sz[name] = sz;',
      '  }',
      '}',
      'END {',
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4)]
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
    _m = '    function indexedUrl(name) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    return indexedUrl("application-x-executable") || Quickshell.iconPath("application-x-executable", true)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: AppLibrary.qml iconSource candidates")
else:
    print("shell/services/AppLibrary.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/shell.qml ---
step "Fallback bar preserved when editing dock pins (upstream #21203)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/shell.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/shell.qml"

# hunk 1 (917d859e9): userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
OLD_0 = r"""    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
  }

  readonly property var barConfig: shellConfig && Util.isPlainObject(shellConfig.bar) ? shellConfig.bar : builtinShellConfig.bar
  onBarConfigChanged: {
    if (bar && "barConfig" in bar)
      bar.barConfig = shell.barConfigFor(shell.activeBarManifest)
"""

NEW_0 = r"""    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
  }

  function effectiveBarConfig() {
    var config = shellConfig
    return config && Util.isPlainObject(config.bar) ? config.bar : builtinShellConfig.bar
  }

  readonly property var barConfig: effectiveBarConfig()
  onBarConfigChanged: {
    if (bar && "barConfig" in bar)
      bar.barConfig = shell.barConfigFor(shell.activeBarManifest)
"""

# hunk 2 (917d859e9): function syncPluginWidgets() {
OLD_1 = r"""
  function syncPluginWidgets() {
    var plugins = shell.pluginRegistry.installedPlugins
    var seen = ({})

    for (var pluginId in plugins) {
"""

NEW_1 = r"""
  function syncPluginWidgets() {
    var plugins = shell.pluginRegistry.installedPlugins
    // Config changes can trigger a sync before the barConfig binding refreshes.
    var placement = { bar: shell.effectiveBarConfig() }
    var seen = ({})

    for (var pluginId in plugins) {
"""

# hunk 3 (917d859e9): continue
OLD_2 = r"""        continue
      }

      var placed = shell.pluginRegistry.inBar(pluginId)

      if (!placed) {
"""

NEW_2 = r"""        continue
      }

      var placed = shell.pluginRegistry.findEntryLocation(placement, pluginId).kind === "bar"

      if (!placed) {
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2)]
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
    _m = '  function effectiveBarConfig() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '      var placed = shell.pluginRegistry.findEntryLocation(placement, pluginId).kind === "bar"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.qml effectiveBarConfig + findEntryLocation")
else:
    print("shell/shell.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/Ui/PopupMenuRow.qml ---
step "Submenu support in menu rows (upstream #20529, #20572)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/Ui/PopupMenuRow.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/PopupMenuRow.qml"

# hunk 1 (eb3bc1d86, aaf366af0): // menu walked with the keyboard. A row that opens a submenu is marked
OLD_0 = r"""// One row of a small popup menu, like the dock's right-click menu: a label,
// a checkmark when `checked`, and `triggered()` on click. The menu owning it
// closes itself in its handler. `highlighted` lights it as hover does, for a
// menu walked with the keyboard.
Rectangle {
  id: row
"""

NEW_0 = r"""// One row of a small popup menu, like the dock's right-click menu: a label,
// a checkmark when `checked`, and `triggered()` on click. The menu owning it
// closes itself in its handler. `highlighted` lights it as hover does, for a
// menu walked with the keyboard. A row that opens a submenu is marked
// `submenu`; `hovered` lets the menu open it as the pointer arrives.
Rectangle {
  id: row
"""

# hunk 2 (eb3bc1d86, aaf366af0): property string text: ""
OLD_1 = r"""  property string text: ""
  property bool checked: false
  property bool highlighted: false
  signal triggered()

  width: parent ? parent.width : 0
"""

NEW_1 = r"""  property string text: ""
  property bool checked: false
  property bool highlighted: false
  property bool submenu: false
  // The side the submenu opens on, for its mark to point there.
  property bool submenuBefore: Commons.I18n.rightToLeft
  readonly property bool hovered: rowMouse.containsMouse
  // The width the label needs with room kept for a mark after it, for a menu
  // to size itself to its widest row.
  readonly property real contentWidth: label.implicitWidth + Style.spacing.controlPaddingX * 3 + Style.font.body
  signal triggered()

  width: parent ? parent.width : 0
"""

# hunk 3 (eb3bc1d86, aaf366af0): color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"
OLD_2 = r"""  color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"

  Text {
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.controlPaddingX
"""

NEW_2 = r"""  color: rowMouse.containsMouse || highlighted ? Style.hoverFill : "transparent"

  Text {
    id: label
    anchors.verticalCenter: parent.verticalCenter
    anchors.left: parent.left
    anchors.leftMargin: Style.spacing.controlPaddingX
"""

# hunk 4 (eb3bc1d86, aaf366af0): }
OLD_3 = r"""  }

  Text {
    visible: row.checked
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
"""

NEW_3 = r"""  }

  Text {
    visible: row.checked || row.submenu
    anchors.verticalCenter: parent.verticalCenter
    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
"""

# hunk 5 (eb3bc1d86, aaf366af0): anchors.right: parent.right
OLD_4 = r"""    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
    textFormat: Text.PlainText
    text: "✓"
    color: Commons.Color.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
"""

NEW_4 = r"""    anchors.right: parent.right
    anchors.rightMargin: Style.spacing.controlPaddingX
    textFormat: Text.PlainText
    text: row.submenu ? (row.submenuBefore ? "‹" : "›") : "✓"
    color: row.submenu ? Commons.Color.popups.text : Commons.Color.accent
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4)]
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
    _m = '  property bool submenu: false'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  readonly property real contentWidth: label.implicitWidth + Style.spacing.controlPaddingX * 3 + Style.font.body'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: PopupMenuRow.qml submenu support")
else:
    print("shell/Ui/PopupMenuRow.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-refresh-dock: new file (upstream #20782) ---
step "Adding bin/hexciri-refresh-dock (upstream #20782)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 bin/hexciri-refresh-dock edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-refresh-dock"

CONTENT = r"""#!/bin/bash

# omarchy:summary=Reset the dock to the Hexciri default settings and pinned apps (backs up your shell.json).

set -euo pipefail

config_file="$HOME/.config/hexciri/shell.json"
backup_file="$config_file.bak.$(date +%s)"

# A second refresh within the same second leaves the first one's backup alone.
if [[ -f $config_file && ! -e $backup_file ]]; then
  cp -f "$config_file" "$backup_file"
fi

hexciri-dock defaults

if [[ -f $backup_file ]] && cmp -s "$config_file" "$backup_file"; then
  rm "$backup_file"
fi
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        print("bin/hexciri-refresh-dock already present, skipping")
        sys.exit(0)
    _die("bin/hexciri-refresh-dock exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o755)
print("patched: bin/hexciri-refresh-dock created (19 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/hypr/toggles/dock-glassy.lua: new file (upstream #21098) ---
step "Adding default/hypr/toggles/dock-glassy.lua (upstream #21098)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 default/hypr/toggles/dock-glassy.lua edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/toggles/dock-glassy.lua"

CONTENT = r"""-- The dock's shelf: the shell draws it see-through, and Hyprland blurs what
-- is behind it.
require("default.hypr.glass")()

hl.layer_rule({
  match = { namespace = "^hexciri-dock$" },
  blur = true,
  ignore_alpha = 0.3,
})
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        print("default/hypr/toggles/dock-glassy.lua already present, skipping")
        sys.exit(0)
    _die("default/hypr/toggles/dock-glassy.lua exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: default/hypr/toggles/dock-glassy.lua created (9 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/dock/DockMovePreview.qml: new file (upstream #20529) ---
step "Adding shell/plugins/dock/DockMovePreview.qml (upstream #20529)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 shell/plugins/dock/DockMovePreview.qml edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/DockMovePreview.qml"

CONTENT = r"""import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons

// Where the dock would land while it is dragged by its apps button: an
// outline of it on the nearest edge, jumping between edges as the pointer
// does. The dock itself does not move until the drop, so without this the
// drag shows nothing until it is over. Mapped only for the drag, covering the
// screen and letting every click through.
PanelWindow {
  id: preview

  property var dock: null
  // The screen this preview is for. Its own `screen` settles as the window
  // maps, so reading that to decide whether to map loops back on itself.
  property var showOn: null

  readonly property string edge: dock ? dock.moveEdge : ""
  readonly property bool vertical: edge === "left" || edge === "right"
  readonly property var monitor: Hyprland.monitorFor(screen)
  // The space other surfaces, such as the bar, reserve: left, top, right,
  // bottom. The dock keeps clear of it, and so does its outline.
  readonly property var reserved: monitor && monitor.lastIpcObject && monitor.lastIpcObject.reserved ? monitor.lastIpcObject.reserved : [0, 0, 0, 0]

  visible: !!dock && dock.moveScreen === showOn && edge !== ""
  color: "transparent"
  WlrLayershell.namespace: "hexciri-dock-preview"
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  exclusionMode: ExclusionMode.Ignore
  mask: Region {}

  anchors {
    top: true
    bottom: true
    left: true
    right: true
  }

  Rectangle {
    readonly property real thickness: preview.dock ? preview.dock.moveThickness : 0
    readonly property real length: preview.dock ? preview.dock.moveLength : 0
    readonly property real gap: Style.spacing.xs
    readonly property real keepLeft: preview.reserved[0] || 0
    readonly property real keepTop: preview.reserved[1] || 0
    readonly property real keepRight: preview.reserved[2] || 0
    readonly property real keepBottom: preview.reserved[3] || 0

    x: preview.edge === "left" ? keepLeft + gap
      : preview.edge === "right" ? preview.width - keepRight - gap - width
      : keepLeft + Math.round((preview.width - keepLeft - keepRight - width) / 2)
    y: preview.edge === "top" ? keepTop + gap
      : preview.edge === "bottom" ? preview.height - keepBottom - gap - height
      : keepTop + Math.round((preview.height - keepTop - keepBottom - height) / 2)
    width: preview.vertical ? thickness : length
    height: preview.vertical ? length : thickness
    radius: Style.cornerRadius
    color: Qt.rgba(Commons.Color.accent.r, Commons.Color.accent.g, Commons.Color.accent.b, 0.18)
    border.color: Commons.Color.accent
    border.width: Style.normalBorderWidth
  }
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        print("shell/plugins/dock/DockMovePreview.qml already present, skipping")
        sys.exit(0)
    _die("shell/plugins/dock/DockMovePreview.qml exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: shell/plugins/dock/DockMovePreview.qml created (65 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- icons/arcade/application-x-executable.svg.tpl: new file (upstream #20751) ---
step "Adding icons/arcade/application-x-executable.svg.tpl (upstream #20751)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 icons/arcade/application-x-executable.svg.tpl edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/arcade/application-x-executable.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Application</title>
  <desc>A generic application window in pixels: a dark frame with a titlebar in the main color and buttons and mark in the highlight.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M60 88h308v28h-308zM396 88h28v28h-28z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M368 88h28v28h-28zM424 88h28v28h-28zM228 256h56v56h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 116h392v84h-392zM60 200h112v168h-112zM340 200h112v168h-112zM200 228h112v28h-112zM200 256h28v56h-28zM284 256h28v56h-28zM200 312h112v28h-112zM60 368h392v56h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v364h-28zM452 88h28v364h-28zM172 200h168v28h-168zM172 228h28v112h-28zM312 228h28v112h-28zM172 340h168v28h-168zM60 424h392v28h-392z"/>
</svg>
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        print("icons/arcade/application-x-executable.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/arcade/application-x-executable.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/arcade/application-x-executable.svg.tpl created (10 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- icons/papercraft/application-x-executable.svg.tpl: new file (upstream #20751) ---
step "Adding icons/papercraft/application-x-executable.svg.tpl (upstream #20751)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 icons/papercraft/application-x-executable.svg.tpl edit failed"; }
import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/papercraft/application-x-executable.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Application</title>
  <desc>A generic application window seen from the front: a dark frame with a titlebar in the main color and window buttons in the highlight, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Terminal and Agent. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Titlebar band. -->
    <path d="M77.5 114Q77.5 93.5 98 93.5H414Q434.5 93.5 434.5 114V162H77.5Z" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <path d="M77.5 114Q77.5 93.5 98 93.5H414Q434.5 93.5 434.5 114V162H77.5Z" fill="url(#main)"/>
    <!-- Window buttons on the right, as Hexciri's titlebars. -->
    <circle cx="362" cy="128" r="11" fill="{{ icon_body }}" opacity=".75"/>
    <circle cx="398" cy="128" r="11" fill="{{ icon_mark }}"/>
    <!-- Centered app mark inside the window. -->
    <rect x="196" y="226" width="120" height="120" rx="22" fill="{{ icon_shadow }}" transform="translate(0 6)"/>
    <rect x="196" y="226" width="120" height="120" rx="22" fill="none" stroke="{{ icon_edge }}" stroke-width="18"/>
    <rect x="234" y="264" width="44" height="44" rx="10" fill="{{ icon_mark }}"/>
  </g>
</svg>
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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
        print("icons/papercraft/application-x-executable.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/papercraft/application-x-executable.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/papercraft/application-x-executable.svg.tpl created (25 lines)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- v2/install.sh: refresh-dock in is_allowed_bin ---
# The new bin/hexciri-refresh-dock would never land in FORK_OUT
# without this: the allowlist has refresh-shell/tmux/hyprsunset/
# applications/config but no refresh-dock and no refresh-* glob.
# Atomic write + bash -n validation, patch 112/114 style.
step "Allowing hexciri-refresh-dock into the installer bin copy (upstream #20782)"
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 123 install.sh edit failed"; }
import os
import stat
import sys
import tempfile

install_dir = sys.argv[1]
rel = "install.sh"
path = os.path.join(install_dir, rel)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in installer dir, cannot patch is_allowed_bin" % rel)

anchor = "refresh-shell | refresh-tmux | refresh-hyprsunset | refresh-applications | refresh-config"
new = "refresh-shell | refresh-tmux | refresh-hyprsunset | refresh-applications | refresh-config | refresh-dock"
if new in s:
    if s.count(new) != 1:
        _die("refresh-dock allowlist entry occurs %d times, want exactly 1" % s.count(new))
    print("install.sh already present, skipping")
    sys.exit(0)
if s.count(anchor) != 1:
    _die("is_allowed_bin refresh anchor occurs %d times, want exactly 1" % s.count(anchor))
s = s.replace(anchor, new, 1)
if s.count(new) != 1:
    _die("refresh-dock allowlist entry occurs %d times after the edit, want exactly 1" % s.count(new))

# Atomic write: temp file in the same directory + rename, so a running
# bash keeps reading the old inode (patch 105 re-execs the new copy).
mode = stat.S_IMODE(os.stat(path).st_mode)
fd, tmp = tempfile.mkstemp(dir=install_dir, prefix=".install.sh.123.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, mode)
    os.replace(tmp, path)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
print("patched: install.sh is_allowed_bin gains refresh-dock")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Validation: patched install.sh must still parse ---
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 123 edit"
grep -Fq 'refresh-config | refresh-dock' "$INSTALLER_DIR/install.sh" || die "install.sh lost the patch 123 refresh-dock allowlist entry"
[ "$(grep -Fc 'refresh-config | refresh-dock' "$INSTALLER_DIR/install.sh")" = "1" ] || die "install.sh refresh-dock allowlist entry occurs more than once"

printf 'dock-rework patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 123: 4.6 dock rework, dock half (visibility chooser, glassy/auto shelf, refresh dock, edge clicks, themed fallback, smaller apps button, HEY/Zoom icons, hyprbars guard, fallback-bar fix; upstream #20529, #20569, #20572, #20751, #20759, #20761, #20765, #20779, #20782, #20796, #20889, #20981, #21098, #21224, #21145, #21346, #21203)"
