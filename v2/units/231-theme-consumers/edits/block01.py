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


# --- Commons/Util.qml: widget helpers, placement, contrast, luminance ---
edit(
    "shell/Commons/Util.qml",
    "  function clamp(value, min, max) {\n"
    "    var n = Number(value)\n"
    "    if (!isFinite(n)) return min\n"
    "    return Math.max(min, Math.min(max, n))\n"
    "  }\n"
    "\n"
    "  function clampAlpha(value) {\n",
    "  function clamp(value, min, max) {\n"
    "    var n = Number(value)\n"
    "    if (!isFinite(n)) return min\n"
    "    return Math.max(min, Math.min(max, n))\n"
    "  }\n"
    "\n"
    "  function widgetList(value) {\n"
    "    return Array.isArray(value) ? value.filter(isPlainObject) : []\n"
    "  }\n"
    "\n"
    "  // Where something goes in an area by its { position, offset }: a corner, a side\n"
    "  // or the center, the offset counted inward from the edges it hangs from.\n"
    "  function placed(spec, width, height, area) {\n"
    "    var at = String(spec.position || \"center\")\n"
    "    var across = (Number(spec.offset?.[0]) || 0) * Style.effectiveSpacingScale\n"
    "    var down = (Number(spec.offset?.[1]) || 0) * Style.effectiveSpacingScale\n"
    "    var x = at.endsWith(\"left\") ? across : at.endsWith(\"right\") ? area.width - width - across : (area.width - width) / 2 + across\n"
    "    var y = at.startsWith(\"top\") ? down : at.startsWith(\"bottom\") ? area.height - height - down : (area.height - height) / 2 + down\n"
    "    return Qt.point(Math.round(x), Math.round(y))\n"
    "  }\n"
    "\n"
    "  // Of several colors, the one that stands out most from the wallpaper behind an\n"
    "  // item. `shades` is a small picture of it, { columns, rows, light }, each\n"
    "  // light a luminance, and it covers the area as the wallpaper does. The first\n"
    "  // color holds until there is one.\n"
    "  function standout(colors, shades, item, area) {\n"
    "    if (colors.length < 2 || !shades || !(area.width > 0 && area.height > 0)) return colors[0]\n"
    "    var cell = Math.max(area.width / shades.columns, area.height / shades.rows)\n"
    "    function cells(start, length, extent, count) {\n"
    "      var edge = start + (count * cell - extent) / 2\n"
    "      var first = clamp(Math.floor(edge / cell), 0, count - 1)\n"
    "      return [first, clamp(Math.ceil((edge + length) / cell) - 1, first, count - 1)]\n"
    "    }\n"
    "    var across = cells(item.x, item.width, area.width, shades.columns)\n"
    "    var down = cells(item.y, item.height, area.height, shades.rows)\n"
    "    var sum = 0\n"
    "    for (var row = down[0]; row <= down[1]; row++)\n"
    "      for (var column = across[0]; column <= across[1]; column++) sum += shades.light[row * shades.columns + column]\n"
    "    var behind = sum / ((down[1] - down[0] + 1) * (across[1] - across[0] + 1)) + 0.05\n"
    "    function contrast(color) {\n"
    "      var ink = Qt.color(color)\n"
    "      var light = (luminance(ink) + 0.05) * ink.a + behind * (1 - ink.a)\n"
    "      return Math.max(light, behind) / Math.min(light, behind)\n"
    "    }\n"
    "    return colors.reduce(function(best, color) { return contrast(color) > contrast(best) ? color : best })\n"
    "  }\n"
    "\n"
    "  function clampAlpha(value) {\n",
    "Util.qml widgetList/placed/standout",
)

edit(
    "shell/Commons/Util.qml",
    "  // file:// URL with each path segment percent-encoded so spaces and\n"
    "  // special chars in user paths don't break Image.source.\n",
    "  // Relative luminance (WCAG) of a Qt color, in 0..1.\n"
    "  function luminance(color) {\n"
    "    if (!color) return 0\n"
    "    function channel(value) {\n"
    "      var c = Number(value)\n"
    "      if (!isFinite(c)) return 0\n"
    "      return c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4)\n"
    "    }\n"
    "    return 0.2126 * channel(color.r) + 0.7152 * channel(color.g) + 0.0722 * channel(color.b)\n"
    "  }\n"
    "\n"
    "  // file:// URL with each path segment percent-encoded so spaces and\n"
    "  // special chars in user paths don't break Image.source.\n",
    "Util.qml luminance",
)

# --- Commons/Color.qml: splash colors, theme revision ---
edit(
    "shell/Commons/Color.qml",
    "  property color foreground: _paletteDefaults.foreground\n"
    "  property color background: _paletteDefaults.background\n"
    "  property color accent: _paletteDefaults.accent\n"
    "  property color urgent: _paletteDefaults.urgent\n",
    "  property color foreground: _paletteDefaults.foreground\n"
    "  property color background: _paletteDefaults.background\n"
    "  property color accent: _paletteDefaults.accent\n"
    "  property color splashForeground: _paletteDefaults.foreground\n"
    "  property color splashBackground: _paletteDefaults.background\n"
    "  property color splashAccent: _paletteDefaults.accent\n"
    "  property color urgent: _paletteDefaults.urgent\n",
    "Color.qml splash color properties",
)

edit(
    "shell/Commons/Color.qml",
    "  property color warning: _paletteDefaults.warning\n"
    "  property color muted: _paletteDefaults.muted\n",
    "  property color warning: _paletteDefaults.warning\n"
    "  property color muted: _paletteDefaults.muted\n"
    "  property color cyan: _paletteDefaults.accent\n"
    "  property color magenta: _paletteDefaults.accent\n",
    "Color.qml cyan/magenta properties",
)

edit(
    "shell/Commons/Color.qml",
    "    foreground = named.foreground || named.color7 || _paletteDefaults.foreground\n"
    "    background = named.background || named.color0 || _paletteDefaults.background\n"
    "    accent = named.accent || named.color4 || _paletteDefaults.accent\n"
    "    urgent = nextUrgent\n"
    "    warning = nextWarning\n"
    "    muted = named.muted || named.color8 || foreground\n",
    "    foreground = named.foreground || named.color7 || _paletteDefaults.foreground\n"
    "    background = named.background || named.color0 || _paletteDefaults.background\n"
    "    accent = named.accent || named.color4 || _paletteDefaults.accent\n"
    "    splashForeground = named.splash_foreground || foreground\n"
    "    splashBackground = named.splash_background || background\n"
    "    splashAccent = named.splash_accent || accent\n"
    "    urgent = nextUrgent\n"
    "    warning = nextWarning\n"
    "    muted = named.muted || named.color8 || foreground\n"
    "    cyan = named.cyan || named.color6 || accent\n"
    "    magenta = named.magenta || named.color5 || accent\n",
    "Color.qml loadColors splash + cyan/magenta",
)

edit(
    "shell/Commons/Color.qml",
    "  property var themeShellValues: ({})\n"
    "  property var userShellValues: ({})\n",
    "  property var themeShellValues: ({})\n"
    "  property int themeRevision: 0\n"
    "  property var userShellValues: ({})\n",
    "Color.qml themeRevision property",
)

edit(
    "shell/Commons/Color.qml",
    "  function loadShell(raw) {\n"
    "    themeShellValues = parseShell(raw)\n"
    "    mergeShell()\n"
    "  }\n",
    "  function loadShell(raw) {\n"
    "    themeShellValues = parseShell(raw)\n"
    "    themeRevision++\n"
    "    mergeShell()\n"
    "  }\n",
    "Color.qml themeRevision bump",
)

# --- Commons/Style.qml: theme fonts, prose family, icon family ---
edit(
    "shell/Commons/Style.qml",
    "  property string fontFamily: \"monospace\"\n"
    "\n"
    "  // The concrete family `monospace` resolves to right now, e.g.\n",
    "  property string fontFamily: \"monospace\"\n"
    "\n"
    "  // Fonts a theme brings in its fonts folder: `file` in [font], which `family`\n"
    "  // names, and `icon-file` in [bar], with drawings of its own for the bar's icons.\n"
    "  property FontLoader themeFont: FontLoader {}\n"
    "  property FontLoader themeIcons: FontLoader {}\n"
    "\n"
    "  // hexciri-theme-set names the folder. Only a file in it is loaded.\n"
    "  function themeFontUrl(folder, file) {\n"
    "    if (!/^fonts-[0-9a-f]+$/.test(String(folder)) || !/^[^\\/]+\\.(ttf|otf|ttc)$/i.test(String(file))) return \"\"\n"
    "    return \"file://\" + Quickshell.env(\"HOME\") + \"/.local/state/hexciri/current/theme/\" + folder + \"/\" + encodeURIComponent(file)\n"
    "  }\n"
    "\n"
    "  // The concrete family `monospace` resolves to right now, e.g.\n",
    "Style.qml themeFont/themeIcons/themeFontUrl",
)

edit(
    "shell/Commons/Style.qml",
    "    readonly property string menuFamily: root.menuFontFamily\n"
    "    readonly property int baseSize: root.fontBaseSize\n",
    "    readonly property string menuFamily: root.menuFontFamily\n"
    "    // Notifications read as prose, in a theme with no lettering of its own.\n"
    "    readonly property string proseFamily: root.fontFamily === \"monospace\" ? \"Liberation Sans\" : root.fontFamily\n"
    "    readonly property int baseSize: root.fontBaseSize\n",
    "Style.qml proseFamily",
)

edit(
    "shell/Commons/Style.qml",
    "    readonly property int iconFont:       root.barToken(\"icon-font\",       13)\n"
    "    readonly property int iconSize:       Math.min(iconCanvas, root.barToken(\"icon-size\", 12))\n",
    "    readonly property int iconFont:       root.barToken(\"icon-font\",       13)\n"
    "    readonly property string iconFamily:  root.themeIcons.status === FontLoader.Ready ? root.themeIcons.name : \"\"\n"
    "    readonly property int iconSize:       Math.min(iconCanvas, root.barToken(\"icon-size\", 12))\n",
    "Style.qml bar.iconFamily",
)

edit(
    "shell/Commons/Style.qml",
    "    var nextBase = 12\n"
    "    var nextSpacingScale = 1.0\n",
    "    var nextBase = 12\n"
    "    var nextFamily = \"monospace\"\n"
    "    var nextFontFile = \"\"\n"
    "    var nextIconFile = \"\"\n"
    "    var nextSpacingScale = 1.0\n",
    "Style.qml applyShellValues font vars",
)

edit(
    "shell/Commons/Style.qml",
    "      if (section === \"font\") {\n"
    "        var ival = parseInt(raw, 10)\n"
    "        if (!isFinite(ival)) continue\n"
    "        if (key === \"base-size\") nextBase = ival\n"
    "        else fontOut[key] = ival\n"
    "      } else if (section === \"bar\") {\n"
    "        if (key === \"scale-with-font\") {\n",
    "      if (section === \"font\" && key === \"family\") {\n"
    "        nextFamily = String(raw)\n"
    "      } else if (section === \"font\" && key === \"file\") {\n"
    "        nextFontFile = themeFontUrl(v[\"fonts.folder\"], raw)\n"
    "      } else if (section === \"font\") {\n"
    "        var ival = parseInt(raw, 10)\n"
    "        if (!isFinite(ival)) continue\n"
    "        if (key === \"base-size\") nextBase = ival\n"
    "        else fontOut[key] = ival\n"
    "      } else if (section === \"bar\") {\n"
    "        if (key === \"icon-file\") {\n"
    "          nextIconFile = themeFontUrl(v[\"fonts.folder\"], raw)\n"
    "        } else if (key === \"scale-with-font\") {\n",
    "Style.qml applyShellValues font.family/file + bar.icon-file",
)

edit(
    "shell/Commons/Style.qml",
    "    spacingScale = nextSpacingScale\n"
    "    spacingScaleWithFont = nextSpacingScaleWithFont\n"
    "    fontBaseSize = nextBase\n"
    "    fontOverrides = fontOut\n",
    "    spacingScale = nextSpacingScale\n"
    "    spacingScaleWithFont = nextSpacingScaleWithFont\n"
    "    fontBaseSize = nextBase\n"
    "    themeFont.source = nextFontFile\n"
    "    themeIcons.source = nextIconFile\n"
    "    fontFamily = nextFamily\n"
    "    fontOverrides = fontOut\n",
    "Style.qml applyShellValues theme fonts",
)

# --- Ui/qmldir: PlacedWidgets ---
edit(
    "shell/Ui/qmldir",
    "OverlayWindow 1.0 OverlayWindow.qml\n"
    "Panel 1.0 Panel.qml\n",
    "OverlayWindow 1.0 OverlayWindow.qml\n"
    "PlacedWidgets 1.0 PlacedWidgets.qml\n"
    "Panel 1.0 Panel.qml\n",
    "Ui/qmldir registers PlacedWidgets",
)

# --- Background.qml: shades + native size signatures ---
edit(
    "shell/plugins/background/Background.qml",
    "  Process {\n"
    "    id: sizeProbe\n",
    "  // A small picture of how light the wallpaper is, for a theme's widgets that\n"
    "  // come in several colors. Kept here so the lock screen has it at once.\n"
    "  property var shades: null\n"
    "  readonly property string shadesKey: {\n"
    "    var sections = [shell?.shellConfig?.desktop, shell?.shellConfig?.lock]\n"
    "    var wanted = sections.some(function(section) {\n"
    "      return Util.widgetList(section?.widgets).some(function(widget) { return Array.isArray(widget.color) })\n"
    "    })\n"
    "    var signature = nativeSizes[currentBackground]?.signature\n"
    "    return wanted && signature ? currentBackground + \"\\n\" + signature : \"\"\n"
    "  }\n"
    "  onShadesKeyChanged: readShades()\n"
    "\n"
    "  function readShades() {\n"
    "    if (isVideo(currentBackground)) shades = null\n"
    "    if (!shadesKey || shadesProc.running) return\n"
    "    shadesProc.key = shadesKey\n"
    "    shadesProc.command = [\"timeout\", \"5s\", \"magick\", \"-define\", \"jpeg:size=64x64\", currentBackground + \"[0]\",\n"
    "      \"-auto-orient\", \"-strip\", \"-colorspace\", \"LinearGray\", \"-resize\", \"32x32\", \"-depth\", \"16\", \"-compress\", \"none\", \"pgm:-\"]\n"
    "    shadesProc.running = true\n"
    "  }\n"
    "\n"
    "  Process {\n"
    "    id: shadesProc\n"
    "    property string key: \"\"\n"
    "    stdout: StdioCollector { id: shadesOut }\n"
    "    onExited: function(exitCode) {\n"
    "      var values = String(shadesOut.text || \"\").trim().split(/\\s+/)\n"
    "      root.shades = exitCode !== 0 || values[0] !== \"P2\" ? null : {\n"
    "        columns: Number(values[1]), rows: Number(values[2]),\n"
    "        light: values.slice(4).map(function(value) { return value / 65535 })\n"
    "      }\n"
    "      if (root.shadesKey !== key) root.readShades()\n"
    "    }\n"
    "  }\n"
    "\n"
    "  Process {\n"
    "    id: sizeProbe\n",
    "Background.qml wallpaper shades",
)

edit(
    "shell/plugins/background/Background.qml",
    "    sizeProbe.command = [\"magick\", \"identify\", \"-ping\", \"-format\", \"%w %h\", \"--\", sizeProbe.path]\n",
    "    sizeProbe.command = [\n"
    "      \"bash\", \"-c\",\n"
    "      \"dims=$(magick identify -ping -format '%w %h' -- \\\"$1\\\" 2>/dev/null) || dims=''; sig=$(stat -Lc '%y:%s:%i' -- \\\"$1\\\" 2>/dev/null) || sig=''; printf '%s\\\\n%s\\\\n' \\\"$dims\\\" \\\"$sig\\\"\",\n"
    "      \"_\", sizeProbe.path\n"
    "    ]\n",
    "Background.qml sizeProbe reads signature",
)

edit(
    "shell/plugins/background/Background.qml",
    "    onExited: function(exitCode) {\n"
    "      var parts = String(sizeProbeOut.text || \"\").trim().split(/\\s+/)\n"
    "      var width = exitCode === 0 ? parseInt(parts[0], 10) : 0\n"
    "      var height = exitCode === 0 ? parseInt(parts[1], 10) : 0\n"
    "      var known = Object.assign({}, root.nativeSizes)\n"
    "      // An unreadable header records 0x0, which decodes at screen size.\n"
    "      known[path] = { width: width > 0 ? width : 0, height: height > 0 ? height : 0 }\n"
    "      root.nativeSizes = known\n"
    "      root.sizeQueue = root.sizeQueue.filter(function(queued) { return queued !== sizeProbe.path })\n"
    "      root.probeNextSize()\n"
    "    }\n",
    "    onExited: function(exitCode) {\n"
    "      var lines = String(sizeProbeOut.text || \"\").split(\"\\n\")\n"
    "      var parts = String(lines[0] || \"\").trim().split(/\\s+/)\n"
    "      var signature = String(lines[1] || \"\").trim()\n"
    "      var width = exitCode === 0 ? parseInt(parts[0], 10) : 0\n"
    "      var height = exitCode === 0 ? parseInt(parts[1], 10) : 0\n"
    "      var probedSig = exitCode === 0 ? signature : \"\"\n"
    "      var known = Object.assign({}, root.nativeSizes)\n"
    "      // An unreadable header records 0x0, which decodes at screen size.\n"
    "      known[sizeProbe.path] = {\n"
    "        width: width > 0 ? width : 0,\n"
    "        height: height > 0 ? height : 0,\n"
    "        signature: probedSig\n"
    "      }\n"
    "      root.nativeSizes = known\n"
    "      root.sizeQueue = root.sizeQueue.filter(function(queued) { return queued !== sizeProbe.path })\n"
    "      root.probeNextSize()\n"
    "    }\n",
    "Background.qml nativeSizes records signature",
)

print("theme widget/lock/background support: %d edits applied" % changed)
