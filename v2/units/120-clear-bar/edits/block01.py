import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/bar/Bar.qml"

# hunk 1 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property string omarchyConfigDir: home + "/.config/hexciri"
OLD_0 = r"""  property string omarchyConfigDir: home + "/.config/hexciri"
  property var fallbackBarConfig: ({
    position: "top",
    background: "opaque",
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
"""

NEW_0 = r"""  property string omarchyConfigDir: home + "/.config/hexciri"
  property var fallbackBarConfig: ({
    position: "top",
    background: "none",
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
"""

# hunk 2 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property bool requestedTransparent: false
OLD_1 = r"""  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // A see-through bar that Hyprland blurs behind (the bar-glassy toggle), so
  // its theme background stays faintly. A transparent bar wins over it.
  property bool glassy: false
"""

NEW_1 = r"""  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // A soft edge gradient behind a clear bar when the wallpaper strip cannot
  // hold readable contrast on its own, matching the dock's mist.
  property bool barMist: false
  // The shell has just started. A bar going clear at runtime keeps its
  // background until its text color is known, but at startup there is no bar
  // on screen to keep: holding the background there shows a solid bar for the
  // second the color takes, then drops it. So a starting bar goes clear at
  // once, in the theme's text color until its own arrives.
  property bool starting: true
  // A see-through bar that Hyprland blurs behind (the bar-glassy toggle), so
  // its theme background stays faintly. A transparent bar wins over it.
  property bool glassy: false
"""

# hunk 3 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property color themeContrastForeground: Commons.Color.background
OLD_2 = r"""  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  property color barForeground: useTransparentForeground ? transparentForeground : themeForeground
  property bool foregroundAnimationEnabled: true
  property color background: Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(background.r, background.g, background.b, Math.min(background.a, 0.35))
  property color urgent: Commons.Color.bar.active
"""

NEW_2 = r"""  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  // While the Quake console is down, a clear or glassy bar fills in with the
  // theme background so it reads as the top of the console panel rather than a
  // strip of dimmed wallpaper, and its text goes back to the theme color. Every
  // screen's bar fills: the text color is one for the whole bar, like the
  // wallpaper-contrast color it replaces, so a screen left clear would show
  // theme text over its wallpaper.
  //
  // The monitor the console is open on, from Hyprland's activespecial events,
  // which land the moment it starts to slide. Moving it between screens can
  // report the open before the close, so a close only counts for its monitor.
  property string consoleMonitor: ""
  readonly property bool consoleShown: consoleMonitor !== ""

  function noteSpecial(workspace, monitorName) {
    if (workspace === "special:qconsole") consoleMonitor = monitorName
    else if (monitorName === consoleMonitor) consoleMonitor = ""
  }

  // 0 with the console up, 1 with it down, on the console's own slide timing
  // (qconsole.lua: specialWorkspaceIn speed 3, Out speed 2, easeOutQuint, which
  // Style.easeOut matches). The fill and the text both follow it, with the
  // bar's and every label's own color fades held off meanwhile: stacked, those
  // chase each other and leave text trailing well behind the icons.
  property real consoleBlend: consoleShown ? 1 : 0
  Behavior on consoleBlend {
    NumberAnimation {
      id: consoleBlendAnimation
      duration: Style.duration(root.consoleShown ? 300 : 200)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }
  // A binding, so it is already true when the console flips, before any color
  // moves.
  readonly property bool consoleFading: consoleBlendAnimation.running || consoleBlend !== (consoleShown ? 1 : 0)

  // Alpha is mixed too, so translucent theme text stays translucent.
  property color barForeground: useTransparentForeground ? Util.mix(transparentForeground, themeForeground, consoleBlend) : themeForeground
  property bool foregroundAnimationWanted: true
  readonly property bool foregroundAnimationEnabled: foregroundAnimationWanted && !consoleFading
  property color background: Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(background.r, background.g, background.b, Math.min(background.a, 0.35))
  property color urgent: Commons.Color.bar.active
"""

# hunk 4 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): // A theme change cross-fades the bar's colors. Cycling the background
OLD_3 = r"""
  // A theme change cross-fades the bar's colors. Cycling the background
  // between opaque, glassy and clear jumps, text color included.
  Behavior on barForeground { enabled: root.foregroundAnimationEnabled; ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  Behavior on background { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  Behavior on urgent { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
"""

NEW_3 = r"""
  // A theme change cross-fades the bar's colors. Cycling the background
  // between opaque, glassy and clear jumps, text color included.
  //
  // Everything on the bar that changes color with the theme or the wallpaper
  // moves on this one fade: text, icons, fill and mist. Widgets take
  // barForeground as it comes and add no fade of their own to it, which
  // would chase this one and trail behind.
  readonly property int colorFadeDuration: Style.duration(250)
  readonly property int colorFadeEasing: Easing.OutCubic
  Behavior on barForeground { enabled: root.foregroundAnimationEnabled; ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on background { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on urgent { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
"""

# hunk 5 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): position = normalizePosition(config.position)
OLD_4 = r"""    position = normalizePosition(config.position)
    // opaque, glassy or none; a config from before background says
    // transparent instead.
    var look = config.background || (config.transparent === true ? "none" : "opaque")
    setRequestedTransparency(look === "none")
    // A bar going clear waits for its text color before dropping its
    // background, so a glassy one stays glassy until then rather than
"""

NEW_4 = r"""    position = normalizePosition(config.position)
    // opaque, glassy or none; a config from before background says
    // transparent instead.
    var look = config.background || (config.transparent === false ? "opaque" : "none")
    setRequestedTransparency(look === "none")
    // A bar going clear waits for its text color before dropping its
    // background, so a glassy one stays glassy until then rather than
"""

# hunk 6 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): var nextTransparent = value === true
OLD_5 = r"""    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationEnabled = false
      useTransparentForeground = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
"""

NEW_5 = r"""    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationWanted = false
      useTransparentForeground = false
      barMist = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
"""

# hunk 7 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): restoreForegroundAnimation()
OLD_6 = r"""      restoreForegroundAnimation()
      return
    }
    scheduleTransparentForegroundRefresh()
  }
"""

NEW_6 = r"""      restoreForegroundAnimation()
      return
    }
    if (starting) transparent = true
    scheduleTransparentForegroundRefresh()
  }
"""

# hunk 8 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): function restoreForegroundAnimation() {
OLD_7 = r"""
  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationEnabled = true })
    })
  }
"""

NEW_7 = r"""
  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationWanted = true })
    })
  }
"""

# hunk 9 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): transparentForegroundTimer.restart()
OLD_8 = r"""    transparentForegroundTimer.restart()
  }

  function refreshTransparentForeground() {
    if (!requestedTransparent || transparentForegroundProc.running) return

    transparentForegroundProc.command = [
      "hexciri-bar-text-color",
      root.position,
"""

NEW_8 = r"""    transparentForegroundTimer.restart()
  }

  property bool transparentForegroundRefreshPending: false

  // A theme or background switch holds a still of the outgoing wallpaper over
  // the desktop while the new one loads underneath, then reveals it, on its
  // first intro frame where it has an intro. The bar's text color and mist
  // belong to what is on screen, so they keep to the old wallpaper until the
  // reveal and move to the new one's with it, in one motion. Two wallpapers
  // that both want the mist never see it leave.
  readonly property bool backgroundCovered: !!shell && !!shell.bootIntro && shell.bootIntro.themeToken !== ""
  onBackgroundCoveredChanged: settleTransparentForeground()

  // What an answer is for: the theme's colors, the bar's edge, and the
  // wallpaper, counted by its changes. An answer is used only while all of
  // it still stands (settleTransparentForeground). Widgets that shift while
  // it is worked out do not void it: it is used, and refined by asking again
  // (widgetSpansTimer), so a widget that never rests cannot hold the bar up.
  property int wallpaperSerial: 0
  function sampleKey() {
    return [colorHex(themeForeground), colorHex(themeContrastForeground), position, wallpaperSerial].join(" ")
  }
  // The key and widget stretches last asked with, and the answer once in.
  property string sampledKey: ""
  property string sampledSpans: ""
  property string sampledAnswer: ""

  // Uses the answer in hand once the wallpaper it is for is on screen, or
  // asks again where it has been overtaken. A background change keeps the
  // theme, so the answer worked out under the cover is ready the moment the
  // reveal starts. A theme change brings new colors at the reveal, and asks
  // then.
  function settleTransparentForeground() {
    if (backgroundCovered || !requestedTransparent) return
    if (sampledKey !== sampleKey()) refreshTransparentForeground()
    else if (sampledAnswer) applyTransparentForeground(sampledAnswer)
  }

  // The stretches of the bar that hold widgets, as "start-end" fractions of
  // its length, neighbours joined. hexciri-bar-text-color checks the wallpaper
  // behind each on its own, so a busy patch under the clock gets the mist
  // though the strip as a whole reads fine.
  function widgetSpans() {
    var spans = []
    // The wallpaper is sampled as one screen shows it, so the widgets are
    // read from one screen's bar: another's may be laid out differently.
    var screen = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.visible || slot.widgetWidth <= 0 || slot.widgetHeight <= 0) continue
      // Widgets in the tray's drawer are covered by the tray's own slot
      // while it is open, and clipped away while it is shut.
      if (slot.region === "tray") continue
      var win = slotWindow(slot)
      // A bar turning between horizontal and vertical keeps its old surface
      // for a moment, and its length then is not the bar's.
      if (!win || win.surfaceVertical !== vertical) continue
      if (!screen) screen = win.screen
      else if (!sameScreen(win.screen, screen)) continue
      var length = vertical ? win.height : win.width
      if (length <= 0) continue
      var point = slot.mapToItem(null, 0, 0)
      var start = (vertical ? point.y : point.x) / length
      var end = start + (vertical ? slot.height : slot.width) / length
      if (end <= start || end <= 0 || start >= 1) continue
      spans.push([Math.max(0, start), Math.min(1, end)])
    }
    spans.sort(function(a, b) { return a[0] - b[0] })
    var joined = []
    for (var j = 0; j < spans.length; j++) {
      var last = joined[joined.length - 1]
      if (last && spans[j][0] - last[1] <= 0.02) last[1] = Math.max(last[1], spans[j][1])
      else joined.push(spans[j])
    }
    // To a hundredth of the bar: its windows are a tenth of it wide, and a
    // widget a few pixels wider is not worth asking again for. Rounded
    // outward, so a small widget on a wide bar keeps a stretch of its own.
    return joined.map(span => (Math.floor(span[0] * 100) / 100).toFixed(2) + "-" + (Math.ceil(span[1] * 100) / 100).toFixed(2)).join(",")
  }

  // Widgets load and settle after the color is first asked for, and come,
  // go and change size afterwards. Each such change (noteWidgetsMoved) waits
  // for the layout to come to rest, then asks anew if the stretches moved.
  function noteWidgetsMoved() {
    if (requestedTransparent) widgetSpansTimer.restart()
  }
  // A tray drawer slid open widens its section only until the pointer leaves,
  // and a mist that came and went with it would be a flicker. Shutting moves
  // the widgets again, back to where they were asked about.
  function trayDrawerOut() {
    return moduleSlots.some(slot => slot && slot.activeItem && slot.activeItem.revealExtent > 0)
  }
  onModuleSlotsChanged: noteWidgetsMoved()
  Timer {
    id: widgetSpansTimer
    interval: 300
    onTriggered: {
      if (root.requestedTransparent && !root.trayDrawerOut() && root.widgetSpans() !== root.sampledSpans) root.scheduleTransparentForegroundRefresh()
    }
  }

  function refreshTransparentForeground() {
    if (!requestedTransparent) return
    if (transparentForegroundProc.running) {
      transparentForegroundRefreshPending = true
      return
    }
    transparentForegroundRefreshPending = false
    transparentForegroundTimer.stop()

    sampledKey = sampleKey()
    sampledSpans = widgetSpans()
    sampledAnswer = ""
    transparentForegroundProc.command = [
      "hexciri-bar-text-color",
      root.position,
"""

# hunk 10 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): root.position,
OLD_9 = r"""      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground)
    ]
    transparentForegroundProc.running = true
  }
"""

NEW_9 = r"""      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground),
      "--spans",
      sampledSpans
    ]
    transparentForegroundProc.running = true
  }
"""

# hunk 11 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
OLD_10 = r"""  onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
  onThemeContrastForegroundChanged: scheduleTransparentForegroundRefresh()

  Timer {
    id: transparentForegroundTimer
    interval: 120
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }
"""

NEW_10 = r"""  onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
  onThemeContrastForegroundChanged: scheduleTransparentForegroundRefresh()

  // The saved config lands a moment after the built-in one, and the text
  // color a second later; past that, the bar is one the user has seen.
  Timer {
    interval: 3000
    running: true
    onTriggered: root.starting = false
  }

  Timer {
    id: transparentForegroundTimer
    interval: 50
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }
"""

# hunk 12 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): stdout: SplitParser {
OLD_11 = r"""    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        if (!/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.foregroundAnimationEnabled = false
        root.transparentForeground = value
        if (root.requestedTransparent) {
          root.useTransparentForeground = true
          root.transparent = true
        }
        root.restoreForegroundAnimation()
      }
    }
  }

  // FileView also fires for any change in its path's parent directory, so watch
"""

NEW_11 = r"""    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        var useMist = value === "mist"
        if (!useMist && !/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.sampledAnswer = value
        root.settleTransparentForeground()
      }
    }
    onExited: {
      if (root.transparentForegroundRefreshPending) {
        root.transparentForegroundRefreshPending = false
        root.scheduleTransparentForegroundRefresh()
      }
    }
  }

  function applyTransparentForeground(value) {
    var useMist = value === "mist"
    // Jump when entering clear mode from opaque/glassy or at startup, but
    // cross-fade when switching wallpapers on an already-clear bar so the
    // text color glides with the mist fade.
    var animateForeground = root.transparent && !root.starting
    root.starting = false
    if (!animateForeground) root.foregroundAnimationWanted = false
    root.transparentForeground = useMist ? root.themeForeground : value
    if (root.requestedTransparent) {
      root.glassy = false
      root.barMist = useMist
      root.useTransparentForeground = !useMist
      root.transparent = true
    }
    if (!animateForeground) root.restoreForegroundAnimation()
  }

  // FileView also fires for any change in its path's parent directory, so watch
"""

# hunk 13 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): path: root.stateHome + "/hexciri/current/theme"
OLD_12 = r"""    path: root.stateHome + "/hexciri/current/theme"
    watchChanges: true
    printErrors: false
    onFileChanged: root.scheduleTransparentForegroundRefresh()
  }

  function runProcess(process) {
"""

NEW_12 = r"""    path: root.stateHome + "/hexciri/current/theme"
    watchChanges: true
    printErrors: false
    onFileChanged: {
      root.wallpaperSerial += 1
      root.scheduleTransparentForegroundRefresh()
    }
  }

  function runProcess(process) {
"""

# hunk 14 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): target: Hyprland
OLD_13 = r"""    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "fullscreen") Hyprland.refreshToplevels()
    }
  }
"""

NEW_13 = r"""    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "fullscreen") Hyprland.refreshToplevels()
      else if (event && String(event.name) === "activespecial") {
        var data = String(event.data || "")
        var comma = data.lastIndexOf(",")
        root.noteSpecial(data.slice(0, comma), data.slice(comma + 1))
        Hyprland.refreshMonitors()
      }
    }
  }
"""

# hunk 15 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): delegate: Component {
OLD_14 = r"""
    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
"""

NEW_14 = r"""
    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMistPanel {
        required property var modelData

        screen: modelData
"""

# hunk 16 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): }
OLD_15 = r"""    }
  }

  component BarPanel: PanelWindow {
    id: barWindow

    // Hiding parks the bar just past its screen edge instead of unmapping it.
    // Unmapping frees the layer surface and the whole scene graph, so every
"""

NEW_15 = r"""    }
  }

  // Soft background-tinted mist behind a clear bar when the wallpaper strip
  // cannot hold readable contrast on its own. Lives on the bottom layer so it
  // softens only the wallpaper and never clouds tiled or floating windows.
  // Stays mapped (empty) while in clear mode so fading in never loses its
  // opening frames to a ~150ms Wayland layer-surface remap.
  // How much of the mist is up, 0 to 1, moving with the text it sits behind
  // on the bar's one color fade. It is tinted with the bar's fill color. A
  // background switch's cover sits above the mist windows and draws the mist
  // itself from these (BackgroundIntro).
  property real mistLevel: barMist && !barHidden ? 1 : 0
  Behavior on mistLevel { NumberAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  function mistDepthFor(screen) {
    return Math.round(thicknessFor(screen) * 1.5)
  }

  component BarMistPanel: PanelWindow {
    id: mistWindow

    readonly property int depth: root.mistDepthFor(screen)

    visible: root.requestedTransparent && !root.barHidden
    color: "transparent"
    surfaceFormat.opaque: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "hexciri-bar-mist"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    anchors {
      top: root.position === "top" || root.vertical
      bottom: root.position === "bottom" || root.vertical
      left: root.position === "left" || !root.vertical
      right: root.position === "right" || !root.vertical
    }

    implicitWidth: root.vertical ? depth : 0
    implicitHeight: root.vertical ? 0 : depth

    EdgeMist {
      visible: root.mistLevel > 0
      anchors.fill: parent
      opacity: root.mistLevel
      tint: root.background
      edge: root.position
    }
  }

  component BarPanel: PanelWindow {
    id: barWindow

    onWidthChanged: root.noteWidgetsMoved()
    onHeightChanged: root.noteWidgetsMoved()

    // Hiding parks the bar just past its screen edge instead of unmapping it.
    // Unmapping frees the layer surface and the whole scene graph, so every
"""

# hunk 17 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): Rectangle {
OLD_16 = r"""      Rectangle {
        anchors.fill: parent
        color: root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)
      }

      Loader {
"""

NEW_16 = r"""      Rectangle {
        anchors.fill: parent
        color: root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)
      }

      // Fills a clear or glassy bar with the theme background while the Quake
      // console is down, along the same blend as the text (consoleBlend), so
      // the bar settles as the panel lands and clears as it retracts.
      Rectangle {
        anchors.fill: parent
        color: root.background
        visible: opacity > 0 && (root.transparent || root.glassy)
        opacity: root.consoleBlend
      }

      Loader {
"""

# hunk 18 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): parent: owner ? owner.widgetHolder : pool
OLD_17 = r"""    parent: owner ? owner.widgetHolder : pool
    width: widgetWidth
    height: widgetHeight

    Component.onCompleted: {
      if (pool) pool.addHost(host)
"""

NEW_17 = r"""    parent: owner ? owner.widgetHolder : pool
    width: widgetWidth
    height: widgetHeight
    onWidgetWidthChanged: root.noteWidgetsMoved()
    onWidgetHeightChanged: root.noteWidgetsMoved()

    Component.onCompleted: {
      if (pool) pool.addHost(host)
"""

# hunk 19 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): // Waiting in the pool, it keeps the edge it had, so a widget handed from
OLD_18 = r"""    // Waiting in the pool, it keeps the edge it had, so a widget handed from
    // one section to another hears only of the edge it lands with.
    onOwnerChanged: {
      if (!owner) {
        unplaced.restart()
        return
"""

NEW_18 = r"""    // Waiting in the pool, it keeps the edge it had, so a widget handed from
    // one section to another hears only of the edge it lands with.
    onOwnerChanged: {
      root.noteWidgetsMoved()
      if (!owner) {
        unplaced.restart()
        return
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10), (OLD_11, NEW_11), (OLD_12, NEW_12), (OLD_13, NEW_13), (OLD_14, NEW_14), (OLD_15, NEW_15), (OLD_16, NEW_16), (OLD_17, NEW_17), (OLD_18, NEW_18)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '  property bool barMist: false'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property string consoleMonitor: ""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  function widgetSpans() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property real mistLevel: barMist && !barHidden ? 1 : 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  function settleTransparentForeground() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property string sampledKey: ""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: Bar.qml clear-bar cluster (defaults, mist, Quake fill, widget spans)")
else:
    print("shell/plugins/bar/Bar.qml already present, skipping")
