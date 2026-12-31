import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- BorderGeometry: image borders need the overlay path ---
edit(
    "shell/Commons/BorderGeometry.js",
    "  return !!(spec.bevel && spec.bevel.length > 0) || !!(spec.gradient && spec.gradient.enabled) || !isUniform(spec.widths)\n",
    "  return !!spec.image || !!(spec.bevel && spec.bevel.length > 0) || !!(spec.gradient && spec.gradient.enabled) || !isUniform(spec.widths)\n",
    "BorderGeometry.js needsOverlay image",
)

# --- BarIconButton: visual size may be themed per widget ---
edit(
    "shell/Ui/BarIconButton.qml",
    "  readonly property real visualIconSize: Style.bar.iconSize\n",
    "  property real visualIconSize: Style.bar.iconSize\n",
    "BarIconButton.qml visualIconSize settable",
)

# --- Workspaces: theme pictures for each workspace ---
edit(
    "shell/plugins/bar/widgets/Workspaces.qml",
    "import qs.Commons\n"
    "import qs.Ui\n",
    "import qs.Commons\n"
    "import qs.Commons as Commons\n"
    "import qs.Ui\n",
    "Workspaces.qml imports Commons alias",
)
edit(
    "shell/plugins/bar/widgets/Workspaces.qml",
    "        bar: root.bar\n"
    "        text: shown ? root.modeGlyph(root.activeMode) : (slot === root.slots ? \"0\" : String(slot))\n"
    "        opacity: occupied || shown ? 1 : 0.5\n",
    "        bar: root.bar\n"
    "        // A theme's own picture for each workspace takes the number's place.\n"
    "        readonly property string picture: String((shown ? root.setting(\"imageActive\", \"\") : occupied ? \"\" : root.setting(\"imageEmpty\", \"\")) || root.setting(\"image\", \"\"))\n"
    "        labelVisible: picture === \"\"\n"
    "\n"
    "        Image {\n"
    "          anchors.centerIn: parent\n"
    "          visible: parent.picture !== \"\"\n"
    "          source: visible ? \"file://\" + Commons.Color.currentThemePath + \"/\" + parent.picture : \"\"\n"
    "          height: Style.space(root.setting(\"imageSize\", 14))\n"
    "          width: Style.space(20)\n"
    "          fillMode: Image.PreserveAspectFit\n"
    "          mipmap: true\n"
    "          scale: parent.pressScale\n"
    "        }\n"
    "\n"
    "        text: shown ? root.modeGlyph(root.activeMode) : (slot === root.slots ? \"0\" : String(slot))\n"
    "        opacity: occupied || shown || root.setting(\"imageEmpty\", \"\") !== \"\" ? 1 : 0.5\n",
    "Workspaces.qml picture per workspace",
)

# --- Menu BarWidget: theme mark from theme icons ---
edit(
    "shell/plugins/menu/BarWidget.qml",
    "BarWidget {\n"
    "  id: root\n"
    "  moduleName: \"hexciri.menu\"\n"
    "\n"
    "  implicitWidth: button.implicitWidth\n"
    "  implicitHeight: button.implicitHeight\n"
    "\n"
    "  BarIconButton {\n"
    "    id: button\n"
    "    anchors.fill: parent\n"
    "    bar: root.bar\n"
    "    text: \"\\uf303\"\n"
    "    fontFamily: \"JetBrainsMono Nerd Font\"\n",
    "BarWidget {\n"
    "  id: root\n"
    "  moduleName: \"hexciri.menu\"\n"
    "\n"
    "  readonly property bool themeMark: setting(\"mark\", \"\") === \"theme\" && Style.bar.iconFamily !== \"\"\n"
    "\n"
    "  implicitWidth: button.implicitWidth\n"
    "  implicitHeight: button.implicitHeight\n"
    "\n"
    "  BarIconButton {\n"
    "    id: button\n"
    "    anchors.fill: parent\n"
    "    bar: root.bar\n"
    "    text: \"\\uf303\"\n"
    "    fontFamily: root.themeMark ? Style.bar.iconFamily : \"JetBrainsMono Nerd Font\"\n"
    "    visualIconSize: root.themeMark ? Number(root.setting(\"markSize\", Style.bar.iconSize)) : Style.bar.iconSize\n"
    "    slotSize: Style.bar.iconSlot + visualIconSize - Style.bar.iconSize\n",
    "menu BarWidget theme mark",
)

# --- Menu: theme picture over the menu + chrome accounting ---
edit(
    "shell/plugins/menu/Menu.qml",
    "  property int contentSpacing: Style.spacing.md\n"
    "  property int baseRowHeight: Math.max(Style.space(50), Style.font.body + Style.spacing.rowPaddingX * 2)\n",
    "  property int contentSpacing: Style.spacing.md\n"
    "  // A theme's picture over the menu, from [menu] art.\n"
    "  readonly property string art: root.dmenuActive ? \"\" : String(Border.value(\"menu\", \"art\"))\n"
    "  readonly property int artHeight: root.art === \"\" ? 0 : Style.space(Number(Border.value(\"menu\", \"art-height\")))\n"
    "  // What the card holds besides its rows.\n"
    "  readonly property int cardChrome: contentMargin * 2 + Border.top(borderSpec) + Border.bottom(borderSpec) + headerHeight + (artHeight > 0 ? artHeight + contentSpacing : 0)\n"
    "  property int baseRowHeight: Math.max(Style.space(50), Style.font.body + Style.spacing.rowPaddingX * 2)\n",
    "Menu.qml art properties",
)
edit(
    "shell/plugins/menu/Menu.qml",
    "  property int cardHeight: root.dmenuActive\n"
    "    ? Math.min(contentMargin * 2 + headerHeight + (mode === \"input\" ? 0 : contentSpacing + visibleRowsHeight), panel.height - Style.gapsOut * 2)\n"
    "    : Math.min(contentMargin * 2 + headerHeight + contentSpacing + visibleRowsHeight, panel.height - Style.gapsOut * 2)\n",
    "  property int cardHeight: root.dmenuActive\n"
    "    ? Math.min(cardChrome + (mode === \"input\" ? 0 : contentSpacing + visibleRowsHeight), panel.height - Style.gapsOut * 2)\n"
    "    : Math.min(cardChrome + contentSpacing + visibleRowsHeight, panel.height - Style.gapsOut * 2)\n",
    "Menu.qml cardHeight art chrome",
)
edit(
    "shell/plugins/menu/Menu.qml",
    "    var available = panel.height - top - Style.gapsOut - root.contentMargin * 2 - root.headerHeight - root.contentSpacing\n",
    "    var available = panel.height - top - Style.gapsOut - root.cardChrome - root.contentSpacing\n",
    "Menu.qml availableRowsHeight art chrome",
)
edit(
    "shell/plugins/menu/Menu.qml",
    "        spacing: root.contentSpacing\n"
    "\n"
    "        Rectangle {\n"
    "          width: parent.width\n"
    "          height: root.headerHeight\n",
    "        spacing: root.contentSpacing\n"
    "\n"
    "        Image {\n"
    "          visible: root.art !== \"\"\n"
    "          source: visible ? \"file://\" + Commons.Color.currentThemePath + \"/\" + root.art : \"\"\n"
    "          width: parent.width\n"
    "          height: root.artHeight\n"
    "          fillMode: Image.PreserveAspectFit\n"
    "          mipmap: true\n"
    "        }\n"
    "\n"
    "        Rectangle {\n"
    "          width: parent.width\n"
    "          height: root.headerHeight\n",
    "Menu.qml art image",
)

# --- OSD: configured corner/edge + popups background ---
edit(
    "shell/plugins/osd/Osd.qml",
    "Item {\n"
    "  id: root\n"
    "\n"
    "  readonly property bool opened: Commons.OsdState.opened\n",
    "Item {\n"
    "  id: root\n"
    "\n"
    "  property var shell: null\n"
    "  // Where shell.json's osd.position puts it: top, bottom, a corner or center.\n"
    "  readonly property string position: String(shell?.shellConfig?.osd?.position || \"bottom\")\n"
    "\n"
    "  readonly property bool opened: Commons.OsdState.opened\n",
    "Osd.qml position property",
)
edit(
    "shell/plugins/osd/Osd.qml",
    "    OsdCard {\n"
    "      id: card\n"
    "      anchors.horizontalCenter: parent.horizontalCenter\n"
    "      anchors.bottom: parent.bottom\n"
    "      anchors.bottomMargin: Style.space(67)\n"
    "      shown: panel.shown\n"
    "    }\n",
    "    OsdCard {\n"
    "      id: card\n"
    "      readonly property int edge: Style.space(67)\n"
    "      x: root.position.endsWith(\"-left\") ? edge : root.position.endsWith(\"-right\") ? parent.width - width - edge : Math.round((parent.width - width) / 2)\n"
    "      y: root.position === \"center\" ? Math.round((parent.height - height) / 2) : root.position.startsWith(\"top\") ? edge : parent.height - height - edge\n"
    "      shown: panel.shown\n"
    "    }\n",
    "Osd.qml card placement",
)
edit(
    "shell/Ui/OsdCard.qml",
    "  color: Util.alpha(Commons.Color.background, 0.97)\n",
    "  color: Util.alpha(Commons.Color.popups.background, 0.97)\n",
    "OsdCard.qml popups background",
)

# --- notifications: theme position/corner ---
edit(
    "shell/plugins/notifications/Delivery.js",
    "  return {\n"
    "    top: (position === \"top\" ? bar : 0) + edge,\n"
    "    right: (position === \"right\" ? bar : 0) + edge\n"
    "  }\n",
    "  return {\n"
    "    top: (position === \"top\" ? bar : 0) + edge,\n"
    "    right: (position === \"right\" ? bar : 0) + edge,\n"
    "    bottom: (position === \"bottom\" ? bar : 0) + edge,\n"
    "    left: (position === \"left\" ? bar : 0) + edge\n"
    "  }\n",
    "Delivery.js deckMargins all edges",
)
edit(
    "shell/plugins/notifications/Service.qml",
    "  // ------------------------------------------------------------- the bar\n"
    "  //\n"
    "  // The deck hangs from the top-right corner, so it clears the bar only when\n"
    "  // the bar is on the top or right edge and visible.\n"
    "  readonly property var barRef: shell && shell.bar ? shell.bar : null\n",
    "  // ------------------------------------------------------------- the bar\n"
    "  //\n"
    "  // The deck hangs in the corner shell.json's notifications.position names, the\n"
    "  // top right unless set, and clears the bar when that is on an edge it touches.\n"
    "  readonly property string corner: String(notificationsConfig.position || \"top-right\")\n"
    "  readonly property bool onLeft: corner.endsWith(\"-left\")\n"
    "  readonly property bool atBottom: corner.startsWith(\"bottom\")\n"
    "  readonly property var barRef: shell && shell.bar ? shell.bar : null\n",
    "notifications Service corner properties",
)
edit(
    "shell/plugins/notifications/Service.qml",
    "    var room = screen.height - marginsFor(targetDisplayName).top - gap\n",
    "    var room = screen.height - (atBottom ? marginsFor(targetDisplayName).bottom : marginsFor(targetDisplayName).top) - gap\n",
    "notifications Service reachable bottom margin",
)
edit(
    "shell/plugins/notifications/Service.qml",
    "      // Constant width and full height, so the buffer is allocated once.\n"
    "      anchors { top: true; bottom: true; right: true }\n"
    "      implicitWidth: clipper.width + Style.space(10)\n",
    "      // Constant width and full height, so the buffer is allocated once.\n"
    "      anchors { top: true; bottom: true; right: !service.onLeft; left: service.onLeft }\n"
    "      implicitWidth: clipper.width + Style.space(10)\n",
    "notifications Service surface anchors side",
)
edit(
    "shell/plugins/notifications/Service.qml",
    "      Item {\n"
    "        id: clipper\n"
    "        visible: surface.showingNotifications\n"
    "        anchors.right: parent.right\n"
    "        anchors.top: parent.top\n"
    "        anchors.topMargin: surface.margins.top\n"
    "        // Room for the arrival's scale animation, and the gap from the edge.\n"
    "        readonly property int motionInset: Style.spacing.sm\n"
    "        width: service.notificationWidth + motionInset + surface.margins.right\n"
    "        height: deck.y + deck.height + motionInset\n"
    "        clip: true\n",
    "      Item {\n"
    "        id: clipper\n"
    "        visible: surface.showingNotifications\n"
    "        x: service.onLeft ? 0 : parent.width - width\n"
    "        y: service.atBottom ? parent.height - height - surface.margins.bottom : surface.margins.top\n"
    "        // Room for the arrival's scale animation, and the gap from the edge.\n"
    "        readonly property int motionInset: Style.spacing.sm\n"
    "        width: service.notificationWidth + motionInset + (service.onLeft ? surface.margins.left : surface.margins.right)\n"
    "        height: deck.y + deck.height + motionInset\n"
    "        clip: true\n",
    "notifications Service clipper corner placement",
)
edit(
    "shell/plugins/notifications/Service.qml",
    "        Item {\n"
    "          id: deck\n"
    "          x: clipper.motionInset\n"
    "          width: service.notificationWidth\n",
    "        Item {\n"
    "          id: deck\n"
    "          x: service.onLeft ? surface.margins.left : clipper.width - width - surface.margins.right\n"
    "          width: service.notificationWidth\n",
    "notifications Service deck side x",
)

print("theme frames, pictures, OSD and notifications: %d edits applied" % changed)
