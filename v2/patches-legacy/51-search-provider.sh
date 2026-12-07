#!/usr/bin/env bash
# Hexciri fork patch 51: Setup > Config rows + Update sync rows (Devi 2026-11-27).
# Hexciri-original (no upstream PR).
#
# 2026-12-05 (patch 175): the "Search provider" picker rows are GONE.
# They picked the default provider for the Super+Shift+S web search, and
# that flow is replaced by bang searches in the menu/dock search line
# ("!g query", "!b", "!ddg", "!yt", "!arch", user bangs in
# ~/.config/hexciri/search-bangs.json). A per-query bang needs no default
# provider, so the picker rows and their header are removed by this patch
# (and never regenerated); bin/hexciri-search-provider and
# v2/hexciri-web-search stay as terminal utilities for the CLI flow.
# The removal below converges from the old-51 state (header + provider
# rows + themes-list row) and from the new state (themes-list row only);
# a half-present tree (header without themes-list) still dies loud.
#
# Change 1 -- Setup > Config rows (default/hexciri/hexciri-menu.jsonc).
# After setup.config.xcompose, the last Config child: a "Themes list" row
# that opens ~/.config/hexciri/themes.list in the editor, following the
# sibling rows' hexciri-launch-editor convention.
# 2026-12-05 (patch consolidation, step 7): patch 53 folded in. The three
# theme rows (Sync Themes List, Sync Theme Icons, Themes list) now carry
# their sibling rows' icons at creation time (palette / Extra Icons),
# read from the live menu at apply time, instead of icon:"" + a later
# copy pass. The final menu is identical to the 51+53 chain.
#
# Change 3 -- Update sync rows (same jsonc).
# After update.themes ("Extra Themes"): "Sync Themes List", which runs
# `hexciri theme sync` (reads ~/.config/hexciri/themes.list, the static
# extra-themes file) in a floating terminal. After update.icons
# ("Extra Icons"): "Sync Theme Icons", which runs `hexciri icons sync`
# (the patch-48 icon theming sync). These RUN the syncs; the Setup >
# Config "Themes list" row only OPENS the file for editing. Neither new row
# takes a `when` guard, so both always show: the Extra Themes row's guard
# (hexciri-theme-extras, exit 1 bare) would hide them if copied. The
# existing update.themes / update.icons rows are NOT repointed: they update
# theme/icon-set extras, a different mechanism from the themes.list sync.
#
# Anchoring note (patch 36/40 lesson): the three anchor rows carry raw
# Nerd Font PUA icon glyphs that must not be retyped, so this patch locates
# anchors by their unique dotted key (e.g. "setup.config.xcompose":) and
# asserts the key occurs exactly once, instead of matching the full line.
# The inserted lines themselves contain no glyphs, so they are matched
# exactly on re-run.
#
# Standalone: bash v2/patches/51-search-provider.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "51-search-provider.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "51-search-provider.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Menu rows (Setup > Config + Update) ---
# The python block prints one "patched: ..." line per applied row block
# (or an "already present, skipping" line); output goes through a temp
# file, not straight to $_patch_log, so a trailing info line cannot
# clobber it (patch 50's pattern).
step "Patching theme sync rows into the menu (search provider picker removed by patch 175)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 51 menu edit failed"; }
import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


# No provider table here any more (patch 175): the search-provider picker
# rows are removed, not regenerated. The only row this patch owns in
# Setup > Config is the themes-list row below.

try:
    with open(menu, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, patch 02 must be applied first" % menu)


def parse_menu(raw):
    stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
    stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
    try:
        return json.loads(stripped)
    except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
        _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)


# Theme-row icons (folded in from patch 53): copy the sibling rows' icon
# values from the live menu, never retype a PUA glyph. Sync Themes List
# and Themes list take the Extra Themes palette icon; Sync Theme Icons
# takes the Extra Icons icon.
_menu_parsed = parse_menu("\n".join(lines) + "\n")
_themes_icon = (_menu_parsed.get("update.themes") or {}).get("icon")
_icons_icon = (_menu_parsed.get("update.icons") or {}).get("icon")
if not _themes_icon:
    _die("sibling row update.themes has no icon to copy")
if not _icons_icon:
    _die("sibling row update.icons has no icon to copy")

block_a = [
    '  "setup.config.themes-list": {"icon":' + json.dumps(_themes_icon, ensure_ascii=False) + ',"label":"Themes list",'
    '"action":"hexciri-launch-editor \\"$HOME/.config/hexciri/themes.list\\""},']
block_b = ('  "update.themes-sync": {"icon":' + json.dumps(_themes_icon, ensure_ascii=False) + ',"label":"Sync Themes List",'
           '"action":"hexciri-launch-floating-terminal-with-presentation '
           '\'hexciri theme sync\'"},')
block_c = ('  "update.icons-sync": {"icon":' + json.dumps(_icons_icon, ensure_ascii=False) + ',"label":"Sync Theme Icons",'
           '"action":"hexciri-launch-floating-terminal-with-presentation '
           '\'hexciri icons sync\'"},')


def key_index(key):
    """Index of the line carrying dotted key `key`, or None. Dies if the
    key occurs more than once: the anchor must be unambiguous."""
    hits = [i for i, l in enumerate(lines) if ('"%s":' % key) in l]
    if len(hits) > 1:
        _die('menu key "%s" occurs %d times, refusing to guess' % (key, len(hits)))
    return hits[0] if hits else None


changed = []

# Block A: remove the old search-provider picker rows, keep the themes-list
# row. Old-51 state is header + provider rows + themes-list row; new state
# is just the themes-list row. A header without a themes-list row is a
# half-present tree and dies loud, same as before.
h = key_index("setup.config.search-provider")
t = key_index("setup.config.themes-list")
if h is not None and t is None:
    _die("search provider block is half-present (header=%s themes-list=%s), refusing to guess" % (h, t))
if h is not None:
    if t <= h:
        _die("search provider block is half-present (header=%s themes-list=%s), refusing to guess" % (h, t))
    del lines[h:t]
    changed.append("search provider picker rows removed")
    print("patched: search provider picker rows removed from Setup > Config (bangs replace them)")
    t = key_index("setup.config.themes-list")
if t is not None:
    if lines[t] == block_a[0]:
        print("menu: themes list row already present, skipping")
    else:
        lines[t] = block_a[0]
        changed.append("themes list row (regenerated)")
        print("patched: themes list row in Setup > Config")
else:
    x = key_index("setup.config.xcompose")
    if x is None:
        _die('anchor "setup.config.xcompose" not found in menu jsonc')
    lines[x + 1:x + 1] = block_a
    changed.append("themes list row")
    print("patched: themes list row in Setup > Config")


def insert_after(anchor_key, new_line, label):
    # The new row's own key: if it already exists, never duplicate it.
    # A pre-fold tree (old 51 rows with icon:"") upgrades in place; a
    # row already carrying the icon skips; anything else dies.
    m = re.match(r'\s*"([^"]+)":', new_line)
    new_key = m.group(1)
    i = key_index(new_key)
    if i is not None:
        if lines[i] == new_line:
            print("menu: %s already present, skipping" % label)
            return False
        if '"icon":""' in lines[i]:
            lines[i] = new_line
            changed.append(label + " (icon set)")
            print("patched: %s (icon set)" % label)
            return True
        _die('row "%s" already present with an unexpected icon value, refusing to clobber: %s'
             % (new_key, lines[i].strip()))
    if new_line in lines:
        print("menu: %s already present, skipping" % label)
        return False
    a = key_index(anchor_key)
    if a is None:
        _die('anchor "%s" not found in menu jsonc' % anchor_key)
    lines[a + 1:a + 1] = [new_line]
    changed.append(label)
    print("patched: %s" % label)
    return True


# Blocks B/C: one line each, after their sibling row. The key check
# ("update.themes":) cannot match the new "update.themes-sync": row, the
# closing quote + colon disambiguates.
insert_after("update.themes", block_b, "Sync Themes List row in Update")
insert_after("update.icons", block_c, "Sync Theme Icons row in Update")

with open(menu, "w") as f:
    f.write("\n".join(lines) + "\n")

# --- validation: the jsonc must still parse exactly like the shell parses
# it (patch 02's check). One bad row empties the whole Super+Alt+Space menu.
with open(menu) as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)


def _row(key):
    row = parsed.get(key)
    if row is None:
        _die("menu jsonc missing new row %s" % key)
    return row


if "setup.config.search-provider" in parsed:
    _die("setup.config.search-provider header still present, picker rows were not removed")
for key in parsed:
    if key.startswith("setup.config.search-provider."):
        _die("search provider row %s still present, picker rows were not removed" % key)
themes_row = _row("setup.config.themes-list")
if themes_row.get("action") != 'hexciri-launch-editor "$HOME/.config/hexciri/themes.list"':
    _die("themes list row action is wrong: %r" % themes_row.get("action"))
sync_row = _row("update.themes-sync")
if "hexciri theme sync" not in sync_row.get("action", ""):
    _die("themes sync row does not call hexciri theme sync")
icons_row = _row("update.icons-sync")
if "hexciri icons sync" not in icons_row.get("action", ""):
    _die("icons sync row does not call hexciri icons sync")
# Theme-row icons (folded in from patch 53): must match their siblings.
if sync_row.get("icon") != parsed["update.themes"].get("icon"):
    _die("themes sync row icon does not match sibling update.themes")
if icons_row.get("icon") != parsed["update.icons"].get("icon"):
    _die("icons sync row icon does not match sibling update.icons")
if themes_row.get("icon") != parsed["update.themes"].get("icon"):
    _die("themes list row icon does not match sibling update.themes")
# No duplicate keys: json.loads keeps the last, so count in the raw text.
for key in ["setup.config.themes-list", "update.themes-sync",
            "update.icons-sync"]:
    if raw.count('"%s":' % key) != 1:
        _die('menu key "%s" occurs %d times in the file'
             % (key, raw.count('"%s":' % key)))
print("menu jsonc parses (%d entries, 9 root entries)"
      % (len(parsed),))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'themes list + sync rows patch: %d menu row blocks applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 51: themes list row in Setup > Config, theme/icon sync rows in Update (53 folded in: theme rows carry sibling icons); search provider picker rows removed, bangs replace them (patch 175)"
