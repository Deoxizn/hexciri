#!/usr/bin/env bash
# Unit 197-printer-panel: printer status, supply levels, and the print
# queue in the tray's drawer (upstream PR #21769). The widget shows only
# while a printer is set up (printcap has queues) and starts nothing
# before that. The plugin files land verbatim from the PR head via
# files/ (Hexciri renames applied); block00.py edits the default bar
# layout (tray section), the i18n keys, the Firefox/Zen "? query" search
# handling in hexciri-launch-browser, and the two plugin READMEs.
# block01.py ports the upstream migration inline into install.sh (the
# fork runs no upstream migrations): existing bars get the widget in
# the tray, a community Printer plugin entry is replaced or removed so
# no bar ends up with two, and the panel's runtime deps are installed.
# block02.py fixes the bar-widget facade (found live by OpenCode
# 2026-12-09): the scoped shell Nyxiri's bar hands widgets only
# exposes a narrow proxy for five services, and hexciri.printer /
# hexciri.battery were not in it, so firstPartyServiceFor returned
# null and the widget hid. block02 adds both ids to the allowlists and
# extends the proxy with the properties/methods the printer and power
# panels read. Folded into 197 per Devi 2026-12-09 (no new units for
# fixes); MANIFEST is unchanged.
# block03.py fixes the CUPS URI in the mirrored status.py (found live by
# OpenCode 2026-12-09): ipptool 2.4.21 rejects the percent-encoded
# Unix-socket URI with Bad URI. Folded from unit 198-printer-cups-uri
# per Devi 2026-12-09 (consolidate fix-units into the original unit);
# unit 198 is deleted and the MANIFEST no longer lists it.
#
# The unit edits install.sh at runtime (181/183 precedent): the edits
# are NOT folded into the committed install.sh.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-197}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Adding the printer panel to the tray's drawer (unit 197)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# The install.sh edit must stay valid bash.
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
bash -n "$FORK_OUT/bin/hexciri-launch-browser" || die "bash -n failed on patched bin/hexciri-launch-browser"
# Validate the delivered plugin files and the edited files. QML is
# brace-balance checked only: no qmllint or quickshell in this env.
python3 - "$FORK_OUT" "$INSTALLER_DIR" <<'PYEOF' || die "unit 197 validation failed"
import json
import re
import sys

out, inst = sys.argv[1], sys.argv[2]

with open(out + "/shell/plugins/panels/printer/manifest.json", encoding="utf-8") as f:
    manifest = json.load(f)
assert manifest["id"] == "hexciri.printer", "manifest id: %r" % manifest["id"]
assert manifest["kinds"] == ["service", "bar-widget"], "manifest kinds: %r" % manifest["kinds"]
assert manifest["entryPoints"] == {"service": "Service.qml", "barWidget": "Panel.qml"}, "manifest entryPoints"
assert manifest["barWidget"]["defaultSection"] == "tray", "manifest defaultSection is not tray"

for name in ("Panel.qml", "Service.qml"):
    with open(out + "/shell/plugins/panels/printer/" + name, encoding="utf-8") as f:
        qml = f.read()
    # omarchyPath is the fork's QML property name (dropbox does the same);
    # every other omarchy reference must be gone.
    stripped = qml.replace("omarchyPath", "")
    assert "omarchy" not in stripped.lower(), "%s: leftover omarchy ref" % name
    # Service.qml never names its own id (it builds paths from the plugin
    # dir); only the panel names hexciri.printer.
    if name == "Panel.qml":
        assert "hexciri.printer" in qml, "%s: missing hexciri.printer" % name
    assert qml.count("{") == qml.count("}"), "%s: brace imbalance" % name
    assert qml.count("(") == qml.count(")"), "%s: paren imbalance" % name
    assert qml.count("[") == qml.count("]"), "%s: bracket imbalance" % name

with open(out + "/shell/plugins/panels/printer/Service.qml", encoding="utf-8") as f:
    svc = f.read()
assert 'Quickshell.env("HEXCIRI_PATH")' in svc, "Service.qml: HEXCIRI_PATH env missing"
assert "hexciri-notification-send" in svc, "Service.qml: hexciri-notification-send missing"
assert "hexciri-launch-browser" in svc, "Service.qml: hexciri-launch-browser missing"

with open(out + "/config/shell.json", encoding="utf-8") as f:
    shell = json.load(f)
tray = shell["bar"]["layout"].get("tray", [])
assert any((e.get("id") if isinstance(e, dict) else e) == "hexciri.printer" for e in tray), "shell.json: tray lacks hexciri.printer"

with open(out + "/default/i18n/en/shell.json", encoding="utf-8") as f:
    i18n = json.load(f)
printer_keys = [k for k in i18n if k.startswith("printer.")]
assert len(printer_keys) == 61, "i18n: want 61 printer.* keys, got %d" % len(printer_keys)
assert i18n["printer.title"] == "Printer", "i18n printer.title"
assert i18n["printer.resume"] == "Resume printer", "i18n printer.resume"

with open(out + "/bin/hexciri-launch-browser", encoding="utf-8") as f:
    lb = f.read()
assert '--search "$query"' in lb, "launch-browser: --search transform missing"
assert "firefox.desktop" in lb and "zen.desktop" in lb, "launch-browser: Firefox/Zen guard missing"

with open(out + "/shell/shell.qml", encoding="utf-8") as f:
    shell_qml = f.read()
assert '"hexciri.printer", "hexciri.battery"' in shell_qml, "shell.qml: facade lists lack printer/battery"
assert shell_qml.count('"hexciri.remote-session", "hexciri.printer", "hexciri.battery"') == 2, "shell.qml: want both facade lists extended"
for old5 in ('"hexciri.idle", "hexciri.media", "hexciri.nightlight", "hexciri.notifications", "hexciri.remote-session"'):
    assert old5 in shell_qml, "shell.qml: original five facade services missing"
assert "_refreshPrinter: function()" in shell_qml, "shell.qml: _refreshPrinter forwarder missing"
assert "_refreshPowerProfile: function()" in shell_qml, "shell.qml: _refreshPowerProfile forwarder missing"
assert "api.present = Qt.binding" in shell_qml, "shell.qml: present binding missing"
assert "api.status = Qt.binding" in shell_qml, "shell.qml: status binding missing"
assert "api.usage = Qt.binding" in shell_qml, "shell.qml: usage binding missing"
assert "api.activePowerProfile = Qt.binding" in shell_qml, "shell.qml: activePowerProfile binding missing"
assert shell_qml.count("{") == shell_qml.count("}"), "shell.qml: brace imbalance"
assert shell_qml.count("(") == shell_qml.count(")"), "shell.qml: paren imbalance"
assert shell_qml.count("[") == shell_qml.count("]"), "shell.qml: bracket imbalance"

with open(out + "/shell/services/PluginFirstPartyServiceApi.qml", encoding="utf-8") as f:
    api = f.read()
assert "property bool present: false" in api, "Api: present property missing"
assert "property var status: null" in api, "Api: status property missing"
assert "property var usage: null" in api, "Api: usage property missing"
assert 'property string activePowerProfile: ""' in api, "Api: activePowerProfile property missing"
for meth in ("attach(widget)", "detach(widget)", "cancelJobs(ids)", "makeDefault(printer)",
             "openSettings()", "printTestPage(printer)", "resume(printer)",
             "searchSupply(printer, marker)", "refreshPowerProfile()"):
    assert ("function %s" % meth) in api, "Api: %s missing" % meth
assert 'else if (serviceId === "hexciri.printer" && _refreshPrinter) _refreshPrinter()' in api, "Api: refresh() printer dispatch missing"
assert 'if (serviceId === "hexciri.remote-session" && _refresh) _refresh()' in api, "Api: refresh() remote-session dispatch missing"
assert api.count("{") == api.count("}"), "Api: brace imbalance"
assert api.count("(") == api.count(")"), "Api: paren imbalance"
assert api.count("[") == api.count("]"), "Api: bracket imbalance"

print("shell.qml: facade lists + forwarders + bindings present")
print("PluginFirstPartyServiceApi: printer/battery properties and methods present")

with open(inst + "/install.sh", encoding="utf-8") as f:
    inst_text = f.read()
assert "# Patch 197: printer widget in the tray's drawer" in inst_text, "install.sh: patch 197 marker missing"
assert "hexciri bar put hexciri.printer --section tray" in inst_text, "install.sh: bar put missing"
assert "system-config-printer" in inst_text, "install.sh: printer deps missing"
assert "navjottomer.printer" in inst_text, "install.sh: community-plugin migration missing"

print("manifest: hexciri.printer, service + bar-widget, defaultSection tray")
print("Panel/Service.qml: hexciri names, braces balanced")
print("shell.json: tray section holds hexciri.printer")
print("facade: printer/battery exposed to bar widgets")
print("i18n: 61 printer.* keys")
print("launch-browser: Firefox/Zen --search transform present")
print("install.sh: patch 197 migration present")
PYEOF
# Model.js pure-logic checks under node (upstream printer-test.sh runs
# the same module under node; the fork has no test/ dir).
node -e '
var M = require(process.argv[1] + "/shell/plugins/panels/printer/Model.js");
function eq(a, b, label) { if (JSON.stringify(a) !== JSON.stringify(b)) { console.error("FAIL " + label + ": got " + JSON.stringify(a)); process.exit(1); } }
eq(M.printcapQueues("# generated\nHP_LaserJet:rm=hp:rp=HP_LaserJet:\n\n"), 1, "printcapQueues counts one queue");
eq(M.printcapQueues("# generated\n"), 0, "printcapQueues empty");
eq(M.barState([]).icon, "off", "barState no printers is off");
eq(M.barState([{status:"ready", problems:[], queued:0}]).icon, "printer", "barState ready printer");
eq(M.barState([{status:"offline", problems:[], queued:2}]).active, true, "barState offline with jobs needs attention");
eq(M.barBadge([{id:1},{id:2}], null), "2", "barBadge two jobs");
eq(M.barBadge([], null), "", "barBadge no jobs");
eq(M.openPrinter([{name:"a", status:"ready", problems:[], queued:0}, {name:"b", status:"printing", problems:[], queued:0}], [], "", "", "a").name, "b", "openPrinter prefers printing");
eq(M.cancelCommand(["12", "x", "007"]), ["cancel", "12", "007"], "cancelCommand validates ids");
eq(M.cancelCommand([]), null, "cancelCommand empty is null");
eq(M.canResume({status:"paused", state:"stopped"}), true, "canResume paused+stopped");
eq(M.canResume({status:"paused", state:"idle"}), false, "canResume paused but not stopped");
eq(M.resumeCommand({name:"HP_LaserJet", status:"paused", state:"stopped"}), ["pkexec", "/usr/bin/cupsenable", "HP_LaserJet"], "resumeCommand");
eq(M.resumeCommand({name:"-x", status:"paused", state:"stopped"}), null, "resumeCommand rejects option-like name");
console.log("Model.js: 14 logic checks passed");
' "$FORK_OUT" || die "unit 197 Model.js checks failed"
python3 -m py_compile "$FORK_OUT/shell/plugins/panels/printer/status.py" || die "unit 197 status.py fails py_compile"
python3 - "$FORK_OUT" <<'PYEOF' || die "unit 197 status.py checks failed"
import sys
text = open(sys.argv[1] + "/shell/plugins/panels/printer/status.py", encoding="utf-8").read()
assert "omarchy" not in text.lower(), "status.py: leftover omarchy ref"
# block03 (folded from unit 198) switches the URI to TCP localhost, so
# after all blocks the localhost URI must be present and the socket URI
# gone. A direct re-run skips block03 (already present) and still passes.
assert 'CUPS_URI = "ipp://localhost/ipp/print"' in text, "status.py: TCP localhost URI missing"
assert "ipp://%2Frun%2Fcups%2Fcups.sock/" not in text, "status.py: old socket URI still present"
assert "TCP localhost:631 cannot" not in text, "status.py: old comment still present"
assert "ipptool 2.4.21 rejects the percent-encoded Unix-socket URI" in text, "status.py: new comment missing"
assert 'prefix="hexciri-printer-"' in text, "status.py: tmp prefix not renamed"
print("status.py: compiles, CUPS URI present, no omarchy refs")
PYEOF
info "  printer panel: tray widget, CUPS-backed, hidden until a printer is set up"
