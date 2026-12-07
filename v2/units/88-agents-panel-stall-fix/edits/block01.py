import sys

fork = sys.argv[1]
main = fork + "/shell/plugins/agents/Main.qml"

EXITED_OLD = ("    onExited: {\n"
              "      root.rescanAgents()\n"
              "      root.reloadRecords()\n"
              "      if (root.pendingUpdateKind !== \"\") {\n"
              "        var kind = root.pendingUpdateKind\n"
              "        root.pendingUpdateKind = \"\"\n"
              "        root.runUpdate(kind)\n"
              "      }\n"
              "    }\n")
EXITED_NEW = "    onExited: root.finishUpdate()\n"

UPDATE_CMD_ANCHOR = "  function updateCommand(kind, agentIds) {\n"
FINISH_FN = ("  function finishUpdate() {\n"
             "    rescanAgents()\n"
             "    reloadRecords()\n"
             "    // An update whose records only bumped updatedAt won't emit recordChanged;\n"
             "    // still pull remote sync snapshots and re-arm any advised limits retry once\n"
             "    // the reloaded files land, without bumping dataRevision.\n"
             "    Qt.callLater(function() {\n"
             "      scheduleLimitsRetry()\n"
             "      scheduleSync()\n"
             "    })\n"
             "    if (pendingUpdateKind !== \"\") {\n"
             "      var kind = pendingUpdateKind\n"
             "      pendingUpdateKind = \"\"\n"
             "      runUpdate(kind)\n"
             "    }\n"
             "  }\n"
             "\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(main) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Main.qml not in fork output, finishUpdate skipped")
    sys.exit(0)

if "function finishUpdate()" in raw:
    print("Main.qml finishUpdate already present, skipping")
else:
    if raw.count(EXITED_OLD) != 1:
        _die('Main.qml updateProcess onExited anchor occurs %d times, want exactly 1' % raw.count(EXITED_OLD))
    if raw.count(UPDATE_CMD_ANCHOR) != 1:
        _die('Main.qml updateCommand anchor occurs %d times, want exactly 1' % raw.count(UPDATE_CMD_ANCHOR))
    if 'command = ["hexciri-agent-usage-update"]' not in raw:
        _die('Main.qml does not build ["hexciri-agent-usage-update"], refusing to patch against an unexpected rename state')
    if "function scheduleLimitsRetry()" not in raw or "function scheduleSync()" not in raw:
        _die('Main.qml lacks scheduleLimitsRetry/scheduleSync, finishUpdate would call missing functions')
    raw = raw.replace(EXITED_OLD, EXITED_NEW, 1)
    raw = raw.replace(UPDATE_CMD_ANCHOR, FINISH_FN + UPDATE_CMD_ANCHOR, 1)
    with open(main, "w") as f:
        f.write(raw)
    print("patched: Main.qml finishUpdate added")

with open(main) as f:
    raw = f.read()
for needle in ("onExited: root.finishUpdate()",
               "function finishUpdate() {",
               "scheduleLimitsRetry()",
               "scheduleSync()"):
    if raw.count(needle) < 1:
        _die('patched Main.qml lacks %r' % needle)
if raw.count("function finishUpdate() {") != 1:
    _die('patched Main.qml has %d finishUpdate definitions, want 1' % raw.count("function finishUpdate() {"))
print("Main.qml edit verified (onExited delegates to finishUpdate, retry + sync deferred)")
