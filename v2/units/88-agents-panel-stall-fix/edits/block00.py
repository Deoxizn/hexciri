import sys

fork = sys.argv[1]
agent = fork + "/shell/plugins/agents/Agent.qml"

PARSE_OLD = ("  function parse(content) {\n"
             "    var text = String(content || \"\")\n"
             "    if (root.record && text === root.parsedText) return\n"
             "    try {\n"
             "      var parsed = JSON.parse(text)\n"
             "      root.record = parsed && typeof parsed === \"object\" ? parsed : null\n"
             "      root.parsedText = root.record ? text : \"\"\n")
PARSE_NEW = ("  function parse(content) {\n"
             "    var text = String(content || \"\")\n"
             "    // Every usage update stamps a fresh updatedAt even on unchanged records;\n"
             "    // ignore it so unchanged agents don't trigger a full panel rebuild.\n"
             "    // Nothing in the UI reads per-agent record.updatedAt (so it stays at the\n"
             "    // last meaningful change).\n"
             "    var key = text.replace(/\"updatedAt\"\\s*:\\s*\"[^\"]*\"/, \"\")\n"
             "    if (root.record && key === root.parsedText) return\n"
             "    try {\n"
             "      var parsed = JSON.parse(text)\n"
             "      root.record = parsed && typeof parsed === \"object\" ? parsed : null\n"
             "      root.parsedText = root.record ? key : \"\"\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(agent) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Agent.qml not in fork output, Agent parse skipped")
    sys.exit(0)

if "updatedAt" in raw and "var key = text.replace" in raw:
    print("Agent.qml updatedAt strip already present, skipping")
else:
    if raw.count(PARSE_OLD) != 1:
        _die('Agent.qml parse anchor occurs %d times, want exactly 1' % raw.count(PARSE_OLD))
    raw = raw.replace(PARSE_OLD, PARSE_NEW, 1)
    with open(agent, "w") as f:
        f.write(raw)
    print("patched: Agent.qml updatedAt strip added")

with open(agent) as f:
    raw = f.read()
for needle in ("var key = text.replace(/\"updatedAt\"\\s*:\\s*\"[^\"]*\"/, \"\")",
               "if (root.record && key === root.parsedText) return",
               "root.parsedText = root.record ? key : \"\""):
    if raw.count(needle) != 1:
        _die('patched Agent.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
print("Agent.qml edit verified (updatedAt stripped before compare)")
