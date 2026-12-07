#!/usr/bin/env bash
# Hexciri fork patch 157: menu search ranking + icon ink centering
# (upstream #21612 03326da, #10457 6d8bbe6, #21214 f95ebf6).
#
# What upstream does:
# - #21612: an entry marked "important": true takes one point off its
#   search score, enough to beat every equal match and never a better one.
#   Update > Omarchy is the first.
# - #10457: app word prefixes score as label prefixes (just under): typing
#   "chro" finds Google Chrome over Setup > Chrome, while "vi" still puts
#   Vim above Document Viewer.
# - #21214: centre menu icons by their ink, not their advance (Nerd Font
#   glyphs overhang to the right): a TextMetrics + Translate on the icon
#   text, measured large as OpticalGlyph does.
#
# Fork evaluation:
# - PORTED whole, renamed update.omarchy -> update.hexciri (label Hexciri).
#   Fork adaptations in MenuModel.js: the fork has no `ctrl` field, so
#   `important` is added after the `alt` line in normalizeItem and in the
#   root item (which ends with `alt: ""`), not after `ctrl`. The
#   hexciri-menu.jsonc field doc comment and the update.hexciri
#   "important":true row land as upstream wrote them, renamed.
# - SKIPPED: docs/menu.md (not in FORK_OUT) and tests.
#
# Standalone: bash v2/patches/157-menu-search-ink.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "157-menu-search-ink.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "157-menu-search-ink.sh: $1" >&2; exit 1; }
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

step "Porting upstream edits (menu-search-ink)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 157 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/menu/MenuModel.js',
     '    alt: value.alt || ""\n  }\n}', '    alt: value.alt || "",\n    important: value.important === true\n  }\n}',
     'MenuModel: normalizeItem carries important'),
    ('shell/plugins/menu/MenuModel.js',
     '    nextItems.root = { id: "root", parent: "", kind: "menu", icon: "", iconFont: "", label: (typeof rootLabel === "string" && rootLabel) ? rootLabel : "Go", title: "", target: "", description: "", aliases: [], searchTerms: [], when: "", checked: "", disabled: "", action: "", provider: "", alt: "" }', '    nextItems.root = { id: "root", parent: "", kind: "menu", icon: "", iconFont: "", label: (typeof rootLabel === "string" && rootLabel) ? rootLabel : "Go", title: "", target: "", description: "", aliases: [], searchTerms: [], when: "", checked: "", disabled: "", action: "", provider: "", alt: "", important: false }',
     'MenuModel: root item defaults important false'),
    ('shell/plugins/menu/MenuModel.js',
     'function termInSearchWords(term, text) {\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n', 'function termInSearchWords(term, text) {\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n\nfunction termPrefixesWord(term, text) {\n  if (!term) return false\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i].indexOf(term) === 0) return true\n  }\n  return false\n}\n',
     'MenuModel: termPrefixesWord'),
    ('shell/plugins/menu/MenuModel.js',
     '  else if (label.indexOf(needle) === 0) score = 10\n  else if (label.indexOf(needle) >= 0) score = 30', '  else if (label.indexOf(needle) === 0) score = 10\n  // "chro" in "Google Chrome" is a word prefix, not a label prefix, so it\n  // would otherwise score as a contains-match and lose to Setup > Chrome.\n  // Just under a label prefix, so "vi" still puts Vim above Document Viewer.\n  else if (entry.kind === "app" && termPrefixesWord(needle, label)) score = 12\n  else if (label.indexOf(needle) >= 0) score = 30',
     'MenuModel: word-prefix score 12 tier'),
    ('shell/plugins/menu/MenuModel.js',
     '  if (entry.kind === "app") score -= 5\n\n  // Within a tier, a shallower entry wins', '  if (entry.kind === "app") score -= 5\n\n  // An important entry wins ties with equal matches, never a better match.\n  if (entry.important) score -= 1\n\n  // Within a tier, a shallower entry wins',
     'MenuModel: important entries win search ties'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  //   iconFont       font family used for the icon glyph, when it differs from the menu font\n', '  //   iconFont       font family used for the icon glyph, when it differs from the menu font\n  //   important      true ranks this entry above others matching a search equally well\n',
     'hexciri-menu.jsonc: document the important field'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  "update.hexciri": {"icon":"\uf303","iconFont":"JetBrainsMono Nerd Font","label":"Hexciri","action":"hexciri-launch-floating-terminal-with-presentation hexciri-update"},', '  "update.hexciri": {"icon":"\uf303","iconFont":"JetBrainsMono Nerd Font","label":"Hexciri","important":true,"action":"hexciri-launch-floating-terminal-with-presentation hexciri-update"},',
     'hexciri-menu.jsonc: Update > Hexciri is important'),
    ('shell/plugins/menu/Menu.qml',
     '                anchors.left: parent.left\n                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(8)\n                y: contentColumn.y + labelText.y + (labelText.height - height) / 2\n              }', '                anchors.left: parent.left\n                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(8)\n                y: contentColumn.y + labelText.y + (labelText.height - height) / 2\n\n                // Nerd Font icons overhang their advance to the right, so centre\n                // the ink instead, measured large as OpticalGlyph does.\n                TextMetrics {\n                  id: iconMetrics\n                  font.family: iconText.font.family\n                  font.pixelSize: iconText.font.pixelSize * 100\n                  text: iconText.text\n                }\n                transform: Translate {\n                  x: Math.round((iconMetrics.advanceWidth / 2 - (iconMetrics.tightBoundingRect.x + iconMetrics.tightBoundingRect.width / 2)) / 100)\n                }\n              }',
     'Menu.qml: centre menu icons by their ink'),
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
print("patch 157: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
grep -q 'termPrefixesWord' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js lost termPrefixesWord"
grep -q 'important' "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js lost important"
grep -q '"important":true' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "hexciri-menu.jsonc lost important on update.hexciri"
grep -q 'iconMetrics' "$FORK_OUT/shell/plugins/menu/Menu.qml" || die "Menu.qml lost the icon ink centering"
node --check "$FORK_OUT/shell/plugins/menu/MenuModel.js" || die "MenuModel.js fails node --check"
printf 'menu search ink patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 157: menu search ranking + icon ink centering (docs/tests skipped)"
