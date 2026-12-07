#!/usr/bin/env bash
# Unit 98-fingerprint-management: Fingerprint management: saved prints, rename/verify/remove, unlock + sudo switches (upstream PR #20348 rework onto 97). (legacy patch 98).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py), except where unit.toml records a
# deliberate Wave 3 adaptation; run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-98}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Fingerprint management: saved prints, rename/verify/remove, unlock + sudo switches (unit 98)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint" || die "bash -n failed on bin/hexciri-setup-security-fingerprint"
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint-enroll" || die "bash -n failed on bin/hexciri-setup-security-fingerprint-enroll"
bash -n "$FORK_OUT/bin/hexciri-remove-security-fingerprint" || die "bash -n failed on bin/hexciri-remove-security-fingerprint"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/default/i18n/en/shell.json" || die "JSON invalid after edit: default/i18n/en/shell.json"
# The three new .py files: syntax only for manage.py (it needs gi + a
# live fprintd/D-Bus, neither present here); sudo_pam + names get the
# upstream fixture behaviour run against temp files, no root needed.
for _py in default/fingerprint/manage.py default/fingerprint/names.py default/fingerprint/sudo_pam.py; do
  python3 -c "import py_compile,sys; py_compile.compile(sys.argv[1], cfile='/tmp/hexciri98-pycheck.pyc', doraise=True)" "$FORK_OUT/$_py" || die "py_compile failed on $_py"
done
rm -f /tmp/hexciri98-pycheck.pyc
# EnrollmentModel.js: node --check plus the 97 assertions and the 98
# additions (configured + selected events, shared retryText).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "node --check failed on EnrollmentModel.js"
  node -e '
const fs = require("fs");
// Upstream does not export retryText (QML exposes every top-level
// function of an imported .js file), so load the file as a function
// body and pull the top-level names out instead of require()ing it.
const m = new Function(fs.readFileSync(process.argv[1], "utf8") + "; return { FINGERS, STEPS, parseEvent, failureKind, progress, suggestFinger, retryText };")();
const eq = (a, b, w) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(w + ": got " + JSON.stringify(a) + ", want " + JSON.stringify(b)); };
eq(m.parseEvent("configured"), {kind:"configured",value:""}, "configured is a bare event");
eq(m.parseEvent("selected any"), {kind:"selected",value:"any"}, "verify-any selects");
eq(m.parseEvent("selected right-thumb"), {kind:"selected",value:"right-thumb"}, "a saved finger selects");
eq(m.parseEvent("selected nose"), null, "an unknown finger never selects");
eq(m.parseEvent("stage 4"), {kind:"stage",value:4}, "a touch is a count");
eq(m.parseEvent("step <img src=x>"), null, "an unknown step is dropped");
eq(m.failureKind("no-match"), "line", "a failed verify is explained on the panel");
eq(m.failureKind("packages"), "log", "a failed install opens the log");
eq(m.failureKind("platform"), "terminal", "a reader its platform keeps off goes to the terminal setup");
const I18n = { t: (k) => k };
eq(m.retryText("short", I18n), "fingerprint.retryShort", "short retry text");
eq(m.retryText("center", I18n), "fingerprint.retryCenter", "center retry text");
eq(m.retryText("lift", I18n), "fingerprint.retryLift", "lift retry text");
eq(m.retryText("fast", I18n), "fingerprint.retryFast", "fast retry text");
eq(m.retryText("nomatch", I18n), "fingerprint.retryNoMatch", "no-match retry text");
eq(m.retryText("again", I18n), "fingerprint.retryAgain", "plain retry text");
eq(m.retryText("sideways", I18n), "", "an unknown hint reads as no retry text");
eq(m.progress("enroll", 6, 12), 0.5, "the print fills with the touches");
eq(m.suggestFinger([]), "right-index-finger", "the first finger is the right index");
eq(m.suggestFinger(m.FINGERS), "", "ten enrolled fingers leave none to register");
console.log("fingerprint management event model: 20 assertions passed");
' "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "EnrollmentModel.js assertions failed"
else
  warn "node not found, skipping EnrollmentModel.js checks"
fi

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  fingerprint management: saved prints, rename/verify/remove, unlock + sudo switches (PR #20348 rework onto 97)"
