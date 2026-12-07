import sys

fork = sys.argv[1]
panel = fork + "/shell/plugins/agents/Panel.qml"

CLOSE_OLD = ("  onOpenedChanged: if (!opened) {\n"
             "    resetProviderDrag()\n")
CLOSE_NEW = ("  onOpenedChanged: if (!opened) {\n"
             "    openRefresh.stop()\n"
             "    resetProviderDrag()\n")

REFRESH_OLD = ("    usage.refreshLimits()\n"
               "    usage.reloadDefaults()\n"
               "    if (localModelsService) localModelsService.refreshNetwork()\n")
REFRESH_NEW = ("    usage.reloadDefaults()\n"
               "    // Defer the external usage/network refresh past the open animation so\n"
               "    // spawning hexciri-agent-usage-update doesn't compete with rendering it.\n"
               "    openRefresh.restart()\n")

TIMER_ANCHOR = "  // The tailnet has no change signal, so while the panel is open the paired\n"
TIMER_NEW = ("  Timer {\n"
             "    id: openRefresh\n"
             "    interval: Math.max(16, Style.duration(220))\n"
             "    onTriggered: {\n"
             "      if (!root.opened) return\n"
             "      usage.refreshLimits()\n"
             "      if (localModelsService) localModelsService.refreshNetwork()\n"
             "    }\n"
             "  }\n"
             "\n")

BLOCKED_OLD = "      blocked: root.renaming || root.deleteTarget !== null || addView.inputFocused\n"
BLOCKED_NEW = "      blocked: root.renaming || root.deleteTarget !== null || (!!addViewLoader.item && addViewLoader.item.inputFocused)\n"

ADDVIEW_OLD = ("          AddView {\n"
               "            id: addView\n"
               "            visible: root.addStage !== \"\" || root.blankSlate\n"
               "            width: column.width\n"
               "          }\n")
ADDVIEW_NEW = ("          Loader {\n"
               "            id: addViewLoader\n"
               "            active: root.addStage !== \"\" || root.blankSlate\n"
               "            visible: active\n"
               "            width: column.width\n"
               "            sourceComponent: Component {\n"
               "              AddView {\n"
               "                visible: root.addStage !== \"\" || root.blankSlate\n"
               "              }\n"
               "            }\n"
               "          }\n")

NAMEFIELD_OLD = "        onVisibleChanged: if (visible) { text = \"\"; forceActiveFocus() }\n"
NAMEFIELD_NEW = ("        function claimFocus() { if (visible) { text = \"\"; forceActiveFocus() } }\n"
                 "        onVisibleChanged: claimFocus()\n"
                 "        Component.onCompleted: claimFocus()\n")

PASTE_OLD = ("            onVisibleChanged: {\n"
             "              root.pasteFieldItem = visible ? pasteField : null\n"
             "              if (visible) forceActiveFocus()\n"
             "            }\n")
PASTE_NEW = ("            function syncPasteFocus() {\n"
             "              root.pasteFieldItem = visible ? pasteField : null\n"
             "              if (visible) forceActiveFocus()\n"
             "            }\n"
             "            onVisibleChanged: syncPasteFocus()\n"
             "            Component.onCompleted: if (visible) syncPasteFocus()\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(panel) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/agents/Panel.qml not in fork output, panel stall fix skipped")
    sys.exit(0)

if "id: openRefresh" in raw:
    print("agents Panel.qml open-refresh defer already present, skipping")
else:
    for name, anchor in (("onOpenedChanged close branch", CLOSE_OLD),
                         ("open refresh calls", REFRESH_OLD),
                         ("tailnet survey comment", TIMER_ANCHOR),
                         ("key-catcher blocked", BLOCKED_OLD),
                         ("AddView block", ADDVIEW_OLD),
                         ("addNameField onVisibleChanged", NAMEFIELD_OLD),
                         ("pasteField onVisibleChanged", PASTE_OLD)):
        if raw.count(anchor) != 1:
            _die('agents Panel.qml anchor %s occurs %d times, want exactly 1' % (name, raw.count(anchor)))
    if "addView.inputFocused" in raw and raw.count("addView.inputFocused") != 1:
        _die('agents Panel.qml has %d addView.inputFocused references, want exactly 1 (the blocked line)' % raw.count("addView.inputFocused"))
    raw = raw.replace(CLOSE_OLD, CLOSE_NEW, 1)
    raw = raw.replace(REFRESH_OLD, REFRESH_NEW, 1)
    raw = raw.replace(TIMER_ANCHOR, TIMER_NEW + TIMER_ANCHOR, 1)
    raw = raw.replace(BLOCKED_OLD, BLOCKED_NEW, 1)
    raw = raw.replace(ADDVIEW_OLD, ADDVIEW_NEW, 1)
    raw = raw.replace(NAMEFIELD_OLD, NAMEFIELD_NEW, 1)
    raw = raw.replace(PASTE_OLD, PASTE_NEW, 1)
    with open(panel, "w") as f:
        f.write(raw)
    print("patched: agents Panel.qml open-refresh defer + lazy AddView added")

with open(panel) as f:
    raw = f.read()
for needle in ("id: openRefresh",
               "openRefresh.stop()",
               "openRefresh.restart()",
               "id: addViewLoader",
               "addViewLoader.item.inputFocused",
               "function claimFocus()",
               "function syncPasteFocus()"):
    if raw.count(needle) != 1:
        _die('patched agents Panel.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
if "addView.inputFocused" in raw:
    _die('patched agents Panel.qml still references bare addView.inputFocused')
if "usage.refreshLimits()" not in raw:
    _die('patched agents Panel.qml lost usage.refreshLimits()')
print("agents Panel.qml edit verified (deferred refresh + lazy AddView + focus helpers)")
