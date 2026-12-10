#!/usr/bin/env bash
# Unit 193-emoji-picker-symbols: symbols like € and → join the emoji
# picker (upstream PR #22263). A second list, symbols.json (371 entries,
# { e, k } shape, delivered verbatim from the PR head via files/), is
# loaded beside emojis.json and appended after the emojis in search
# results; the grid-cell text takes the selected colour under the cursor.
# The search placeholder and the plugin description mention symbols.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-193}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding symbols to the emoji picker (unit 193)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Validate the delivered symbols.json (mirrored by apply.sh before
# run.sh) and the edited files. QML is brace-balance checked only: no
# qmllint or quickshell in this environment.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 193 validation failed"
import json
import sys

out = sys.argv[1]
with open(out + "/shell/plugins/emojis/symbols.json", encoding="utf-8") as f:
    data = json.load(f)
assert isinstance(data, list) and len(data) == 371, "symbols.json: want 371 entries, got %r" % (len(data) if isinstance(data, list) else type(data))
assert all(set(x.keys()) == {"e", "k"} for x in data), "symbols.json: entries must be { e, k }"
assert any(x["e"] == "\u20ac" for x in data), "symbols.json: no euro entry"
assert any(x["e"] == "\u2192" for x in data), "symbols.json: no right-arrow entry"
with open(out + "/shell/plugins/emojis/Emojis.qml", encoding="utf-8") as f:
    qml = f.read()
for anchor in ("property var symbols: []",
               "function loadSymbols(raw)",
               "symbols.json",
               "color: parent.hasCursor ? root.selectedText : root.foreground"):
    assert anchor in qml, "Emojis.qml: missing anchor %r" % anchor
assert qml.count("{") == qml.count("}"), "Emojis.qml: brace imbalance %d vs %d" % (qml.count("{"), qml.count("}"))
assert qml.count("(") == qml.count(")"), "Emojis.qml: paren imbalance"
with open(out + "/shell/plugins/emojis/manifest.json", encoding="utf-8") as f:
    manifest = json.load(f)
assert manifest["description"] == "Search, copy, and type emojis and symbols", "manifest description not updated"
with open(out + "/default/i18n/en/shell.json", encoding="utf-8") as f:
    i18n = json.load(f)
assert i18n["emojis.search"] == "Search emojis and symbols\u2026", "emojis.search not updated"
print("symbols.json: 371 entries, { e, k } shape, euro + arrow present")
print("Emojis.qml: symbols anchors present, braces balanced")
PYEOF
info "  emoji picker: 371 symbols searchable beside emojis"
