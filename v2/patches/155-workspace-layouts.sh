#!/usr/bin/env bash
# Hexciri fork patch 155: cycle workspace layouts as tiling, floating,
# scrolling (upstream #20769, 70858c1).
#
# What upstream does: Super + L goes tiling -> floating -> scrolling (was
# tiling -> scrolling -> floating); the Workspace Layout menu and the dock's
# layout menu list them in that order.
#
# Fork evaluation:
# - PORTED whole, renamed: the three layout bins (summaries, args, usage
#   lines, target regex, back/next case swaps), the menu.json and
#   hexciri-menu.jsonc row order, and the DockWindow.qml layout menu model.
#   The back/next cases swap as one edit: the old back block and the new
#   next block are the same text, so separate edits would collide.
# - SKIPPED: default/agents/skills/omarchy/hyprland.md (not in FORK_OUT),
#   manual/04-navigation.md and 07-hotkeys.md (not in FORK_OUT), tests.
#
# Standalone: bash v2/patches/155-workspace-layouts.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "155-workspace-layouts.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "155-workspace-layouts.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %%s\n' "$rel" >>"$_patch_log"
}
# Replace a whole file from stdin; idempotent via content compare (a missing
# file is created). Used only where upstream rewrote the file end to end.
replace_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ] && cmp -s "$tmp" "$dest"; then
    printf '%%s: already present, skipping\n' "$rel" >>"$_patch_log"
    rm -f "$tmp"
    return 0
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: replaced %%s\n' "$rel" >>"$_patch_log"
}

step "Porting upstream edits (workspace-layouts)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 155 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('bin/hexciri-hyprland-workspace-layout-current',
     '# omarchy:summary=Print the layout of a workspace: dwindle, scrolling, or floating', '# omarchy:summary=Print the layout of a workspace: dwindle, floating, or scrolling',
     'layout-current: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, scrolling, or floating', '# omarchy:summary=Show or set the layout of workspaces without one of their own: dwindle, floating, or scrolling',
     'layout-default: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     '# omarchy:args=[dwindle|scrolling|floating]', '# omarchy:args=[dwindle|floating|scrolling]',
     'layout-default: args order'),
    ('bin/hexciri-hyprland-workspace-layout-default',
     'echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|scrolling|floating]" >&2', 'echo "Usage: hexciri-hyprland-workspace-layout-default [dwindle|floating|scrolling]" >&2',
     'layout-default: usage order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     '# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts, or set one', '# omarchy:summary=Cycle the current active workspace through the dwindle, floating, and scrolling layouts, or set one',
     'layout-toggle: summary order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     '# omarchy:args=[back|dwindle|scrolling|floating]', '# omarchy:args=[back|dwindle|floating|scrolling]',
     'layout-toggle: args order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'if [[ ! $TARGET =~ ^(next|back|dwindle|scrolling|floating)$ ]]; then', 'if [[ ! $TARGET =~ ^(next|back|dwindle|floating|scrolling)$ ]]; then',
     'layout-toggle: target regex order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|scrolling|floating]" >&2', 'echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|floating|scrolling]" >&2',
     'layout-toggle: usage order'),
    ('bin/hexciri-hyprland-workspace-layout-toggle',
     'if [[ $TARGET == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac', 'if [[ $TARGET == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac',
     'layout-toggle: cycle order is dwindle, floating, scrolling'),
    ('default/i18n/en/menu.json',
     '  "appearance.workspace-layout.scrolling": {\n    "label": "Scrolling"\n  },\n  "appearance.workspace-layout.floating": {\n    "label": "Floating"\n  },', '  "appearance.workspace-layout.floating": {\n    "label": "Floating"\n  },\n  "appearance.workspace-layout.scrolling": {\n    "label": "Scrolling"\n  },',
     'menu.json: layout order floating before scrolling'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},\n  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},', '  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},\n  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},',
     'hexciri-menu.jsonc: layout rows floating before scrolling'),
    ('shell/plugins/dock/DockWindow.qml',
     'model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")], ["floating", Commons.I18n.t("dock.layoutFloating")]]', 'model: [["dwindle", Commons.I18n.t("dock.layoutTiling")], ["floating", Commons.I18n.t("dock.layoutFloating")], ["scrolling", Commons.I18n.t("dock.layoutScrolling")]]',
     'DockWindow: layout menu order'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 155: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'dwindle) NEW_MODE=floating' "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "toggle lost dwindle->floating"
grep -q 'floating) NEW_MODE=scrolling' "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "toggle lost floating->scrolling"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-toggle" || die "layout-toggle fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-default" || die "layout-default fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-hyprland-workspace-layout-current" || die "layout-current fails bash -n"
printf 'workspace layouts patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 155: workspace layout cycle order dwindle, floating, scrolling (docs/skill/tests skipped)"
