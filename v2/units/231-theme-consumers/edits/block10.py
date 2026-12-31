#!/usr/bin/env python3
"""Unit 231 block10: Upstream #25925 — give third-party bar widgets their available horizontal space."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#25925), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#25925)")


patch_file(
    "shell/plugins/bar/BarModel.js",
    [
        (
            "function expandPath(value, home) {\n",
            "// Measure only fixed widgets. An adaptive widget keeps its share even if it\n"
            "// shrinks to nothing.\n"
            "function availableWidth(owner, slots, margin, gap) {\n"
            "  var window = owner && owner.window\n"
            '  if (!window || !(window.width > 0) || window.surfaceVertical || owner.region === "tray") return -1\n\n'
            "  var left = { fixed: 0, outer: 0, count: 0 }\n"
            "  var right = { fixed: 0, outer: 0, count: 0 }\n"
            "  var box = { fixed: 0, count: 0 }\n"
            "  var beside = window.centerBesideRight\n"
            "  var hasCenter = false\n"
            "  var target = null\n"
            "  for (var i = 0; i < slots.length; i++) {\n"
            "    var slot = slots[i]\n"
            '    if (!slot || slot.window !== window || !slot.host || slot.region === "tray" || slot.removalPending) continue\n'
            "    var group = right\n"
            '    if (slot.region === "left") group = left\n'
            "    if (!beside) {\n"
            '      if (slot.region === "centerBegin") group = left\n'
            '      if (slot.region === "center") group = box\n'
            '      if (slot.region === "centerEnd") group = right\n'
            "    }\n"
            "    if (slot.host.adaptive) {\n"
            "      group.count++\n"
            "      if (slot === owner) target = group\n"
            "    } else {\n"
            "      if (!(slot.widgetWidth > 0)) continue\n"
            "      var fixedWidth = Math.ceil(slot.widgetWidth)\n"
            "      group.fixed += fixedWidth\n"
            '      if (slot.region === "left" || slot.region === "right") group.outer += fixedWidth\n'
            "    }\n"
            "    if (centerSections.indexOf(slot.region) !== -1) hasCenter = true\n"
            "  }\n"
            "  if (!target) return -1\n\n"
            "  function share(room, count) {\n"
            "    return Math.max(0, Math.floor(room / count))\n"
            "  }\n\n"
            "  var span = window.width - 2 * margin\n"
            "  if (!hasCenter && !beside) {\n"
            "    if ((left.fixed || left.count) && (right.fixed || right.count)) span -= gap\n"
            "    return share(span - left.fixed - right.fixed, left.count + right.count)\n"
            "  }\n\n"
            "  // Each side stops a gap short of the center sections. An unknown notch moves the whole\n"
            "  // center group beside the right section with a gap at their seam.\n"
            "  span -= 2 * gap\n"
            "  if (beside && hasCenter) right.fixed += gap\n"
            "  // Center wings grow away from each other. Only the opposite outer strip\n"
            "  // can cross the box and cover this wing's anchor.\n"
            "  var opposite = target === left ? right : left\n"
            "  var limit = span - (beside ? opposite.fixed : opposite.outer)\n"
            "  span -= box.fixed\n\n"
            "  // The centered box costs half its width on each side. Split each side\n"
            "  // equally with its peers, then give the box the tighter of its two limits.\n"
            "  if (box.count) {\n"
            "    var width = Math.min(share(span - 2 * left.fixed, box.count + 2 * left.count),\n"
            "                         share(span - 2 * right.fixed, box.count + 2 * right.count))\n"
            "    if (target === box) return width\n"
            "    span -= width * box.count\n"
            "  }\n"
            "  var room = target === left ? Math.round(span / 2) : Math.floor(span / 2)\n"
            "  // Unlike an outer strip, a widget anchored at the center can't shrink\n"
            "  // away from a neighbor that already covers its anchor.\n"
            "  if (!beside && centerSections.indexOf(owner.region) !== -1 && limit < room) return 0\n"
            "  return share(Math.min(room, limit) - target.fixed, target.count)\n"
            "}\n\n"
            "function expandPath(value, home) {\n",
        ),
        (
            "    slotEdge: slotEdge,\n",
            "    slotEdge: slotEdge,\n    availableWidth: availableWidth,\n",
        ),
    ],
    "function availableWidth(",
)

patch_file(
    "shell/plugins/bar/Bar.qml",
    [
        (
            "      _moduleWidgets: function(requestedId) {\n"
            '        return String(requestedId || "") === String(moduleName || "")\n'
            "          ? root.moduleWidgets(moduleName) : []\n"
            "      },\n",
            "      _moduleWidgets: function(requestedId) {\n"
            '        return String(requestedId || "") === String(moduleName || "")\n'
            "          ? root.moduleWidgets(moduleName, key) : []\n"
            "      },\n",
        ),
        (
            '  readonly property bool vertical: position === "left" || position === "right"\n',
            '  readonly property bool vertical: position === "left" || position === "right"\n'
            "  readonly property int sectionMargin: Style.space(8)\n"
            "  readonly property int sectionGap: Style.space(4)\n",
        ),
        (
            "  function moduleWidgets(pluginId) {\n"
            '    var id = String(pluginId || "")\n'
            "    var items = []\n"
            "    if (!id) return items\n"
            "    for (var i = 0; i < widgetHosts.length; i++) {\n"
            "      var host = widgetHosts[i]\n"
            "      if (!host || !host.activeItem || host.moduleName !== id) continue\n"
            "      items.push(host.activeItem)\n"
            "    }\n"
            "    return items\n"
            "  }\n",
            "  function moduleWidgets(pluginId, ownerKey) {\n"
            '    var id = String(pluginId || "")\n'
            "    var items = []\n"
            "    if (!id) return items\n"
            "    for (var i = 0; i < widgetHosts.length; i++) {\n"
            "      var host = widgetHosts[i]\n"
            "      if (!host || !host.activeItem || host.moduleName !== id) continue\n"
            "      if (ownerKey && host.pluginApiId !== ownerKey) continue\n"
            "      items.push(host.activeItem)\n"
            "    }\n"
            "    return items\n"
            "  }\n",
        ),
        (
            "          anchors.left: parent.left\n"
            "          anchors.leftMargin: Style.space(8)\n",
            "          anchors.left: parent.left\n"
            "          anchors.leftMargin: root.sectionMargin\n",
        ),
        (
            "          anchors.right: parent.right\n"
            "          anchors.rightMargin: Style.space(8)\n",
            "          anchors.right: parent.right\n"
            "          anchors.rightMargin: root.sectionMargin\n",
        ),
        (
            "          anchors.right: rightModules.left\n"
            "          anchors.rightMargin: Style.space(4)\n",
            "          anchors.right: rightModules.left\n"
            "          anchors.rightMargin: root.sectionGap\n",
        ),
        (
            "    readonly property bool firstParty: registryMetadata && registryMetadata.firstParty === true\n",
            "    readonly property bool firstParty: registered && registryMetadata && registryMetadata.firstParty === true\n",
        ),
        (
            "    readonly property real widgetHeight: activeItem && activeItem.visible ? activeItem.implicitHeight : 0\n",
            "    readonly property real widgetHeight: activeItem && activeItem.visible ? activeItem.implicitHeight : 0\n"
            "    // The facade is shared by plugin id, but room belongs to one instance on\n"
            "    // one surface. Hold its last value while a drag moves room between slots.\n"
            '    readonly property bool adaptive: !firstParty && !!activeItem && activeItem.acceptsBarAvailableWidth === true && "barAvailableWidth" in activeItem\n'
            "    readonly property var availableWidth: {\n"
            "      if (!adaptive || root.vertical) return -1\n"
            "      if (owner && owner.window && owner.window.dragActive) return null\n"
            "      return BarModel.availableWidth(owner, root.moduleSlots, root.sectionMargin, root.sectionGap)\n"
            "    }\n"
            "    onAvailableWidthChanged: injectWidth()\n\n"
            "    function injectWidth() {\n"
            "      if (adaptive && availableWidth !== null) activeItem.barAvailableWidth = availableWidth\n"
            "    }\n",
        ),
        (
            '      if ("inTraySection" in target) target.inTraySection = inTraySection\n',
            '      if ("inTraySection" in target) target.inTraySection = inTraySection\n'
            "      injectWidth()\n",
        ),
    ],
    "readonly property bool adaptive:",
)
