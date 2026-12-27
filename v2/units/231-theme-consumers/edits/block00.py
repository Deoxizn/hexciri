import os
import sys

root = sys.argv[1]
changed = 0
skipped = []


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        skipped.append(path)
        return
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# --- Commons/Color.qml: color names, surface fill gradients, parser bound ---
edit(
    "shell/Commons/Color.qml",
    "    var color = Geometry.canonicalColor(token, 1)\n"
    "    if (typeof color === \"string\" && color === token && token.charAt(0) !== \"#\") return fallback\n"
    "    return color\n",
    "    var color = Geometry.canonicalColor(token, 1)\n"
    "    if (color !== token || /^#(?:[0-9A-Fa-f]{6}|[0-9A-Fa-f]{8})$/.test(token)) return color\n"
    "    // What is left is a color name, as borders accept, or a mistake.\n"
    "    try { return /^[A-Za-z]+$/.test(token) ? Qt.color(token) : fallback } catch (error) { return fallback }\n",
    "Color.qml color-name fallback",
)

edit(
    "shell/Commons/Color.qml",
    "  function composed(colorKey, alphaKey, colorFallback, alphaFallback) {\n"
    "    return Util.alpha(flatColor(pick(colorKey, colorFallback), colorFallback), pickAlpha(alphaKey, alphaFallback))\n"
    "  }\n"
    "\n"
    "  readonly property QtObject bar: QtObject {\n",
    "  function composed(colorKey, alphaKey, colorFallback, alphaFallback) {\n"
    "    return Util.alpha(flatColor(pick(colorKey, colorFallback), colorFallback), pickAlpha(alphaKey, alphaFallback))\n"
    "  }\n"
    "\n"
    "  // The gradient in a surface fill, written like a border's (\"#111 #333 45deg\"),\n"
    "  // or null for a solid color, which the matching color role covers. The alpha\n"
    "  // companion multiplies every stop's own alpha.\n"
    "  function fillGradient(colorKey, alphaKey, colorFallback, alphaFallback) {\n"
    "    var parts = Border.resolveValueRef(pick(colorKey, \"\")).split(/\\s+/)\n"
    "    var alpha = pickAlpha(alphaKey, alphaFallback)\n"
    "    var colors = []\n"
    "    var angle = 0\n"
    "    for (var i = 0; i < parts.length; i++) {\n"
    "      if (/^-?\\d+(?:\\.\\d+)?deg$/.test(parts[i])) angle = parseFloat(parts[i])\n"
    "      else colors.push(Border.cssColor(flatColor(parts[i], colorFallback), alpha))\n"
    "    }\n"
    "    return colors.length > 1 ? { colors: colors.slice(0, 10), angle: angle } : null\n"
    "  }\n"
    "\n"
    "  // A surface fill where only a solid color fits: the gradient's first stop, as\n"
    "  // opaque as its most opaque one, so text stays readable on it.\n"
    "  function fillColor(gradient, colorKey, alphaKey, colorFallback, alphaFallback) {\n"
    "    if (!gradient) return composed(colorKey, alphaKey, colorFallback, alphaFallback)\n"
    "    return Util.alpha(gradient.colors[0], Math.max(...gradient.colors.map(color => Qt.color(color).a)))\n"
    "  }\n"
    "\n"
    "  readonly property QtObject bar: QtObject {\n",
    "Color.qml fillGradient/fillColor helpers",
)

edit(
    "shell/Commons/Color.qml",
    "  readonly property QtObject popups: QtObject {\n"
    "    property color background: root.composed(\"popups.background\", \"popups.background-alpha\", root.background, 1.0)\n",
    "  readonly property QtObject popups: QtObject {\n"
    "    property color background: root.fillColor(backgroundGradient, \"popups.background\", \"popups.background-alpha\", root.background, 1.0)\n"
    "    property var backgroundGradient: root.fillGradient(\"popups.background\", \"popups.background-alpha\", root.background, 1.0)\n",
    "Color.qml popups background gradient",
)

edit(
    "shell/Commons/Color.qml",
    "  readonly property QtObject menu: QtObject {\n"
    "    property color background: root.composed(\"menu.background\", \"menu.background-alpha\", root.background, 1.0)\n"
    "    property color text: root.pick(\"menu.text\", root.foreground)\n"
    "    property color border: root.composed(\"menu.border\", \"menu.border-alpha\", root.foreground, 1.0)\n"
    "    property color scrim: root.composed(\"menu.scrim\", \"menu.scrim-alpha\", root.background, 0.5)\n"
    "    property color selectedBackground: root.composed(\"menu.selected-background\", \"menu.selected-background-alpha\", root.foreground, 0.08)\n",
    "  readonly property QtObject menu: QtObject {\n"
    "    property color background: root.fillColor(backgroundGradient, \"menu.background\", \"menu.background-alpha\", root.background, 1.0)\n"
    "    property var backgroundGradient: root.fillGradient(\"menu.background\", \"menu.background-alpha\", root.background, 1.0)\n"
    "    property color text: root.pick(\"menu.text\", root.foreground)\n"
    "    property color border: root.composed(\"menu.border\", \"menu.border-alpha\", root.foreground, 1.0)\n"
    "    property color scrim: root.composed(\"menu.scrim\", \"menu.scrim-alpha\", root.background, 0.5)\n"
    "    property color selectedBackground: root.fillColor(selectedBackgroundGradient, \"menu.selected-background\", \"menu.selected-background-alpha\", root.foreground, 0.08)\n"
    "    property var selectedBackgroundGradient: root.fillGradient(\"menu.selected-background\", \"menu.selected-background-alpha\", root.foreground, 0.08)\n",
    "Color.qml menu/selected fill gradients",
)

edit(
    "shell/Commons/Color.qml",
    "        if (!kv || !section) continue\n",
    "        // Longer than any real value, one could hold up the shell while it is parsed.\n"
    "        if (!kv || !section || kv[2].length > 300) continue\n",
    "Color.qml parseShell value length guard",
)

# --- Commons/Style.qml: rounding_power live option + deferred process refresh ---
edit(
    "shell/Commons/Style.qml",
    "  function applyRoundingOption(json) {\n"
    "    var n = Number(json.int)\n"
    "    if (isFinite(n) && n >= 0) cornerRadius = n\n"
    "  }\n"
    "\n"
    "  function applyGapsOutOption(json) {\n",
    "  function applyRoundingOption(json) {\n"
    "    var n = Number(json.int)\n"
    "    if (isFinite(n) && n >= 0) cornerRadius = n\n"
    "  }\n"
    "\n"
    "  function applyRoundingPowerOption(json) {\n"
    "    if (json && typeof json.float === \"number\" && isFinite(json.float))\n"
    "      cornerRoundingPower = Math.max(1, Math.min(json.float, 10))\n"
    "  }\n"
    "\n"
    "  function applyGapsOutOption(json) {\n",
    "Style.qml applyRoundingPowerOption",
)

edit(
    "shell/Commons/Style.qml",
    "        if (json.option === \"decoration:rounding\") applyRoundingOption(json)\n"
    "        else if (json.option === \"general:gaps_out\") applyGapsOutOption(json)\n",
    "        if (json.option === \"decoration:rounding\") applyRoundingOption(json)\n"
    "        else if (json.option === \"decoration:rounding_power\") applyRoundingPowerOption(json)\n"
    "        else if (json.option === \"general:gaps_out\") applyGapsOutOption(json)\n",
    "Style.qml batch rounding_power option",
)

edit(
    "shell/Commons/Style.qml",
    "    command: [\"hyprctl\", \"-j\", \"--batch\", \"getoption decoration:rounding ; getoption general:gaps_out ; getoption animations:enabled\"]\n",
    "    command: [\"hyprctl\", \"-j\", \"--batch\", \"getoption decoration:rounding ; getoption decoration:rounding_power ; getoption general:gaps_out ; getoption animations:enabled\"]\n",
    "Style.qml hyprctl rounding_power batch",
)

edit(
    "shell/Commons/Style.qml",
    "    onExited: {\n"
    "      if (root.refreshPending) {\n"
    "        root.refreshPending = false\n"
    "        running = true\n"
    "      }\n"
    "    }\n",
    "    onExited: {\n"
    "      // Deferred: the process still reports running while it signals exit.\n"
    "      if (root.refreshPending) {\n"
    "        root.refreshPending = false\n"
    "        Qt.callLater(root.refresh)\n"
    "      }\n"
    "    }\n",
    "Style.qml deferred hyprctl refresh",
)

edit(
    "shell/Commons/Style.qml",
    "    onExited: {\n"
    "      if (root.fontResolvePending) {\n"
    "        root.fontResolvePending = false\n"
    "        running = true\n"
    "      }\n"
    "    }\n",
    "    onExited: {\n"
    "      if (root.fontResolvePending) {\n"
    "        root.fontResolvePending = false\n"
    "        Qt.callLater(root.resolveFontFamily)\n"
    "      }\n"
    "    }\n",
    "Style.qml deferred font resolve",
)

# --- qmldir registrations ----------------------------------------------------
edit(
    "shell/Commons/qmldir",
    "singleton Border 1.0 Border.qml\nsingleton Color 1.0 Color.qml\n",
    "singleton Border 1.0 Border.qml\nsingleton Shadow 1.0 Shadow.qml\nsingleton Color 1.0 Color.qml\n",
    "Commons/qmldir registers Shadow",
)

edit(
    "shell/Ui/qmldir",
    "BorderOverlay 1.0 BorderOverlay.qml\nBorderSurface 1.0 BorderSurface.qml\nButton 1.0 Button.qml\n",
    "BorderOverlay 1.0 BorderOverlay.qml\nBorderSurface 1.0 BorderSurface.qml\nCornerRectangle 1.0 CornerRectangle.qml\nSurfaceShadow 1.0 SurfaceShadow.qml\nButton 1.0 Button.qml\n",
    "Ui/qmldir registers CornerRectangle + SurfaceShadow",
)

# --- Ui/BorderOverlay.qml: rounding power through ringPath ------------------
edit(
    "shell/Ui/BorderOverlay.qml",
    "  property var borderSpec: Border.none()\n"
    "  property real radius: 0\n"
    "\n"
    "  readonly property var _widths:",
    "  property var borderSpec: Border.none()\n"
    "  property real radius: 0\n"
    "  property real roundingPower: 2\n"
    "\n"
    "  readonly property var _widths:",
    "BorderOverlay.qml roundingPower property",
)

edit(
    "shell/Ui/BorderOverlay.qml",
    "  readonly property string _path: Geometry.ringPath(width, height, radius, _widths)\n",
    "  readonly property string _path: Geometry.ringPath(width, height, radius, _widths, roundingPower)\n",
    "BorderOverlay.qml ringPath roundingPower",
)

# --- Bar.qml: panel text token + tooltip shadow padding --------------------
edit(
    "shell/plugins/bar/Bar.qml",
    "  property color foreground: themeForeground\n",
    "  // The text of the panels the bar opens. What sits on the bar is barForeground.\n"
    "  property color foreground: Commons.Color.popups.text\n",
    "Bar.qml panel foreground token",
)

edit(
    "shell/plugins/bar/Bar.qml",
    "      color: \"transparent\"\n"
    "      implicitWidth: Math.ceil(tooltipBubble.implicitWidth)\n"
    "      implicitHeight: Math.ceil(tooltipBubble.implicitHeight)\n"
    "\n"
    "      // Each show maps a fresh surface at a whole-number scale before Qt receives\n",
    "      color: \"transparent\"\n"
    "      readonly property var shadowSpec: Shadow.surfaceSpec(\"tooltip\")\n"
    "      implicitWidth: Math.ceil(tooltipBubble.implicitWidth) + shadowSpec.left + shadowSpec.right\n"
    "      implicitHeight: Math.ceil(tooltipBubble.implicitHeight) + shadowSpec.top + shadowSpec.bottom\n"
    "      mask: Region { item: tooltipBubble }\n"
    "\n"
    "      // Each show maps a fresh surface at a whole-number scale before Qt receives\n",
    "Bar.qml tooltip shadow padding",
)

edit(
    "shell/plugins/bar/Bar.qml",
    "          var popupWidth = tooltipWindow.implicitWidth\n"
    "          var popupHeight = tooltipWindow.implicitHeight\n",
    "          var popupWidth = tooltipBubble.width\n"
    "          var popupHeight = tooltipBubble.height\n",
    "Bar.qml tooltip anchor uses bubble size",
)

edit(
    "shell/plugins/bar/Bar.qml",
    "          var point = barWindow.contentItem.mapFromItem(target, localX, localY)\n"
    "          tooltipAnchor.rect.x = Math.round(point.x)\n"
    "          tooltipAnchor.rect.y = Math.round(point.y)\n",
    "          var point = barWindow.contentItem.mapFromItem(target, localX, localY)\n"
    "          tooltipAnchor.rect.x = Math.round(point.x - tooltipWindow.shadowSpec.left)\n"
    "          tooltipAnchor.rect.y = Math.round(point.y - tooltipWindow.shadowSpec.top)\n",
    "Bar.qml tooltip anchor shadow offset",
)

edit(
    "shell/plugins/bar/Bar.qml",
    "      BorderSurface {\n"
    "        id: tooltipBubble\n"
    "        opacity: tooltipWindow.revealed ? 1 : 0\n",
    "      BorderSurface {\n"
    "        id: tooltipBubble\n"
    "        x: tooltipWindow.shadowSpec.left\n"
    "        y: tooltipWindow.shadowSpec.top\n"
    "        shadowSection: \"tooltip\"\n"
    "        opacity: tooltipWindow.revealed ? 1 : 0\n",
    "Bar.qml tooltip bubble shadowSection",
)

# --- Background.qml: same-path refresh already present in unit 20; keep guard ---
_bg = os.path.join(root, "shell/plugins/background/Background.qml")
if os.path.isfile(_bg):
    with open(_bg, encoding="utf-8") as f:
        _bgs = f.read()
    if "requestNativeSize(finalPath, force && !instant)" in _bgs and "function requestNativeSize(path, refresh)" in _bgs:
        print("Background.qml same-path refresh already present, skipping")
    else:
        print("WARN: Background.qml requestNativeSize refresh not found; left untouched")

# --- Clipboard.qml: menu card shadow/gradient + CornerRectangle rows --------
edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "    BorderSurface {\n"
    "      id: card\n"
    "      width: root.cardWidth\n",
    "    BorderSurface {\n"
    "      id: card\n"
    "      shadowSection: \"menu\"\n"
    "      width: root.cardWidth\n",
    "Clipboard.qml card shadowSection",
)

edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n",
    "      color: root.background\n"
    "      fillGradient: Commons.Color.menu.backgroundGradient\n"
    "      borderSpec: root.borderSpec\n",
    "Clipboard.qml card fillGradient",
)

edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "        Rectangle {\n"
    "          width: parent.width\n"
    "          height: root.headerHeight\n"
    "          radius: root.cornerRadius\n"
    "          color: \"transparent\"\n",
    "        CornerRectangle {\n"
    "          width: parent.width\n"
    "          height: root.headerHeight\n"
    "          radius: root.cornerRadius\n"
    "          color: \"transparent\"\n",
    "Clipboard.qml header CornerRectangle",
)

edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "                delegate: Rectangle {\n"
    "                  id: row\n",
    "                delegate: CornerRectangle {\n"
    "                  id: row\n",
    "Clipboard.qml row CornerRectangle",
)

edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "                  radius: root.cornerRadius\n"
    "                  color: hasCursor ? root.selectedBackground : \"transparent\"\n",
    "                  radius: root.cornerRadius\n"
    "                  color: hasCursor ? root.selectedBackground : \"transparent\"\n"
    "                  fillGradient: hasCursor ? Commons.Color.menu.selectedBackgroundGradient : null\n",
    "Clipboard.qml row selected fillGradient",
)

# --- Tray.qml: CornerRectangle rows + TrayIcon color override ---------------
edit(
    "shell/plugins/bar/widgets/Tray.qml",
    "          Rectangle {\n"
    "            anchors.fill: parent\n"
    "            radius: Math.max(2, Style.cornerRadius)\n"
    "            color: backMouse.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : \"transparent\"\n"
    "          }\n",
    "          CornerRectangle {\n"
    "            anchors.fill: parent\n"
    "            radius: Math.max(2, Style.cornerRadius)\n"
    "            color: backMouse.containsMouse ? Style.hoverFillFor(root.foreground, root.foreground) : \"transparent\"\n"
    "          }\n",
    "Tray.qml back-row CornerRectangle",
)

edit(
    "shell/plugins/bar/widgets/Tray.qml",
    "              Rectangle {\n"
    "                visible: !menuRow.modelData.isSeparator\n"
    "                anchors.fill: parent\n"
    "                radius: Math.max(2, Style.cornerRadius)\n"
    "                color: rowMouse.containsMouse && menuRow.modelData.enabled ? Style.hoverFillFor(root.foreground, root.foreground) : \"transparent\"\n"
    "              }\n",
    "              CornerRectangle {\n"
    "                visible: !menuRow.modelData.isSeparator\n"
    "                anchors.fill: parent\n"
    "                radius: Math.max(2, Style.cornerRadius)\n"
    "                color: rowMouse.containsMouse && menuRow.modelData.enabled ? Style.hoverFillFor(root.foreground, root.foreground) : \"transparent\"\n"
    "              }\n",
    "Tray.qml menu-row CornerRectangle",
)

edit(
    "shell/plugins/bar/widgets/Tray.qml",
    "  component TrayIcon: Item {\n"
    "    id: trayIconRoot\n"
    "    required property var icon\n"
    "    readonly property bool symbolic: root.iconIsSymbolic(icon)\n",
    "  component TrayIcon: Item {\n"
    "    id: trayIconRoot\n"
    "    required property var icon\n"
    "    property color color: root.foreground\n"
    "    readonly property bool symbolic: root.iconIsSymbolic(icon)\n",
    "Tray.qml TrayIcon color property",
)

edit(
    "shell/plugins/bar/widgets/Tray.qml",
    "    Rectangle {\n"
    "      anchors.fill: trayIconImage\n"
    "      color: root.foreground\n"
    "      visible: trayIconRoot.symbolic\n",
    "    Rectangle {\n"
    "      anchors.fill: trayIconImage\n"
    "      color: trayIconRoot.color\n"
    "      visible: trayIconRoot.symbolic\n",
    "Tray.qml TrayIcon uses own color",
)

edit(
    "shell/plugins/bar/widgets/Tray.qml",
    "    TrayIcon {\n"
    "      x: Math.round((parent.width - width) / 2)\n"
    "      y: Math.round((parent.height - height) / 2)\n"
    "      width: Style.bar.iconSize\n"
    "      height: Style.bar.iconSize\n"
    "      icon: trayItemRoot.modelData.icon\n"
    "    }\n",
    "    TrayIcon {\n"
    "      color: root.bar ? root.bar.barForeground : root.foreground\n"
    "      x: Math.round((parent.width - width) / 2)\n"
    "      y: Math.round((parent.height - height) / 2)\n"
    "      width: Style.bar.iconSize\n"
    "      height: Style.bar.iconSize\n"
    "      icon: trayItemRoot.modelData.icon\n"
    "    }\n",
    "Tray.qml TrayItem uses bar foreground",
)

# --- agents/Panel.qml: CornerRectangle starter tile -------------------------
edit(
    "shell/plugins/agents/Panel.qml",
    "  component StarterTile: Rectangle {\n",
    "  component StarterTile: CornerRectangle {\n",
    "agents Panel.qml StarterTile CornerRectangle",
)
_own = os.path.join(root, "shell/plugins/agents/Panel.qml")
with open(_own, encoding="utf-8") as f:
    if "ownModelRecommended" in f.read():
        edit(
            "shell/plugins/agents/Panel.qml",
            "              Rectangle {\n"
            "                id: ownModelRecommended\n",
            "              CornerRectangle {\n"
            "                id: ownModelRecommended\n",
            "agents Panel.qml ownModelRecommended CornerRectangle",
        )
    else:
        print("agents Panel.qml ownModelRecommended not present at this pin, skipping")

# --- DesktopIcons / MenuBar consumers (absent at pinned 94a8c3c) ------------
for _p in ("shell/plugins/desktop-icons/DesktopIcons.qml", "shell/plugins/bar/widgets/MenuBar.qml"):
    if os.path.isfile(os.path.join(root, _p)):
        if _p.endswith("DesktopIcons.qml"):
            edit(_p, "import qs.Commons as Commons\n", "import qs.Commons as Commons\nimport qs.Ui\n", "DesktopIcons.qml imports qs.Ui")
            edit(_p, "            Rectangle {\n              anchors.centerIn: label\n", "            CornerRectangle {\n              anchors.centerIn: label\n", "DesktopIcons.qml plate CornerRectangle")
        else:
            edit(_p, "                  Rectangle {\n                    anchors.fill: parent\n                    visible: line.lit\n", "                  CornerRectangle {\n                    anchors.fill: parent\n                    visible: line.lit\n", "MenuBar.qml row CornerRectangle")
    else:
        print("WARN: %s not in fork output at pinned SHA, skipping" % _p)

print("theme-consumers: %d edits applied" % changed)
