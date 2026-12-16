import sys

root = sys.argv[1]
changed = 0


def edit(old, new, label):
    global changed
    fp = root + "/shell/Ui/KeyboardPanel.qml"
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


# --- #23221: panels in left/right bar sections align to that end ---
edit("""  readonly property real barW: anchorWindow ? anchorWindow.width : screenW
  readonly property real barH: anchorWindow ? anchorWindow.height : 0
""",
     """  readonly property real barW: anchorWindow ? anchorWindow.width : screenW
  readonly property real barH: anchorWindow ? anchorWindow.height : 0
  readonly property string sectionAlign: {
    const _ = [open, bar ? bar.layoutConfig : null, anchorWatcher.transform]
    return bar && typeof bar.popoutAlignOf === "function" ? bar.popoutAlignOf(coordinatorKey) : ""
  }
""",
     "keyboard panel asks its section for alignment")

edit("""    } else if (barPos === "bottom") {
      x = anchorScreenPos.x + anchorW / 2 - contentWidth / 2
      y = screenH - barThickness - drawnHeight - gap
    } else if (barPos === "left") {
      x = barThickness + gap
      y = anchorScreenPos.y + anchorH / 2 - drawnHeight / 2
    } else if (barPos === "right") {
      x = screenW - barThickness - contentWidth - gap
      y = anchorScreenPos.y + anchorH / 2 - drawnHeight / 2
    } else { // "top" (default)
      x = anchorScreenPos.x + anchorW / 2 - contentWidth / 2
      y = barThickness + gap
    }
""",
     """    } else if (barPos === "left" || barPos === "right") {
      x = barPos === "left" ? barThickness + gap : screenW - barThickness - contentWidth - gap
      y = sectionAlign === "start" ? margin
        : (sectionAlign === "end" ? screenH - drawnHeight - margin
          : anchorScreenPos.y + anchorH / 2 - drawnHeight / 2)
    } else { // "top" (default) or "bottom"
      x = sectionAlign === "start" ? margin
        : (sectionAlign === "end" ? screenW - contentWidth - margin
          : anchorScreenPos.x + anchorW / 2 - contentWidth / 2)
      y = barPos === "bottom" ? screenH - barThickness - drawnHeight - gap : barThickness + gap
    }
""",
     "keyboard panel card follows the section edge")

# --- #23371: the tray drawer stays open while a closing card fades ---
edit("""  visible: open || card.opacity > 0 || popoutSwitching
""",
     """  visible: open || card.opacity > 0 || popoutSwitching || returningPointer
""",
     "the panel stays visible while the pointer returns")

edit("""  onBackingWindowVisibleChanged: beginFocusPrime()
""",
     """  onBackingWindowVisibleChanged: beginFocusPrime()
  onVisibleChanged: forgetCard()
""",
     "forget the card when the panel hides")

edit("""  mask: Region {
    item: root.yielding ? card : null
    width: root.screenW
    height: root.screenH
  }
""",
     """  mask: Region {
    item: root.open && root.yielding ? card : null
    width: root.open ? root.screenW : 0
    height: root.open ? root.screenH : 0
  }
""",
     "closing panel yields the pointer at once")

edit("""  onOpenChanged: {
    heightLive = false
    if (open) {
      heightSettle.restart()
""",
     """  onOpenChanged: {
    heightLive = false
    if (open) {
      returningPointer = true
      heightSettle.restart()
""",
     "opening arms the pointer return")

edit("""  Timer {
    id: focusPrimeTimer
""",
     """  // With animations off there's no fade to wait out, so the window stays for
  // the frame that empties its mask: once the next one starts, the bar has the
  // pointer back.
  property bool returningPointer: false
  FrameAnimation {
    running: root.returningPointer && !root.open
    onTriggered: if (currentFrame > 0) root.returningPointer = false
  }

  Timer {
    id: focusPrimeTimer
""",
     "one frame for the emptied mask")

edit("""  // Already true as `open` flips, before onOpenChanged marks the switch, so
""",
     """  // Once the card is gone. The bar ignores it if another panel has taken over.
  function forgetCard() {
    if (visible || !bar || typeof bar.notePopoutCard !== "function") return
    bar.notePopoutCard(null, coordinatorKey)
  }

  // Already true as `open` flips, before onOpenChanged marks the switch, so
""",
     "forgetCard clears the bar's last card")

print("keyboard panel section alignment and pointer return: %d edits applied" % changed)
