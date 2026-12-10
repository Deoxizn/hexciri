#!/usr/bin/env bash
# Unit 198-printer-cups-uri: fix unit 197's CUPS URI (found live by
# OpenCode on Devi's PC 2026-12-09). ipptool 2.4.21 rejects the
# percent-encoded Unix-socket URI ipp://%2Frun%2Fcups%2Fcups.sock/ with
# Bad URI, so status.py can never read printer state and the panel
# service crash-loops. The replacement ipp://localhost/ipp/print is the
# exact URI OpenCode verified live. Edits the mirrored status.py in the
# fork-out; unit 197's files/ payload is untouched.
#
# The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-198}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Fixing printer panel CUPS URI for ipptool 2.4.21 (unit 198)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Validate the patched file: the new TCP localhost URI is present, the old
# percent-encoded socket URI is gone, and the file still compiles.
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 198 validation failed"
import py_compile
import sys

out = sys.argv[1]
path = out + "/shell/plugins/panels/printer/status.py"
with open(path, encoding="utf-8") as f:
    src = f.read()
assert 'CUPS_URI = "ipp://localhost/ipp/print"' in src, "status.py: new TCP localhost URI missing"
assert "ipp://%2Frun%2Fcups%2Fcups.sock/" not in src, "status.py: old socket URI still present"
assert "TCP localhost:631 cannot" not in src, "status.py: old comment still present"
assert "ipptool 2.4.21 rejects the percent-encoded Unix-socket URI" in src, "status.py: new comment missing"
py_compile.compile(path, doraise=True)
print("status.py: TCP localhost URI present, socket URI gone, compiles clean")
PYEOF
info "  printer panel: CUPS URI now ipp://localhost/ipp/print (ipptool 2.4.21 fix)"
