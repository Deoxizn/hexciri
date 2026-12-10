#!/usr/bin/env bash
# Unit 194-drop-in-icons: let third-party apps ship drop-in themed icons
# (upstream PR #22264). A package installs <icon name>.svg.tpl or .svg
# under /usr/share/hexciri-icons/<set>/ (or a local install under
# $XDG_DATA_HOME/hexciri-icons/<set>/) and the icons are drawn in the
# theme's colors like the built-in ones. Drop-ins rank below the built-in
# set and above nothing else: built-in icons can't be shadowed by a
# package, ~/.config/hexciri/icons/<set>/ still overrides everything,
# and the `original` set ignores drop-ins. AppLibrary runs
# hexciri-theme-set-icons --if-changed when desktop entries change, so
# newly installed or removed drop-ins apply without redrawing on
# unrelated package changes.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-194}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding third-party drop-in themed icons (unit 194)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax-check the edited files: bash -n for the script, brace/paren/
# bracket balance for the QML (no qmllint in this env).
bash -n "$FORK_OUT/bin/hexciri-theme-set-icons" || die "bash -n failed on patched bin/hexciri-theme-set-icons"
python3 - "$FORK_OUT/shell/services/AppLibrary.qml" <<'PYEOF' || die "delimiter balance failed on patched shell/services/AppLibrary.qml"
import sys
s = open(sys.argv[1]).read()
for a, b in (("{", "}"), ("(", ")"), ("[", "]")):
    assert s.count(a) == s.count(b), "%s %d != %s %d" % (a, s.count(a), b, s.count(b))
PYEOF
info "  drop-in icons: packages can ship themed icons under hexciri-icons/<set>/"
