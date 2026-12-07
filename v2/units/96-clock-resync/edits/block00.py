import sys

root = sys.argv[1]

BAR = root + "/shell/plugins/panels/clock/BarWidget.qml"
PANEL = root + "/shell/plugins/panels/clock/Panel.qml"
WALL = root + "/shell/plugins/panels/clock/WallClock.qml"

BAR_REFRESH = '''  function refresh() {
    displayDate = new Date()
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }
'''
BAR_RESYNC = '''  function refresh() {
    displayDate = new Date()
    if (panelLoader.item && panelLoader.item.refresh) panelLoader.item.refresh()
  }

  // The timer stops during suspend, so after a wake the label kept the time
  // from before it for up to a minute. Resyncing re-reads the time and arms
  // its next tick from now, and onDateChanged below puts the result on the
  // label. Unlike refresh() this leaves a month the user is browsing in the
  // calendar where it is.
  function resync() {
    clock.resync()
    if (panelLoader.item && panelLoader.item.resync) panelLoader.item.resync()
  }
'''
BAR_IPC = '    function refresh(): void { root.broadcast("refresh") }'
BAR_IPC_RESYNC = ('    function refresh(): void { root.broadcast("refresh") }\n'
                  '    function resync(): void { root.broadcast("resync") }')

PANEL_REFRESH = '''  function refresh() {
    root.today = new Date()
    root.goToToday()
  }
'''
PANEL_RESYNC = '''  function refresh() {
    root.today = new Date()
    root.goToToday()
  }

  // The same catch-up for the calendar's own clock, which is how today moves
  // after a sleep that crossed midnight. Its onDateChanged keeps a browsed
  // month, where refresh() would send it back to today.
  function resync() {
    clock.resync()
  }
'''

WALL_ANCHOR = "  onStepChanged: arm()"
WALL_RESYNC = '''  // A timer started before suspend keeps counting down that old interval, so
  // after a wake (or a stepped system clock) the label stays stale until the
  // next tick. Re-read now and arm the next tick from here.
  function resync() {
    date = new Date()
    arm()
  }

  onStepChanged: arm()'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(path):
    try:
        with open(path) as f:
            return f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot add resync()" % path)


bar = _read(BAR)
panel = _read(PANEL)
wall = _read(WALL)

# BarWidget: resync() after refresh(), IPC resync after IPC refresh.
if 'function resync()' in bar and BAR_IPC_RESYNC in bar:
    print("BarWidget.qml resync already present, skipping")
else:
    if bar.count(BAR_REFRESH) != 1:
        _die('BarWidget refresh() anchor occurs %d times, want exactly 1' % bar.count(BAR_REFRESH))
    if bar.count(BAR_IPC) != 1:
        _die('BarWidget IPC refresh anchor occurs %d times, want exactly 1' % bar.count(BAR_IPC))
    if 'function resync()' in bar or 'broadcast("resync")' in bar:
        _die('BarWidget already half-patched (resync present but IPC resync missing, or vice versa)')
    bar = bar.replace(BAR_REFRESH, BAR_RESYNC, 1)
    bar = bar.replace(BAR_IPC, BAR_IPC_RESYNC, 1)
    print("patched: BarWidget.qml resync() + IPC resync")

# Panel: resync() after refresh().
if 'function resync()' in panel:
    print("Panel.qml resync already present, skipping")
else:
    if panel.count(PANEL_REFRESH) != 1:
        _die('Panel refresh() anchor occurs %d times, want exactly 1' % panel.count(PANEL_REFRESH))
    panel = panel.replace(PANEL_REFRESH, PANEL_RESYNC, 1)
    print("patched: Panel.qml resync()")

# WallClock: resync() before onStepChanged.
if 'function resync()' in wall:
    print("WallClock.qml resync already present, skipping")
else:
    if wall.count(WALL_ANCHOR) != 1:
        _die('WallClock onStepChanged anchor occurs %d times, want exactly 1' % wall.count(WALL_ANCHOR))
    wall = wall.replace(WALL_ANCHOR, WALL_RESYNC, 1)
    print("patched: WallClock.qml resync()")

# Validate the edited text BEFORE writing anything.
for label, text, needle in (
        ("BarWidget.qml", bar, BAR_IPC_RESYNC),
        ("Panel.qml", panel, "  function resync() {\n    clock.resync()\n  }"),
        ("WallClock.qml", wall, "  function resync() {\n    date = new Date()\n    arm()\n  }")):
    # Count definitions only: the BarWidget IPC line is
    # "function resync(): void", not a definition, so key on the
    # opening brace.
    if text.count("function resync() {") != 1:
        _die('%s has %d resync() definitions, want exactly 1' % (label, text.count("function resync() {")))
    if needle not in text:
        _die('%s lacks its resync body after edit' % label)
if bar.count(BAR_REFRESH) != 1 or panel.count(PANEL_REFRESH) != 1:
    _die('refresh() anchor changed by the edit, refusing to write')

with open(BAR, "w") as f:
    f.write(bar)
with open(PANEL, "w") as f:
    f.write(panel)
with open(WALL, "w") as f:
    f.write(wall)
print("QML edits verified (one resync() per file, refresh() anchors intact)")
