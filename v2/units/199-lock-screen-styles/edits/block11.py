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


# --- LockView.qml: lock.layout, splash mark, clock, themed widgets, blur ---
edit(
    "shell/plugins/lock/LockView.qml",
    "import QtQuick\n"
    "import QtQuick.Effects\n"
    "import qs.Commons\n",
    "import QtQuick\n"
    "import QtQuick.Effects\n"
    "import Quickshell\n"
    "import qs.Commons\n",
    "LockView.qml imports Quickshell",
)

edit(
    "shell/plugins/lock/LockView.qml",
    '  // Asks the lock service whether a key press only woke the displays.\n'
    '  property var takeWakeKey: function() { return false }\n'
    '\n'
    '  // shell.json\'s lock.style: "clock", "line" or "corner" add the time and the\n'
    '  // network and battery state around the field. Anything else is the plain lock.\n'
    '  property string style: "plain"\n'
    '  property int clockResyncs: 0\n'
    '\n'
    '\n'
    '  readonly property bool statusShown: ["clock", "line", "corner"].indexOf(style) !== -1\n',
    '  // Asks the lock service whether a key press only woke the displays.\n'
    '  property var takeWakeKey: function() { return false }\n'
    '\n'
    '  property date now: new Date()\n'
    '  property string timeFormat: ""\n'
    '\n'
    '  // shell.json\'s lock: "clock" has a large clock over the field, "corner" a\n'
    '  // small one in the corner, and "splash" looks like the drive unlock screen.\n'
    '  // "theme" is a theme\'s own: the field where position and offset put it, with\n'
    '  // what widgets lists around it. Anything else is the field alone.\n'
    '  property var config: ({})\n'
    '  property var shades: null\n'
    '  readonly property string layout: String(config.layout || "")\n'
    '  readonly property bool splash: layout === "splash"\n'
    '  readonly property bool cornerClock: layout === "corner"\n'
    '  readonly property bool themed: layout === "theme"\n'
    '  // The legacy lock.style readout still drives the field when no modern\n'
    '  // layout (or the plain "field" one) was chosen.\n'
    '  readonly property bool legacyLayout: layout === "" || layout === "field"\n'
    '\n'
    '  // shell.json\'s lock.style: "clock", "line" or "corner" add the time and the\n'
    '  // network and battery state around the field. Anything else is the plain lock.\n'
    '  property string style: "plain"\n'
    '  property int clockResyncs: 0\n'
    '\n'
    '\n'
    '  readonly property bool statusShown: root.legacyLayout && ["clock", "line", "corner"].indexOf(style) !== -1\n',
    "LockView.qml lock.layout shape + legacy status gate",
)

edit(
    "shell/plugins/lock/LockView.qml",
    "  Rectangle {\n"
    "    anchors.fill: parent\n"
    "    color: Commons.Color.background\n"
    "\n"
    "    BackgroundMedia {\n"
    "      id: wallpaper\n"
    "      objectName: \"lockWallpaper\"\n"
    "      anchors.fill: parent\n"
    "      path: root.loadBackground ? (root.video ? root.videoPosterPath : root.backgroundPath) : \"\"\n",
    "  Rectangle {\n"
    "    anchors.fill: parent\n"
    "    color: root.splash ? Commons.Color.splashBackground : Commons.Color.background\n"
    "\n"
    "    BackgroundMedia {\n"
    "      id: wallpaper\n"
    "      objectName: \"lockWallpaper\"\n"
    "      anchors.fill: parent\n"
    "      path: root.loadBackground && !root.splash ? (root.video ? root.videoPosterPath : root.backgroundPath) : \"\"\n",
    "LockView.qml splash background and wallpaper skip",
)

edit(
    "shell/plugins/lock/LockView.qml",
    "    MultiEffect {\n"
    "      anchors.fill: wallpaper\n"
    "      source: wallpaper\n"
    "      autoPaddingEnabled: false\n"
    "      blurEnabled: root.loadBackground && wallpaper.ready\n"
    "      blur: 1.0\n"
    "      blurMax: 128\n"
    "      blurMultiplier: 1.25\n"
    "      contrast: -0.08\n"
    "    }\n"
    "\n"
    "    MouseArea {\n",
    "    MultiEffect {\n"
    "      anchors.fill: wallpaper\n"
    "      source: wallpaper\n"
    "      autoPaddingEnabled: false\n"
    "      blurEnabled: root.loadBackground && wallpaper.ready && root.config.blur !== false\n"
    "      blur: 1.0\n"
    "      blurMax: 128\n"
    "      blurMultiplier: 1.25\n"
    "      contrast: -0.08\n"
    "    }\n"
    "\n"
    "    Loader {\n"
    "      id: mark\n"
    "      objectName: \"lockMark\"\n"
    "      transformOrigin: Item.Top\n"
    "      scale: item ? Util.clamp((inputField.y - 16) / Math.max(1, item.markBottom), 0, 1) : 1\n"
    "      anchors.fill: parent\n"
    "      active: root.splash && root.loadBackground\n"
    "      source: Util.fileUrl(Quickshell.env(\"HEXCIRI_PATH\") + \"/default/splash/ui/Mark.qml\")\n"
    "      onLoaded: {\n"
    "        item.asynchronous = true\n"
    "        // Each new theme replaces the picture at the same path.\n"
    "        item.picturePath = Qt.binding(() => Util.fileUrl(Commons.Color.currentThemePath + \"/splash/unlock.png\") + \"?v=\" + Commons.Color.themeRevision)\n"
    "        item.color = Qt.binding(() => Commons.Color.splashAccent)\n"
    "      }\n"
    "    }\n"
    "\n"
    "    Column {\n"
    "      objectName: \"lockClock\"\n"
    "      readonly property real screenSize: Math.min(root.width, root.height)\n"
    "\n"
    "      visible: root.cornerClock || root.layout === \"clock\"\n"
    "      readonly property int margin: Math.round(screenSize * 0.05)\n"
    "      x: !root.cornerClock ? Math.round((root.width - width) / 2) : Commons.I18n.rightToLeft ? root.width - width - margin : margin\n"
    "      y: root.cornerClock ? root.height - height - margin : Math.round(root.height / 4 - height / 2)\n"
    "\n"
    "      // Keeps the text readable on any wallpaper, blurred or not.\n"
    "      layer.enabled: visible\n"
    "      layer.effect: MultiEffect {\n"
    "        shadowEnabled: true\n"
    "        shadowColor: Commons.Color.background\n"
    "        shadowBlur: 0.6\n"
    "        shadowOpacity: 0.7\n"
    "        shadowVerticalOffset: 2\n"
    "      }\n"
    "\n"
    "      Text {\n"
    "        x: !root.cornerClock ? (parent.width - width) / 2 : Commons.I18n.rightToLeft ? parent.width - width : 0\n"
    "        textFormat: Text.PlainText\n"
    "        text: root.now.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), Commons.I18n.t(\"clock.dayMonthFormat\"))\n"
    "        color: Commons.Color.foreground\n"
    "        font.family: Style.font.family\n"
    "        font.pixelSize: Math.round(parent.screenSize * (root.cornerClock ? 0.02 : 0.027))\n"
    "      }\n"
    "\n"
    "      Text {\n"
    "        x: !root.cornerClock ? (parent.width - width) / 2 : Commons.I18n.rightToLeft ? parent.width - width : 0\n"
    "        textFormat: Text.PlainText\n"
    "        // As the bar's clock, or else the session's own locale, which Setup >\n"
    "        // Region > Formats sets.\n"
    "        text: root.timeFormat ? root.now.toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), root.timeFormat)\n"
    "          : root.now.toLocaleTimeString(Qt.locale(), Locale.ShortFormat)\n"
    "        color: Commons.Color.foreground\n"
    "        font.family: Style.font.family\n"
    "        font.pixelSize: Math.round(parent.screenSize * (root.cornerClock ? 0.06 : 0.14))\n"
    "      }\n"
    "    }\n"
    "\n"
    "    PlacedWidgets {\n"
    "      model: root.themed ? Util.widgetList(root.config.widgets) : []\n"
    "      now: root.now\n"
    "      timeFormat: root.timeFormat\n"
    "      shades: root.shades\n"
    "    }\n"
    "\n"
    "    MouseArea {\n",
    "LockView.qml splash mark, clock and placed widgets",
)

edit(
    "shell/plugins/lock/LockView.qml",
    "    BorderSurface {\n"
    "      id: inputField\n"
    "      width: root.fieldWidth\n"
    "      height: root.fieldHeight\n"
    "      anchors.centerIn: parent\n"
    "      color: Commons.Color.lock.background\n"
    "      borderSpec: root.inputBorderSpec\n"
    "      radius: Style.cornerRadius\n"
    "      clip: true\n",
    "    BorderSurface {\n"
    "      id: inputField\n"
    "      objectName: \"lockField\"\n"
    "      // Its place is known once the picture is. It takes typing meanwhile.\n"
    "      opacity: mark.item && mark.item.loading ? 0 : 1\n"
    "      width: root.fieldWidth\n"
    "      height: root.fieldHeight\n"
    "      readonly property point place: Util.placed(root.themed ? root.config : {}, width, height, parent)\n"
    "      x: Util.clamp(place.x, 0, parent.width - width)\n"
    "      // Under the mark, with room below for the fingerprint notice.\n"
    "      y: Util.clamp(mark.item ? Math.round(mark.item.markBottom + 40) : place.y, 0, parent.height - height - 64)\n"
    "      // Solid among widgets, so one behind the field never muddles the password.\n"
    "      color: root.themed ? Util.alpha(Commons.Color.lock.background, 1) : Commons.Color.lock.background\n"
    "      borderSpec: root.inputBorderSpec\n"
    "      radius: Style.cornerRadius\n"
    "      clip: true\n",
    "LockView.qml placed input field",
)

# --- Service.qml: lockConfig, timeFormat, clockLoader, shades ---
edit(
    "shell/plugins/lock/Service.qml",
    "import qs.Commons as Commons\n"
    "import qs.Ui\n"
    "import \"FingerprintModel.js\" as FingerprintModel\n",
    "import qs.Commons as Commons\n"
    "import qs.Ui\n"
    "import \"ClockFormat.js\" as ClockFormat\n"
    "import \"FingerprintModel.js\" as FingerprintModel\n",
    "Service.qml imports ClockFormat",
)

edit(
    "shell/plugins/lock/Service.qml",
    "  property bool strandedLock: false\n"
    "  // Wake bookkeeping for input that arrives while the lock is blanked.\n"
    "  property double wokeAtMs: 0\n"
    "  property bool strandedLockResolved: false\n"
    "\n"
    "  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure\n",
    "  property bool strandedLock: false\n"
    "  // Wake bookkeeping for input that arrives while the lock is blanked.\n"
    "  property double wokeAtMs: 0\n"
    "  property bool strandedLockResolved: false\n"
    "\n"
    "  // A clone of this plugin gets lockConfig in place of the whole shellConfig.\n"
    "  readonly property var lockConfig: {\n"
    "    var config = shell && (shell.shellConfig ? shell.shellConfig.lock : shell.lockConfig)\n"
    "    return Util.isPlainObject(config) ? config : ({})\n"
    "  }\n"
    "  readonly property string timeFormat: ClockFormat.timeFormat(shell && shell.barConfig)\n"
    "  readonly property date now: clockLoader.item ? clockLoader.item.date : new Date()\n"
    "  readonly property var backgroundService: {\n"
    "    var _ = root.shell ? root.shell.services : null\n"
    "    return root.shell && typeof root.shell.serviceFor === \"function\" ? root.shell.serviceFor(\"hexciri.background\") : null\n"
    "  }\n"
    "  readonly property bool locked: lockRequested || sessionLock.locked || sessionLock.secure\n",
    "Service.qml lockConfig, timeFormat, now, backgroundService",
)

edit(
    "shell/plugins/lock/Service.qml",
    "        inputEnabled: root.lockRequested\n"
    "        secure: sessionLock.secure\n"
    "        loadBackground: root.locked\n"
    "        passwordText: root.enteredPassword\n",
    "        inputEnabled: root.lockRequested\n"
    "        secure: sessionLock.secure\n"
    "        loadBackground: root.locked\n"
    "        now: root.now\n"
    "        config: root.lockConfig\n"
    "        shades: root.backgroundService?.shades ?? null\n"
    "        timeFormat: root.timeFormat\n"
    "        passwordText: root.enteredPassword\n",
    "Service.qml lock LockView lock layout props",
)

edit(
    "shell/plugins/lock/Service.qml",
    "      inputEnabled: false\n"
    "      loadBackground: root.previewVisible\n"
    "      passwordText: \"\"\n",
    "      inputEnabled: false\n"
    "      loadBackground: root.previewVisible\n"
    "      now: root.now\n"
    "      config: root.lockConfig\n"
    "      shades: root.backgroundService?.shades ?? null\n"
    "      timeFormat: root.timeFormat\n"
    "      passwordText: \"\"\n",
    "Service.qml preview LockView lock layout props",
)

edit(
    "shell/plugins/lock/Service.qml",
    "  PamContext {\n"
    "    id: passwordPam\n",
    "  // One clock for every output, and only while a lock screen shows it.\n"
    "  LazyLoader {\n"
    "    id: clockLoader\n"
    "    active: (root.locked || root.previewVisible) && [\"clock\", \"corner\", \"theme\"].includes(root.lockConfig.layout)\n"
    "    component: WallClock {}\n"
    "  }\n"
    "\n"
    "  PamContext {\n"
    "    id: passwordPam\n",
    "Service.qml shared lock clock loader",
)

edit(
    "shell/plugins/lock/Service.qml",
    "    // hexciri-clock-resync.service calls this when the system clock jumps.\n"
    "    function resync(): string {\n"
    "      root.clockResyncs++\n"
    "      return \"ok\"\n"
    "    }\n",
    "    // hexciri-clock-resync.service calls this when the system clock jumps.\n"
    "    function resync(): string {\n"
    "      root.clockResyncs++\n"
    "      if (clockLoader.item) clockLoader.item.resync()\n"
    "      return \"ok\"\n"
    "    }\n",
    "Service.qml resync also resyncs lock layout clock",
)

# --- Commons/qmldir: move WallClock to Commons ---
edit(
    "shell/Commons/qmldir",
    "ShellIpc 1.0 ShellIpc.qml\n"
    "Translations 1.0 Translations.qml\n",
    "ShellIpc 1.0 ShellIpc.qml\n"
    "WallClock 1.0 WallClock.qml\n"
    "Translations 1.0 Translations.qml\n",
    "Commons/qmldir registers WallClock",
)

# Remove the old clock-local WallClock; Commons/WallClock.qml is mirrored from
# this unit's files/.
old_wall = os.path.join(root, "shell/plugins/panels/clock/WallClock.qml")
if os.path.isfile(old_wall):
    os.remove(old_wall)
    print("removed: shell/plugins/panels/clock/WallClock.qml (moved to qs.Commons)")
else:
    print("WallClock.qml old path already absent, skipping")

# Clock Model.js: msUntilNextTick moved inline into Commons/WallClock.qml.
model = os.path.join(root, "shell/plugins/panels/clock/Model.js")
with open(model, encoding="utf-8") as f:
    ms = f.read()
no_tick = (
    "\n// Milliseconds from nowMs to the next whole step (1000 or 60000), always in\n"
    "// (0, step]. Counted on the epoch clock: local wall time repeats an hour when\n"
    "// daylight saving ends, and a whole local minute starts on a whole epoch one.\n"
    "function msUntilNextTick(nowMs, step) {\n"
    "  return step - nowMs % step\n"
    "}\n"
)
export_line = "    msUntilNextTick: msUntilNextTick,\n"
if no_tick in ms or export_line in ms:
    if no_tick in ms:
        ms = ms.replace(no_tick, "\n", 1)
    if export_line in ms:
        ms = ms.replace(export_line, "", 1)
    with open(model, "w", encoding="utf-8") as f:
        f.write(ms)
    changed += 1
    print("patched: panels/clock/Model.js drops msUntilNextTick (inline in WallClock)")
else:
    print("panels/clock/Model.js msUntilNextTick already absent, skipping")

# --- shell/services/PluginShellApi.qml: lockConfig ---
edit(
    "shell/services/PluginShellApi.qml",
    "  property var idleConfig: ({})\n"
    "  property var menuConfig: ({})\n",
    "  property var idleConfig: ({})\n"
    "  property var lockConfig: ({})\n"
    "  property var menuConfig: ({})\n",
    "PluginShellApi.qml lockConfig property",
)

# --- shell/shell.qml: publicLockConfigFor + clone API wiring ---
edit(
    "shell/shell.qml",
    "  function publicMenuConfigFor(manifest) {\n"
    "    return shell.publicConfigSectionFor(manifest, \"hexciri.menu\", \"menu\")\n"
    "  }\n",
    "  function publicMenuConfigFor(manifest) {\n"
    "    return shell.publicConfigSectionFor(manifest, \"hexciri.menu\", \"menu\")\n"
    "  }\n"
    "\n"
    "  function publicLockConfigFor(manifest) {\n"
    "    return shell.publicConfigSectionFor(manifest, \"hexciri.lock\", \"lock\")\n"
    "  }\n",
    "shell.qml publicLockConfigFor",
)

edit(
    "shell/shell.qml",
    "      idleConfig: shell.publicIdleConfigFor(manifest),\n"
    "      menuConfig: shell.publicMenuConfigFor(manifest),\n",
    "      idleConfig: shell.publicIdleConfigFor(manifest),\n"
    "      lockConfig: shell.publicLockConfigFor(manifest),\n"
    "      menuConfig: shell.publicMenuConfigFor(manifest),\n",
    "shell.qml scoped shell API lockConfig",
)

edit(
    "shell/shell.qml",
    "      shellApi.idleConfig = shell.publicIdleConfigFor(shellManifest)\n"
    "      shellApi.menuConfig = shell.publicMenuConfigFor(shellManifest)\n",
    "      shellApi.idleConfig = shell.publicIdleConfigFor(shellManifest)\n"
    "      shellApi.lockConfig = shell.publicLockConfigFor(shellManifest)\n"
    "      shellApi.menuConfig = shell.publicMenuConfigFor(shellManifest)\n",
    "shell.qml syncPluginApis lockConfig",
)

# --- bin/hexciri: lock command group description ---
edit(
    "bin/hexciri",
    "GROUP_DESCRIPTIONS[language]=\"Display language and system locale\"\n",
    "GROUP_DESCRIPTIONS[language]=\"Display language and system locale\"\n"
    "GROUP_DESCRIPTIONS[lock]=\"Lock screen appearance\"\n",
    "bin/hexciri lock group description",
)

print("lock layout/splash/widgets: %d edits applied" % changed)
