import sys

fork = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(rel):
    try:
        with open(fork + "/" + rel, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        _die("%s not found in fork output" % rel)


def _write(rel, text):
    with open(fork + "/" + rel, "w", encoding="utf-8") as f:
        f.write(text)


def _once(text, old, new, what):
    n = text.count(old)
    if n == 0:
        _die("anchor missing for %s: %r" % (what, old[:80]))
    if n != 1:
        _die("anchor for %s occurs %d times, want exactly 1" % (what, n))
    return text.replace(old, new, 1)


# BarIndicator.qml: maintain the reveal for every block but "single".
rel = "shell/Ui/BarIndicator.qml"
s = _read(rel)
if 'maintainIndicatorReveal: indicatorBlock !== "single"' in s:
    print("BarIndicator: tooltip reveal already present, skipping")
else:
    s = _once(s, 'maintainIndicatorReveal: indicatorBlock === "inactive"',
              'maintainIndicatorReveal: indicatorBlock !== "single"',
              "BarIndicator maintainIndicatorReveal")
    _write(rel, s)
    print("patched: BarIndicator keeps the reveal for active/inactive blocks")

# WidgetButton.qml: per-item hover reporting + release the hold on destruction.
# Anchors are the live fork forms (patch 04's modifiers forwarding survives:
# the onClicked line is not touched by this patch).
rel = "shell/Ui/WidgetButton.qml"
s = _read(rel)
if "setIndicatorItemHovered(true, root)" in s and "setIndicatorItemHovered(false, root)" in s:
    print("WidgetButton: per-item hover reporting already present, skipping")
else:
    s = _once(s,
              "  Component.onDestruction: if (registeredBar && registeredBar.unregisterClickTarget) registeredBar.unregisterClickTarget(root)",
              "  Component.onDestruction: {\n"
              "    if (root.maintainIndicatorReveal && root.revealHost && root.revealHost.setIndicatorItemHovered)\n"
              "      root.revealHost.setIndicatorItemHovered(false, root)\n"
              "    if (registeredBar && registeredBar.unregisterClickTarget) registeredBar.unregisterClickTarget(root)\n"
              "  }",
              "WidgetButton onDestruction")
    s = _once(s, "root.revealHost.setIndicatorItemHovered(true)",
              "root.revealHost.setIndicatorItemHovered(true, root)",
              "WidgetButton onEntered hover report")
    s = _once(s, "root.revealHost.setIndicatorItemHovered(false)",
              "root.revealHost.setIndicatorItemHovered(false, root)",
              "WidgetButton onExited hover report")
    _write(rel, s)
    print("patched: WidgetButton reports hover per item and releases it on destruction")

# Indicators.qml: track hovered items (not one shared bool) and drop the
# hidden-block hover zone below the icons so their mouse areas get hover.
rel = "shell/plugins/bar/widgets/Indicators.qml"
s = _read(rel)
if "hoveredIndicatorItems" in s and "    z: -1" in s:
    print("Indicators: per-item hover tracking + zone below icons already present, skipping")
else:
    s = _once(s, "  property bool indicatorItemHovered: false",
              "  property var hoveredIndicatorItems: []\n"
              "  readonly property bool indicatorItemHovered: hoveredIndicatorItems.length > 0",
              "Indicators hoveredIndicatorItems")
    s = _once(s,
              "  function setIndicatorItemHovered(hovered) {\n"
              "    indicatorItemHovered = hovered\n"
              "    syncHoverReveal()\n"
              "  }",
              "  function setIndicatorItemHovered(hovered, item) {\n"
              "    var items = hoveredIndicatorItems.filter(function(hoveredItem) { return hoveredItem !== item })\n"
              "    if (hovered) items.push(item)\n"
              "    hoveredIndicatorItems = items\n"
              "    syncHoverReveal()\n"
              "  }",
              "Indicators setIndicatorItemHovered(item)")
    s = _once(s,
              "  // reopening in a loop. Above the icons, which a hover handler doesn't block.",
              "  // reopening in a loop. Below the icons so their mouse areas receive hover;\n"
              "  // the icons themselves keep the inactive block revealed while hovered.",
              "Indicators hiddenBlockZone comment")
    s = _once(s,
              '  Item {\n    objectName: "hiddenBlockZone"\n',
              '  Item {\n    objectName: "hiddenBlockZone"\n    z: -1\n',
              "Indicators hiddenBlockZone z")
    _write(rel, s)
    print("patched: Indicators tracks hovered items and hides its zone below the icons")

# --- validation: the new forms are present exactly once, the old forms gone.
for rel, new, old in [
    ("shell/Ui/BarIndicator.qml",
     'maintainIndicatorReveal: indicatorBlock !== "single"',
     'maintainIndicatorReveal: indicatorBlock === "inactive"'),
    ("shell/Ui/WidgetButton.qml",
     "setIndicatorItemHovered(true, root)", "setIndicatorItemHovered(true)"),
    ("shell/Ui/WidgetButton.qml",
     "setIndicatorItemHovered(false, root)", "setIndicatorItemHovered(false)"),
    ("shell/plugins/bar/widgets/Indicators.qml",
     "property var hoveredIndicatorItems: []", "property bool indicatorItemHovered: false"),
    ("shell/plugins/bar/widgets/Indicators.qml",
     "function setIndicatorItemHovered(hovered, item)",
     "function setIndicatorItemHovered(hovered) {"),
    ("shell/plugins/bar/widgets/Indicators.qml",
     "    z: -1", "Above the icons, which a hover handler doesn't block."),
]:
    text = _read(rel)
    # (false, root) is expected twice: onDestruction releases the hold AND
    # onExited reports leaving; (true, root) only once, onEntered.
    want = 2 if new == "setIndicatorItemHovered(false, root)" else 1
    if text.count(new) != want:
        _die("%s: %r occurs %d times after edit, want exactly %d" % (rel, new[:60], text.count(new), want))
    if old in text:
        _die("%s: old form still present after edit: %r" % (rel, old[:60]))
# Patch 04's modifiers forwarding and patch 23's id validation must survive.
wb = _read("shell/Ui/WidgetButton.qml")
if "signal pressed(int button, int modifiers)" not in wb:
    _die("patch 04 modifiers forwarding lost in WidgetButton.qml")
if "triggerPress(mouse.button, mouse.modifiers)" not in wb:
    _die("patch 04 onClicked modifiers lost in WidgetButton.qml")
ind = _read("shell/plugins/bar/widgets/Indicators.qml")
if "/^[A-Za-z0-9_-]+$/.test(indicatorSlot.indicatorId)" not in ind:
    _die("patch 23 indicator-id validation lost in Indicators.qml")
if 'moduleName: "hexciri.indicators"' not in ind:
    _die("hexciri moduleName rename lost in Indicators.qml")
print("bar tooltips validate (3 files, prior patch 04/23 deltas intact)")
