#!/usr/bin/env bash
# Unit 43-image-picker-python3: Image-picker list.sh python3 rewrite + emoji grid filtering (upstream PR #19971). (legacy patch 43).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-43}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Image-picker list (unit 43)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Syntax checks: list.sh is bash; the embedded python block compiles;
# Emojis.qml is QML (qmllint warning-only when present).
if [ -f "$FORK_OUT/shell/plugins/image-picker/list.sh" ]; then
  bash -n "$FORK_OUT/shell/plugins/image-picker/list.sh" || die "bash -n failed on patched list.sh"
  python3 - "$FORK_OUT/shell/plugins/image-picker/list.sh" <<'PYEOF' || die "embedded python block in list.sh does not compile"
import re
import sys
src = open(sys.argv[1]).read()
m = re.search(r"python3 -c '(.*?)' \"\$cache_dir\"", src, re.S)
if not m:
    print("embedded python block not found", file=sys.stderr)
    sys.exit(1)
compile(m.group(1), "list.sh python block", "exec")
PYEOF
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/emojis/Emojis.qml" || warn "qmllint reported issues on patched Emojis.qml (missing Quickshell imports also trip it; see output above)"
else
  warn_once qmllint-missing "qmllint not found (intentionally not in PATH), skipping QML parse checks"
fi
info "  image-picker-python3: list.sh resolves in one python3 pass, emoji grid binds to filteredEmojis (PR #19971)"
