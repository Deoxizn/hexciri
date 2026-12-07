import sys

fork = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


rel = "shell/shell.qml"
try:
    with open(fork + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (services-before-panels order)" % rel)
    sys.exit(0)

if "One handler, so the order is ours" in s:
    print("services-before-panels: already present, skipping")
    sys.exit(0)

# --- 1. Merge the three onPluginsChanged handlers into the first one. ---
old_first = (
    "  Connections {\n"
    "    target: shell.pluginRegistry\n"
    "    function onPluginsChanged() {\n"
    "      shell.syncPluginApis()\n"
    "      if (!shell.pluginReloading) shell._syncServices()\n"
    "    }\n"
    "  }\n"
)
new_first = (
    "  // One handler, so the order is ours: services before panels and bar\n"
    "  // widgets. Services are built synchronously, and a synchronous load waits\n"
    "  // for every asynchronous one queued before it. Behind the panels and\n"
    "  // widgets, the lock, polkit, notifications and idle all waited for the\n"
    "  // whole bar to compile before they could answer.\n"
    "\n"
    "  Connections {\n"
    "    target: shell.pluginRegistry\n"
    "    function onPluginsChanged() {\n"
    "      shell.syncPluginApis()\n"
    "      if (shell.pluginReloading) return\n"
    "      shell._syncServices()\n"
    "      shell.syncPanelEntries()\n"
    "      shell.syncPluginWidgets()\n"
    "    }\n"
    "  }\n"
)
if s.count(old_first) != 1:
    _die("services onPluginsChanged handler occurs %d times, want exactly 1" % s.count(old_first))
s = s.replace(old_first, new_first, 1)

# --- 2. Drop the now-redundant panel-entries handler. ---
old_panels = (
    "  Connections {\n"
    "    target: shell.pluginRegistry\n"
    "    function onPluginsChanged() { if (!shell.pluginReloading) shell.syncPanelEntries() }\n"
    "  }\n"
    "\n"
    "  Instantiator {\n"
)
new_panels = "  Instantiator {\n"
if s.count(old_panels) != 1:
    _die("panel-entries onPluginsChanged handler occurs %d times, want exactly 1" % s.count(old_panels))
s = s.replace(old_panels, new_panels, 1)

# --- 3. Drop the now-redundant plugin-widgets handler. ---
old_widgets = (
    "  // widgets use the same first-party manifest contract as third-party widgets.\n"
    "  Connections {\n"
    "    target: shell.pluginRegistry\n"
    "    function onPluginsChanged() { if (!shell.pluginReloading) shell.syncPluginWidgets() }\n"
    "  }\n"
    "\n"
    "  property var pluginWidgetComponents: ({})\n"
)
new_widgets = (
    "  // widgets use the same first-party manifest contract as third-party widgets.\n"
    "\n"
    "  property var pluginWidgetComponents: ({})\n"
)
if s.count(old_widgets) != 1:
    _die("plugin-widgets onPluginsChanged handler occurs %d times, want exactly 1" % s.count(old_widgets))
s = s.replace(old_widgets, new_widgets, 1)

# --- validation: exactly one handler left, calling all three syncs. ---
if s.count("function onPluginsChanged()") != 1:
    _die("onPluginsChanged occurs %d times after edit, want exactly 1" % s.count("function onPluginsChanged()"))
for call in ("shell._syncServices()", "shell.syncPanelEntries()", "shell.syncPluginWidgets()"):
    if call not in s:
        _die("%s lost after edit" % call)
if "if (shell.pluginReloading) return" not in s:
    _die("pluginReloading early return lost after edit")

with open(fork + "/" + rel, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: services before panels and bar widgets in %s (PR #20396)" % rel)
