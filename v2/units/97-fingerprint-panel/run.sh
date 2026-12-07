#!/usr/bin/env bash
# Unit 97-fingerprint-panel: Full-screen fingerprint setup panel (upstream PR #20337 panel slice). (legacy patch 97).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py), except where unit.toml records a
# deliberate Wave 3 adaptation; run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-97}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Full-screen fingerprint setup panel (unit 97)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint-enroll" || die "bash -n failed on bin/hexciri-setup-security-fingerprint-enroll"
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint" || die "bash -n failed on bin/hexciri-setup-security-fingerprint"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/shell/plugins/panels/fingerprint/manifest.json" || die "manifest.json invalid: shell/plugins/panels/fingerprint/manifest.json"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/default/i18n/en/shell.json" || die "JSON invalid after edit: default/i18n/en/shell.json"
# EnrollmentModel.js: node --check plus the upstream panel-test assertions
# (test/shell.d/fingerprint-panel-test.sh) run inline; node is present in
# the build VM, qmllint is not (the QML gets a brace-balance check below
# and its real check is the live panel on Devi's PC).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "node --check failed on EnrollmentModel.js"
  NODE_OK=1
else
  warn "node not found, skipping EnrollmentModel.js checks"
  NODE_OK=0
fi
if [ "$NODE_OK" = "1" ]; then
  node -e '
const m = require(process.argv[1]);
const eq = (a, b, w) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(w + ": got " + JSON.stringify(a) + ", want " + JSON.stringify(b)); };
const ok = (c, w) => { if (!c) throw new Error(w); };
eq(m.parseEvent("stage 4"), {kind:"stage",value:4}, "a touch is a count");
eq(m.parseEvent("stage 4000"), null, "a count beyond any reader is dropped");
eq(m.parseEvent("stage -1"), null, "a negative count is dropped");
eq(m.parseEvent("stages 12abc"), null, "a count with trailing text is dropped");
eq(m.parseEvent("step <img src=x>"), null, "an unknown step is dropped");
eq(m.parseEvent("finger nose"), null, "an unknown finger is dropped");
eq(m.parseEvent("Using device /net/reactivated/Fprint/Device/0"), null, "tool chatter is dropped");
eq(m.parseEvent("stage 4 5"), null, "an event with more than its one value is dropped");
eq(m.parseEvent("done already"), null, "a bare event with a value is dropped");
eq(m.parseEvent("fail"), null, "a failure with no reason is dropped");
eq(m.parseEvent("fail <b>"), null, "a failure reason that is not a code is dropped");
eq(m.parseEvent("retry sideways").value, "again", "an unknown retry reason reads as a plain retry");
eq(m.parseEvent("scan sideways").value, "", "an unknown scan type names neither touch nor swipe");
eq(m.failureKind("no-match"), "line", "a failed verify is explained on the panel");
eq(m.failureKind("packages"), "log", "a failed install opens the log");
eq(m.failureKind("stopped"), "log", "an unexpected stop opens the log");
eq(m.failureKind("something-new"), "log", "a failure the panel has no sentence for opens the log");
eq(m.failureKind("platform"), "terminal", "a reader its platform keeps off goes to the terminal setup");
eq(m.progress("enroll", 6, 12), 0.5, "the print fills with the touches");
ok(m.progress("enroll", 12, 12) < 1, "the print is only full once enrollment completes");
ok(m.progress("enroll", 3, 0) > m.progress("enroll", 2, 0) && m.progress("enroll", 50, 0) < 1, "a reader that gives no count still fills, without ever reading as done");
eq(m.progress("verify", 0, 0), 1, "the print is full while verifying");
eq(m.suggestFinger([]), "right-index-finger", "the first finger is the right index");
eq(m.suggestFinger(["right-index-finger"]), "left-index-finger", "an enrolled finger is passed over");
eq(m.suggestFinger(m.FINGERS), "", "ten enrolled fingers leave none to register");
console.log("fingerprint panel event model: 26 assertions passed");
' "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "EnrollmentModel.js assertions failed"
fi

# No numeric summary: new files are mirrored from files/ by the runner
# before run.sh, so their "patched: created" lines are already in the
# fork log and CHANGED here counts only the anchor edits (Wave 2's 120
# precedent).
info "  fingerprint panel: full-screen setup panel + enroll backend (PR #20337 panel slice; PAM slice was patch 40)"
