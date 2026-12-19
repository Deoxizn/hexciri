import sys

root = sys.argv[1]
fp = root + "/shell/plugins/bar/widgets/Indicators.qml"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


edit('  }\n  onFixedAtStartChanged: syncInactiveIndicatorModel()\n\n  // Only the tree for the current orientation exists (see orientationLoader\n  // below); its wrapper keeps the stock sizing expressions, so the root\'s\n  // implicit size still follows the blocks synchronously rather than waiting\n  // on a positioner\'s polish.\n  implicitWidth: orientationLoader.item ? orientationLoader.item.implicitWidth : 0\n  implicitHeight: orientationLoader.item ? orientationLoader.item.implicitHeight : 0\n\n  ShellIpc {\n    target: "hexciri.indicators"\n',
     '  }\n  onFixedAtStartChanged: syncInactiveIndicatorModel()\n\n  // Give hidden icons a hover target even with no active icons, without\n  // borrowing space from neighbouring widgets.\n  readonly property real peekLength: {\n    var item = orientationLoader.item\n    if (!item || (root.vertical ? item.implicitHeight : item.implicitWidth) > 0) return 0\n    // Zero theme spacing still needs a pointer target.\n    return Math.min(Style.space(8) || 8, item.inactiveLength)\n  }\n  implicitWidth: orientationLoader.item ? Math.max(orientationLoader.item.implicitWidth, root.vertical ? 0 : peekLength) : 0\n  implicitHeight: orientationLoader.item ? Math.max(orientationLoader.item.implicitHeight, root.vertical ? peekLength : 0) : 0\n\n  ShellIpc {\n    target: "hexciri.indicators"\n',
     'indicators hunk 1')

edit('    sourceComponent: root.vertical ? verticalIndicatorsTree : horizontalIndicatorsTree\n  }\n\n  // Where the hidden icons would show: hovering there reveals them, and the\n  // rest of the bar leaves them hidden. Hidden, they take no room, so the zone\n  // reaches past the widget on the side they grow toward. Revealed, it keeps\n  // half that reach: in the centered box the widget slides half its growth\n  // back the other way as the box re-centers, and a zone that stopped at the\n  // widget\'s edge would lose the pointer that opened it, closing and\n  // reopening in a loop. Below the icons so their mouse areas receive hover;\n  // the icons themselves keep the inactive block revealed while hovered.\n  Item {\n    objectName: "hiddenBlockZone"\n    z: -1\n\n    readonly property real reach: (orientationLoader.item ? orientationLoader.item.inactiveLength : 0) * (root.revealInactiveIndicators ? 0.5 : 1)\n    readonly property real alongStart: root.fixedAtStart ? 0 : -reach\n    readonly property real alongLength: (root.vertical ? root.implicitHeight : root.implicitWidth) + reach\n\n    x: root.vertical ? 0 : alongStart\n    y: root.vertical ? alongStart : 0\n    width: root.vertical ? root.implicitWidth : alongLength\n    height: root.vertical ? alongLength : root.implicitHeight\n\n    HoverHandler {\n      onHoveredChanged: root.setIndicatorAreaHovered(hovered)\n',
     '    sourceComponent: root.vertical ? verticalIndicatorsTree : horizontalIndicatorsTree\n  }\n\n  // Below the icons so their mouse areas receive hover; the icons themselves\n  // keep the inactive block revealed while hovered.\n  Item {\n    objectName: "hiddenBlockZone"\n    z: -1\n    anchors.fill: parent\n\n    HoverHandler {\n      onHoveredChanged: root.setIndicatorAreaHovered(hovered)\n',
     'indicators hunk 2')

print("hidden indicator peek: %d edits applied" % changed)
