#!/usr/bin/env bash
# Unit 233-multi-user-login: Stage 1-4 Omarchy multi-user login stack
# (#24764 core, #26189 isolation, #26226 login monitors, #26187 Add User panel).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-233}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

CHANGED=0
step "Applying multi-user login stack (unit 233)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  [ -f "$_b" ] || continue
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  case "$(cat "$_PY_OUT")" in
    *patched:*) CHANGED=1 ;;
  esac
  rm -f "$_PY_OUT"
done
unset _b

# Ensure executable bits on staged scripts (push-files strips exec bits).
for _f in "$FORK_OUT"/bin/hexciri-login-* "$FORK_OUT"/bin/hexciri-user-* "$FORK_OUT/default/migrate/sudo" "$FORK_OUT/install/helpers/user-prompts.sh"; do
  [ -f "$_f" ] || continue
  chmod 755 "$_f"
  bash -n "$_f" || unit_die "$UNIT_ID" "bash -n failed: $_f"
done
unset _f

for _f in "$FORK_OUT/bin/hexciri" "$FORK_OUT/bin/hexciri-menu-input" "$FORK_OUT/bin/hexciri-migrate" "$FORK_OUT/bin/hexciri-system" "$FORK_OUT/bin/hexciri-system-login" "$FORK_OUT/default/splash/greeter"; do
  bash -n "$_f" || unit_die "$UNIT_ID" "bash -n failed: $_f"
done
unset _f

bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh fails bash -n after unit 233 edits"

if command -v luac >/dev/null 2>&1; then
  luac -p "$FORK_OUT/default/splash/greeter.lua" || unit_die "$UNIT_ID" "greeter.lua syntax failed"
  luac -p "$FORK_OUT/default/hypr/monitor-login.lua" || unit_die "$UNIT_ID" "monitor-login.lua syntax failed"
  luac -p "$FORK_OUT/default/hypr/toggles.lua" || unit_die "$UNIT_ID" "toggles.lua syntax failed"
fi

for _j in "$FORK_OUT/default/i18n/en/cli.json" "$FORK_OUT/default/i18n/en/menu.json" "$FORK_OUT/default/i18n/en/shell.json" "$FORK_OUT/config/shell.json" "$FORK_OUT/shell/plugins/panels/people/manifest.json" "$FORK_OUT/shell/plugins/panels/adduser/manifest.json"; do
  python3 -c "import json,sys; json.load(open(sys.argv[1]))" "$_j" || unit_die "$UNIT_ID" "invalid JSON: $_j"
done
unset _j

# Check balanced braces across edited/added QML files.
python3 - "$FORK_OUT/default/splash/ui/greeter.qml" "$FORK_OUT/default/splash/ui/Splash.qml" "$FORK_OUT/shell/plugins/lock/Service.qml" "$FORK_OUT/shell/plugins/menu/Menu.qml" "$FORK_OUT/shell/plugins/panels/people/Panel.qml" "$FORK_OUT/shell/plugins/panels/adduser/Panel.qml" "$FORK_OUT/shell/plugins/panels/adduser/Vault.qml" "$FORK_OUT/shell/Ui/TextField.qml" <<'PY' || unit_die "$UNIT_ID" "QML brace balance check failed"
import sys
for path in sys.argv[1:]:
    text = open(path).read()
    depth = 0
    in_str = None
    esc = False
    i = 0
    while i < len(text):
        c = text[i]
        nxt = text[i+1:i+2]
        if in_str:
            if esc:
                esc = False
            elif c == "\\":
                esc = True
            elif c == in_str:
                in_str = None
        else:
            if c == "/" and nxt == "/":
                while i < len(text) and text[i] != "\n":
                    i += 1
                continue
            if c == "/" and nxt == "*":
                end = text.find("*/", i + 2)
                if end == -1:
                    sys.exit(f"unterminated block comment in {path}")
                i = end + 2
                continue
            if c in ('"', "'", "`"):
                in_str = c
            elif c == "{":
                depth += 1
            elif c == "}":
                depth -= 1
                if depth < 0:
                    sys.exit(f"negative brace depth in {path}")
        i += 1
    if depth != 0:
        sys.exit(f"unbalanced braces (depth={depth}) in {path}")
PY

# Preserve unit 180/207 fingerprint hint and unit 179/180 PAM invariants.
grep -Fq 'Press Enter on an empty password to use the fingerprint reader' "$FORK_OUT/default/splash/ui/greeter.qml" \
  || unit_die "$UNIT_ID" "unit 207 fingerprint hint missing from greeter.qml"
grep -Fq 'pam_permit.so' "$FORK_OUT/etc/pam.d/greetd-greeter" \
  || unit_die "$UNIT_ID" "unit 179 pam_permit.so missing from greetd-greeter"
grep -Fq '/usr/share/hexciri/bin/hexciri-login-monitors' "$FORK_OUT/etc/pam.d/greetd-greeter" \
  || unit_die "$UNIT_ID" "Stage 3 hexciri-login-monitors missing from greetd-greeter"
grep -Fq 'hexciri-greeter-fingerprint-skip' "$FORK_OUT/etc/pam.d/hexciri-login" \
  || unit_die "$UNIT_ID" "unit 180 fingerprint skip gate missing from hexciri-login"

# Verify sudoers syntax and Hexciri binary paths.
grep -Fq '/usr/share/hexciri/bin/hexciri-login-match' "$FORK_OUT/etc/sudoers.d/hexciri-login" \
  || unit_die "$UNIT_ID" "sudoers missing /usr/share/hexciri/bin/hexciri-login-match"
if command -v visudo >/dev/null 2>&1; then
  visudo -cf "$FORK_OUT/etc/sudoers.d/hexciri-login" >/dev/null || unit_die "$UNIT_ID" "visudo failed on etc/sudoers.d/hexciri-login"
fi

# No stale omarchy paths leaked into unit 233's new files (metadata tags allowed).
if grep -RInE '/usr/(share|bin)/omarchy|/etc/omarchy|/var/lib/omarchy|/run/(lock/)?omarchy|omarchy-(login|user)|\.omarchy-' \
  "$FORK_OUT"/bin/hexciri-login-* "$FORK_OUT"/bin/hexciri-user-* "$FORK_OUT/etc/sudoers.d/hexciri-login" \
  "$FORK_OUT/etc/systemd/system/hexciri-greetd@.service" "$FORK_OUT/etc/systemd/system/hexciri-login-select.service" \
  "$FORK_OUT/etc/systemd/system/sysinit.target.d/10-hexciri-login-select.conf" \
  "$FORK_OUT/etc/tmpfiles.d/hexciri-people.conf" "$FORK_OUT/shell/plugins/panels/people" "$FORK_OUT/shell/plugins/panels/adduser" 2>/dev/null \
  | grep -v '^.*:# omarchy:' | grep -q .; then
  unit_die "$UNIT_ID" "omarchy path/command leaked into unit 233 files"
fi

# Unit test AddUserModel.js if node is available.
if command -v node >/dev/null 2>&1; then
  node -e '
    const assert = require("assert");
    const m = require(process.argv[1]);
    assert.deepStrictEqual(m.parseEvent("hello encrypted"), { kind: "hello", value: "encrypted" });
    assert.deepStrictEqual(m.parseEvent("ask 3"), { kind: "ask", value: 3 });
    assert.deepStrictEqual(m.parseEvent("done"), { kind: "done", value: "" });
    assert.strictEqual(m.parseEvent("bogus foo"), null);
    assert.strictEqual(m.stepProgress("key"), 0.7);
    assert.strictEqual(m.sanitizeUsername("12Alice!"), "alice");
    assert.strictEqual(m.validDemoScenario("disklock"), "disklock");
    assert.strictEqual(m.validDemoScenario("nope"), "");
  ' "$FORK_OUT/shell/plugins/panels/adduser/AddUserModel.js" || unit_die "$UNIT_ID" "AddUserModel.js unit test failed"
fi

if [ "$CHANGED" = "1" ]; then
  info "  multi-user-login: staged and verified"
else
  info "  multi-user-login: already present, skipping"
fi
