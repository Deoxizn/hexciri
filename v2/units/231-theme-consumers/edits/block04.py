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


# --- BorderGeometry.js: bevels + stripes + image overlay trigger ---
edit(
    "shell/Commons/BorderGeometry.js",
    "  return s\n"
    "}\n"
    "\n"
    "function parseWidthSpec(value, fallback) {\n",
    "  return s\n"
    "}\n"
    "\n"
    '// "bevel(a b)" and "bevel(a b c d)": the colors of a raised edge, from the light\n'
    "// outside of its top left to the dark outside of its bottom right. Two colors\n"
    "// make one ring, four an outer and an inner one. Reversed, the edge is sunken.\n"
    "function bevelColors(value) {\n"
    "  var m = String(value || \"\").match(/^\\s*bevel\\(([^()]*)\\)\\s*$/)\n"
    "  if (!m) return []\n"
    "  var colors = m[1].replace(/^\\s+|\\s+$/g, \"\").split(/\\s+/)\n"
    "  return colors.length === 2 || colors.length === 4 ? colors : []\n"
    "}\n"
    "\n"
    "// The rings of a bevel, outermost first, each as { light, dark }.\n"
    "function bevelRings(colors) {\n"
    "  if (!colors || colors.length < 2) return []\n"
    "  if (colors.length < 4) return [{ light: colors[0], dark: colors[1] }]\n"
    "  return [{ light: colors[0], dark: colors[3] }, { light: colors[1], dark: colors[2] }]\n"
    "}\n"
    "\n"
    '// "stripes(#rrggbb #rrggbb [px])": lines of two colors in turn, px high each,\n'
    "// one unless given.\n"
    "function stripes(value) {\n"
    "  var m = String(value || \"\").match(/^\\s*stripes\\(\\s*(#[0-9A-Fa-f]{6})\\s+(#[0-9A-Fa-f]{6})(?:\\s+([1-9]\\d?))?\\s*\\)\\s*$/)\n"
    "  return m ? { colors: [m[1], m[2]], size: Number(m[3] || 1) } : null\n"
    "}\n"
    "\n"
    "function parseWidthSpec(value, fallback) {\n",
    "BorderGeometry.js bevel/stripes",
)

edit(
    "shell/Commons/BorderGeometry.js",
    "  return !!(spec.gradient && spec.gradient.enabled) || !isUniform(spec.widths)\n",
    "  return !!(spec.bevel && spec.bevel.length > 0) || !!(spec.gradient && spec.gradient.enabled) || !isUniform(spec.widths)\n",
    "BorderGeometry.js needsOverlay bevel",
)

# --- Border.qml: bevel specs, control fill/border tokens, bar item borders, textures, frames ---
edit(
    "shell/Commons/Border.qml",
    "  function flat(color, width) {\n"
    "    return {\n"
    "      color: color || \"transparent\",\n"
    "      widths: Geometry.parseWidthSpec(width, 0),\n"
    "      gradient: { colors: [], angle: 0, enabled: false },\n"
    "    }\n"
    "  }\n",
    "  function flat(color, width) {\n"
    "    return {\n"
    "      color: color || \"transparent\",\n"
    "      widths: Geometry.parseWidthSpec(width, 0),\n"
    "      gradient: { colors: [], angle: 0, enabled: false },\n"
    "      bevel: [],\n"
    "    }\n"
    "  }\n",
    "Border.qml flat bevel",
)

edit(
    "shell/Commons/Border.qml",
    "  function borderValue(raw, fallbackColor, opacity, legacyGradientRaw) {\n"
    "    var fallback = cssColor(fallbackColor, opacity)\n"
    "    var primaryRaw = String(raw || \"\").replace(/^\\s+|\\s+$/g, \"\")\n"
    "    var primary = resolvedGradient(primaryRaw.length > 0 ? primaryRaw : fallbackColor, fallbackColor, opacity)\n",
    "  function borderValue(raw, fallbackColor, opacity, legacyGradientRaw) {\n"
    "    var fallback = cssColor(fallbackColor, opacity)\n"
    "    var primaryRaw = String(raw || \"\").replace(/^\\s+|\\s+$/g, \"\")\n"
    "\n"
    "    // A bevel's own colors are its light and its shade, so the alpha that\n"
    "    // softens a flat border is left out of it. It only has square corners:\n"
    "    // BorderOverlay gives rounded ones a plain border in the last color.\n"
    "    var bevel = Geometry.bevelColors(primaryRaw).map(function(color) { return cssColor(color, 1) })\n"
    "    if (bevel.length > 0) {\n"
    "      return { color: bevel[bevel.length - 1], gradient: { colors: [], angle: 0, enabled: false }, bevel: bevel }\n"
    "    }\n"
    "\n"
    "    var primary = resolvedGradient(primaryRaw.length > 0 ? primaryRaw : fallbackColor, fallbackColor, opacity)\n",
    "Border.qml bevel parsing",
)

edit(
    "shell/Commons/Border.qml",
    "    return { color: color, gradient: gradient }\n"
    "  }\n",
    "    return { color: color, gradient: gradient, bevel: [] }\n"
    "  }\n",
    "Border.qml borderValue return bevel",
)

edit(
    "shell/Commons/Border.qml",
    "    var resolved = borderValue(resolveValueRef(value(section, token)), fallbackColor, opacity, legacyGradientRaw)\n"
    "\n"
    "    return {\n"
    "      color: resolved.color,\n"
    "      widths: surfaceWidths(section, token, fallbackWidth),\n"
    "      gradient: resolved.gradient,\n"
    "    }\n",
    "    var resolved = borderValue(resolveValueRef(value(section, token)), fallbackColor, opacity, legacyGradientRaw)\n"
    "\n"
    "    // A theme's picture frame takes the place of the card's border, in each of its states.\n"
    "    var frame = token.indexOf(\"border\") === 0 ? String(value(section, \"frame-image\")) : \"\"\n"
    "    if (frame !== \"\") {\n"
    "      return Object.assign(flat(resolved.color, value(section, \"frame-size\")), { image: \"file://\" + Commons.Color.currentThemePath + \"/\" + frame })\n"
    "    }\n"
    "\n"
    "    return {\n"
    "      color: resolved.color,\n"
    "      widths: surfaceWidths(section, token, fallbackWidth),\n"
    "      gradient: resolved.gradient,\n"
    "      bevel: resolved.bevel,\n"
    "    }\n",
    "Border.qml surfaceSpec bevel + frame image",
)

edit(
    "shell/Commons/Border.qml",
    "    return {\n"
    "      color: resolved.color,\n"
    "      widths: Geometry.parseWidthSpec(value(\"hyprland\", \"active-border-width\"), fallbackWidth),\n"
    "      gradient: resolved.gradient,\n"
    "    }\n",
    "    return {\n"
    "      color: resolved.color,\n"
    "      widths: Geometry.parseWidthSpec(value(\"hyprland\", \"active-border-width\"), fallbackWidth),\n"
    "      gradient: resolved.gradient,\n"
    "      bevel: resolved.bevel,\n"
    "    }\n",
    "Border.qml hyprlandActiveSpec bevel",
)

edit(
    "shell/Commons/Border.qml",
    "    return { color: resolved.color, widths: controlWidths(prefix), gradient: resolved.gradient }\n"
    "  }\n"
    "\n"
    "  function withWidth(spec, width) {\n"
    "    if (!spec) return flat(\"transparent\", 0)\n"
    "    return { color: spec.color, gradient: spec.gradient, widths: Geometry.parseWidthSpec(width, 0) }\n"
    "  }\n",
    "    return { color: resolved.color, widths: controlWidths(prefix), gradient: resolved.gradient, bevel: resolved.bevel }\n"
    "  }\n"
    "\n"
    "  // The spec with a text field's or a held button's own border, when the theme\n"
    "  // gives it one: [controls] field-border, pressed-border. The widths stay, so\n"
    "  // nothing moves.\n"
    "  function controlSpecOr(token, spec) {\n"
    "    var raw = String(Style.styleOverrides[token + \"-border\"] || \"\")\n"
    "    return raw === \"\" ? spec : Object.assign(borderValue(raw, spec.color, 1, \"\"), { widths: spec.widths })\n"
    "  }\n"
    "\n"
    "  // The edge of an item on the bar, by widths of its own: the bar's belong to\n"
    "  // the bar.\n"
    "  function barItemSpec(token) {\n"
    "    if (value(\"bar\", token) === \"\") return none()\n"
    "    var width = function(side) { return value(\"bar\", token + \"-width\" + side) }\n"
    "    var widths = Geometry.withSideOverrides(Geometry.parseWidthSpec(width(\"\"), 1), width(\"-top\"), width(\"-right\"), width(\"-bottom\"), width(\"-left\"))\n"
    "    return Object.assign(surfaceSpec(\"bar\", token, \"transparent\", 0), { widths: widths })\n"
    "  }\n"
    "\n"
    "  // The lines a surface has over its background, or null.\n"
    "  function texture(section) { return Geometry.stripes(value(section, \"background-texture\")) }\n"
    "\n"
    "  function withWidth(spec, width) {\n"
    "    if (!spec) return flat(\"transparent\", 0)\n"
    "    return { color: spec.color, gradient: spec.gradient, bevel: spec.bevel, widths: Geometry.parseWidthSpec(width, 0) }\n"
    "  }\n",
    "Border.qml controlSpecOr/barItemSpec/texture/withWidth bevel",
)

# --- Color.qml: bevel token fallback + control-fill tokens ---
edit(
    "shell/Commons/Color.qml",
    "  function firstColorToken(value) {\n"
    "    var parts = String(value || \"\").replace(/^\\s+|\\s+$/g, \"\").split(/\\s+/)\n",
    "  function firstColorToken(value) {\n"
    "    var bevel = Geometry.bevelColors(value)\n"
    "    if (bevel.length > 0) return bevel[bevel.length - 1]\n"
    "    var parts = String(value || \"\").replace(/^\\s+|\\s+$/g, \"\").split(/\\s+/)\n",
    "Color.qml firstColorToken bevel",
)

edit(
    "shell/Commons/Color.qml",
    "    return colors.length > 1 ? { colors: colors.slice(0, 10), angle: angle } : null\n"
    "  }\n"
    "\n",
    "    return colors.length > 1 ? { colors: colors.slice(0, 10), angle: angle } : null\n"
    "  }\n"
    "\n"
    "  // A button's or a text field's own fill, when the theme gives its state one:\n"
    "  // [controls] normal-background, field-background. A solid color is a gradient\n"
    "  // of one stop. Null leaves the control its usual fill.\n"
    "  function controlFill(state) {\n"
    "    var key = \"controls.\" + state + \"-background\"\n"
    "    if (pick(key, \"\") === \"\") return null\n"
    "    return fillGradient(key, \"\", root.background, 1) || { colors: [flatColor(pick(key, \"\"), root.background)], angle: 0 }\n"
    "  }\n"
    "\n",
    "Color.qml controlFill",
)

# --- Style.qml: [bar] frame token ---
edit(
    "shell/Commons/Style.qml",
    "    readonly property int sizeHorizontal: root.barToken(\"size-horizontal\", 26)\n"
    "    readonly property int sizeVertical:   root.barToken(\"size-vertical\",   28)\n",
    "    readonly property int sizeHorizontal: root.barToken(\"size-horizontal\", 26)\n"
    "    readonly property int sizeVertical:   root.barToken(\"size-vertical\",   28)\n"
    "    // How far the bar's color is carried on around the desktop.\n"
    "    readonly property int frame: Math.max(0, Math.min(128, root.barOverrides[\"frame\"] || 0))\n",
    "Style.qml bar.frame",
)

edit(
    "shell/Commons/Style.qml",
    "          || key === \"icon-size\" || key === \"status-slot\") {\n",
    "          || key === \"icon-size\" || key === \"status-slot\" || key === \"frame\") {\n",
    "Style.qml bar frame override token",
)

# --- Ui/qmldir: BarChip + WheelScroll ---
edit(
    "shell/Ui/qmldir",
    "BarIndicator 1.0 BarIndicator.qml\n"
    "BarIconButton 1.0 BarIconButton.qml\n",
    "BarIndicator 1.0 BarIndicator.qml\n"
    "BarChip 1.0 BarChip.qml\n"
    "BarIconButton 1.0 BarIconButton.qml\n",
    "Ui/qmldir registers BarChip",
)
edit(
    "shell/Ui/qmldir",
    "WidgetButton 1.0 WidgetButton.qml\n",
    "WidgetButton 1.0 WidgetButton.qml\n"
    "WheelScroll 1.0 WheelScroll.qml\n",
    "Ui/qmldir registers WheelScroll",
)

# --- Ui/BorderOverlay.qml: bevel strips + frame image BorderImage ---
edit(
    "shell/Ui/BorderOverlay.qml",
    "  readonly property bool hasBorder: Geometry.maxWidth(_widths) > 0\n"
    "  readonly property var _gradient: borderSpec && borderSpec.gradient ? borderSpec.gradient : ({ colors: [], angle: 0, enabled: false })\n"
    "  readonly property var _colors: _gradient.enabled ? _gradient.colors : [Border.color(borderSpec), Border.color(borderSpec)]\n"
    "  readonly property var _endpoints: Geometry.gradientEndpoints(width, height, _gradient.angle || 0)\n"
    "  readonly property string _path: Geometry.ringPath(width, height, radius, _widths, roundingPower)\n"
    "\n"
    "  visible: hasBorder && width > 0 && height > 0\n"
    "  anchors.fill: parent\n"
    "  z: 100000\n"
    "\n"
    "  Shape {\n"
    "    anchors.fill: parent\n",
    "  readonly property bool hasBorder: Geometry.maxWidth(_widths) > 0\n"
    "  readonly property var _bevel: radius > 0 ? [] : Geometry.bevelRings(borderSpec ? borderSpec.bevel : [])\n"
    "  readonly property var _gradient: borderSpec && borderSpec.gradient ? borderSpec.gradient : ({ colors: [], angle: 0, enabled: false })\n"
    "  readonly property var _colors: _gradient.enabled ? _gradient.colors : [Border.color(borderSpec), Border.color(borderSpec)]\n"
    "  readonly property var _endpoints: Geometry.gradientEndpoints(width, height, _gradient.angle || 0)\n"
    "  readonly property string _path: _bevel.length > 0 || root.borderSpec?.image ? \"\" : Geometry.ringPath(width, height, radius, _widths, roundingPower)\n"
    "\n"
    "  visible: hasBorder && width > 0 && height > 0\n"
    "  anchors.fill: parent\n"
    "  z: 100000\n"
    "\n"
    "  // A bevel is square and made of whole strips: the light ones first, and the\n"
    "  // dark ones over their ends, which is how the corners of one meet.\n"
    "  Repeater {\n"
    "    model: root._bevel\n"
    "\n"
    "    Item {\n"
    "      id: ring\n"
    "\n"
    "      required property int index\n"
    "      required property var modelData\n"
    "      readonly property real topLine: edge(root._widths.top, index + 1) - edge(root._widths.top, index)\n"
    "      readonly property real rightLine: edge(root._widths.right, index + 1) - edge(root._widths.right, index)\n"
    "      readonly property real bottomLine: edge(root._widths.bottom, index + 1) - edge(root._widths.bottom, index)\n"
    "      readonly property real leftLine: edge(root._widths.left, index + 1) - edge(root._widths.left, index)\n"
    "\n"
    "      // Where a ring starts on a side: the rings share its width out, so they\n"
    "      // never reach past it.\n"
    "      function edge(width, ring) {\n"
    "        return Math.round(width * ring / root._bevel.length)\n"
    "      }\n"
    "\n"
    "      anchors.fill: parent\n"
    "      anchors.topMargin: edge(root._widths.top, index)\n"
    "      anchors.rightMargin: edge(root._widths.right, index)\n"
    "      anchors.bottomMargin: edge(root._widths.bottom, index)\n"
    "      anchors.leftMargin: edge(root._widths.left, index)\n"
    "      clip: true\n"
    "\n"
    "      Rectangle { width: parent.width; height: ring.topLine; color: ring.modelData.light }\n"
    "      Rectangle { width: ring.leftLine; height: parent.height; color: ring.modelData.light }\n"
    "      Rectangle { y: parent.height - height; width: parent.width; height: ring.bottomLine; color: ring.modelData.dark }\n"
    "      Rectangle { x: parent.width - width; width: ring.rightLine; height: parent.height; color: ring.modelData.dark }\n"
    "    }\n"
    "  }\n"
    "\n"
    "  // Drawn at twice its size, as hexciri-theme-unpack makes it, and halved here.\n"
    "  Loader {\n"
    "    active: !!root.borderSpec?.image\n"
    "\n"
    "    sourceComponent: BorderImage {\n"
    "      width: root.width * 2\n"
    "      height: root.height * 2\n"
    "      scale: 0.5\n"
    "      transformOrigin: Item.TopLeft\n"
    "      source: root.borderSpec.image\n"
    "      border { top: root._widths.top * 2; right: root._widths.right * 2; bottom: root._widths.bottom * 2; left: root._widths.left * 2 }\n"
    "      horizontalTileMode: BorderImage.Round\n"
    "      verticalTileMode: BorderImage.Round\n"
    "    }\n"
    "  }\n"
    "\n"
    "  Shape {\n"
    "    visible: root._bevel.length === 0 && !root.borderSpec?.image\n"
    "    anchors.fill: parent\n",
    "BorderOverlay.qml bevel strips + frame image",
)

# --- Ui/BorderSurface.qml: texture support ---
edit(
    "shell/Ui/BorderSurface.qml",
    "import QtQuick\n"
    "import qs.Commons\n",
    "import QtQuick\n"
    "import QtQuick.Shapes\n"
    "import qs.Commons\n"
    "import \"../Commons/BorderGeometry.js\" as Geometry\n",
    "BorderSurface.qml imports for texture",
)
edit(
    "shell/Ui/BorderSurface.qml",
    "  property var borderSpec: Border.none()\n"
    "  property real padding: 0\n",
    "  property var borderSpec: Border.none()\n"
    "  // Lines over the fill, from Border.texture(section).\n"
    "  property var texture: null\n"
    "  property real padding: 0\n",
    "BorderSurface.qml texture property",
)
edit(
    "shell/Ui/BorderSurface.qml",
    "  border.color: Border.canUseNative(borderSpec) ? Border.color(borderSpec) : \"transparent\"\n"
    "  border.width: Border.canUseNative(borderSpec) ? Border.uniformWidth(borderSpec) : 0\n"
    "\n"
    "  Loader {\n",
    "  border.color: Border.canUseNative(borderSpec) ? Border.color(borderSpec) : \"transparent\"\n"
    "  border.width: Border.canUseNative(borderSpec) ? Border.uniformWidth(borderSpec) : 0\n"
    "\n"
    "  // First, so everything the surface holds is drawn over it, and inside the\n"
    "  // border, which a Rectangle draws beneath its children.\n"
    "  Loader {\n"
    "    anchors.fill: parent\n"
    "    active: !!root.texture\n"
    "\n"
    "    sourceComponent: Shape {\n"
    "      preferredRendererType: Shape.CurveRenderer\n"
    "\n"
    "      ShapePath {\n"
    "        strokeWidth: 0\n"
    "        fillGradient: LinearGradient {\n"
    "          y1: root.border.width\n"
    "          y2: y1 + root.texture.size * 2\n"
    "          spread: ShapeGradient.RepeatSpread\n"
    "\n"
    "          // Qt puts a stop before another at the same place, so these are a hair apart.\n"
    "          GradientStop { position: 0; color: root.texture.colors[0] }\n"
    "          GradientStop { position: 0.499; color: root.texture.colors[0] }\n"
    "          GradientStop { position: 0.501; color: root.texture.colors[1] }\n"
    "          GradientStop { position: 1; color: root.texture.colors[1] }\n"
    "        }\n"
    "        PathSvg { path: Geometry.surfacePath(root.width, root.height, root.effectiveRadius, root.roundingPower, root.border.width) }\n"
    "      }\n"
    "    }\n"
    "  }\n"
    "\n"
    "  Loader {\n",
    "BorderSurface.qml texture shape",
)

# --- Ui/Button.qml: control state fills + borders ---
edit(
    "shell/Ui/Button.qml",
    "  readonly property var _borderSpec: _showFocusRing ? _focusBorderSpec\n"
    "    : hot                      ? _hoverBorderSpec\n"
    "    : selected                 ? (Border.controlHasWidth(\"selected\") ? _selectedBorderSpec : (bordered ? _normalBorderSpec : Border.none()))\n"
    "    : bordered                 ? _normalBorderSpec\n"
    "    : Border.none()\n"
    "\n"
    "  color: mouseArea.pressed ? Style.pressedFillFor(root.foreground, root.accent)\n"
    "    : _showFocusRing       ? Style.focusFillFor(root.foreground, root.accent)\n"
    "    : hot                  ? Style.hoverFillFor(root.foreground, root.accent)\n"
    "    : selected             ? Style.selectedFillFor(root.foreground, root.accent)\n"
    "    : active               ? Style.selectedFillFor(root.foreground, root.accent)\n"
    "    : background\n",
    "  readonly property string _state: mouseArea.pressed ? \"pressed\" : _showFocusRing ? \"focus\" : hot ? \"hover-cursor\" : selected || active ? \"selected\" : \"normal\"\n"
    "  readonly property var _restingBorderSpec: _showFocusRing ? _focusBorderSpec\n"
    "    : hot                      ? _hoverBorderSpec\n"
    "    : selected                 ? (Border.controlHasWidth(\"selected\") ? _selectedBorderSpec : (bordered ? _normalBorderSpec : Border.none()))\n"
    "    : bordered                 ? _normalBorderSpec\n"
    "    : Border.none()\n"
    "\n"
    "  color: _state === \"pressed\"    ? Style.pressedFillFor(root.foreground, root.accent)\n"
    "    : _state === \"focus\"         ? Style.focusFillFor(root.foreground, root.accent)\n"
    "    : _state === \"hover-cursor\"  ? Style.hoverFillFor(root.foreground, root.accent)\n"
    "    : _state === \"selected\"      ? Style.selectedFillFor(root.foreground, root.accent)\n"
    "    : background\n",
    "Button.qml state fill",
)
edit(
    "shell/Ui/Button.qml",
    "  borderSpec: _borderSpec\n",
    "  borderSpec: mouseArea.pressed ? Border.controlSpecOr(\"pressed\", _restingBorderSpec) : _restingBorderSpec\n"
    "  fillGradient: bordered || _state !== \"normal\" ? Commons.Color.controlFill(_state) : null\n",
    "Button.qml borderSpec + controlFill",
)

# --- Ui/TextField.qml, NumberField.qml ---
edit(
    "shell/Ui/TextField.qml",
    "  readonly property var _borderSpec: Border.controlSpec(_focused ? \"focus\" : (_hot ? \"hover-cursor\" : \"normal\"), root.foreground, root.accent)\n",
    "  readonly property var _borderSpec: Border.controlSpecOr(_focused ? \"field-focus\" : \"field\", Border.controlSpec(_focused ? \"focus\" : (_hot ? \"hover-cursor\" : \"normal\"), root.foreground, root.accent))\n",
    "TextField.qml field border tokens",
)
edit(
    "shell/Ui/TextField.qml",
    "  background: BorderSurface {\n"
    "    color: Style.controlFill(root._focused, root._hot, root.foreground, root.accent)\n"
    "    borderSpec: root._borderSpec\n",
    "  background: BorderSurface {\n"
    "    color: Style.controlFill(root._focused, root._hot, root.foreground, root.accent)\n"
    "    fillGradient: Commons.Color.controlFill(\"field\")\n"
    "    borderSpec: root._borderSpec\n",
    "TextField.qml field fill",
)
edit(
    "shell/Ui/NumberField.qml",
    "    readonly property var _borderSpec: Border.controlSpec(_focused ? \"focus\" : (_hot ? \"hover-cursor\" : \"normal\"), root.foreground, root.accent)\n",
    "    readonly property var _borderSpec: Border.controlSpecOr(_focused ? \"field-focus\" : \"field\", Border.controlSpec(_focused ? \"focus\" : (_hot ? \"hover-cursor\" : \"normal\"), root.foreground, root.accent))\n",
    "NumberField.qml field border tokens",
)
edit(
    "shell/Ui/NumberField.qml",
    "    background: BorderSurface {\n"
    "      color: Style.controlFill(spin._focused, spin._hot, root.foreground, root.accent)\n"
    "      borderSpec: spin._borderSpec\n",
    "    background: BorderSurface {\n"
    "      color: Style.controlFill(spin._focused, spin._hot, root.foreground, root.accent)\n"
    "      fillGradient: Commons.Color.controlFill(\"field\")\n"
    "      borderSpec: spin._borderSpec\n",
    "NumberField.qml field fill",
)
edit(
    "shell/Ui/PopupCard.qml",
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: root.borderSpec\n"
    "    padding: root.padding\n",
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: root.borderSpec\n"
    "    texture: Border.texture(\"popups\")\n"
    "    padding: root.padding\n",
    "PopupCard.qml popups texture",
)
edit(
    "shell/Ui/KeyboardPanel.qml",
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: root.borderSpec\n"
    "    padding: root.padding\n",
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: root.borderSpec\n"
    "    texture: Border.texture(\"popups\")\n"
    "    padding: root.padding\n",
    "KeyboardPanel.qml popups texture",
)

# --- surface consumers: bar, clipboard, desktop icons, emojis, menu, toast, polkit, reminders, monitor ---
edit(
    "shell/plugins/bar/Bar.qml",
    "      Rectangle {\n"
    "        anchors.fill: parent\n"
    "        color: root.transparent ? \"transparent\" : (root.glassy ? root.glassBackground : root.background)\n"
    "      }\n",
    "      // A theme's edge and texture belong to a solid bar: over a clear one they\n"
    "      // would be lines across the wallpaper.\n"
    "      BorderSurface {\n"
    "        readonly property bool solid: !root.transparent && !root.glassy\n"
    "\n"
    "        anchors.fill: parent\n"
    "        color: root.transparent ? \"transparent\" : (root.glassy ? root.glassBackground : root.background)\n"
    "        borderSpec: solid ? Border.surfaceSpec(\"bar\", \"border\", root.background, 0) : Border.none()\n"
    "        texture: solid ? Border.texture(\"bar\") : null\n"
    "      }\n",
    "Bar.qml bar edge + texture",
)
edit(
    "shell/plugins/clipboard/Clipboard.qml",
    "      fillGradient: Commons.Color.menu.backgroundGradient\n"
    "      borderSpec: root.borderSpec\n",
    "      fillGradient: Commons.Color.menu.backgroundGradient\n"
    "      texture: Border.texture(\"menu\")\n"
    "      borderSpec: root.borderSpec\n",
    "Clipboard.qml menu texture",
)
edit(
    "shell/plugins/desktop-icons/DesktopIcons.qml",
    "      anchors { top: true; bottom: true; left: !root.onRight; right: root.onRight }\n"
    "      implicitWidth: (root.list ? listing : grid).width + Style.space(24)\n",
    "      anchors { top: true; bottom: true; left: !root.onRight; right: root.onRight }\n"
    "      margins { top: Style.bar.frame; bottom: Style.bar.frame; left: Style.bar.frame; right: Style.bar.frame }\n"
    "      implicitWidth: (root.list ? listing : grid).width + Style.space(24)\n",
    "DesktopIcons.qml bar frame margins",
)
edit(
    "shell/plugins/emojis/Emojis.qml",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "      color: root.background\n"
    "      texture: Border.texture(\"menu\")\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "Emojis.qml menu texture",
)
edit(
    "shell/plugins/menu/Menu.qml",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      texture: Border.texture(\"menu\")\n"
    "      padding: root.contentMargin\n",
    "Menu.qml menu texture",
)
edit(
    "shell/plugins/notifications/Toast.qml",
    "    color: Commons.Color.notifications.background\n"
    "    borderSpec: Border.surfaceSpec(\"notifications\", \"border\", Commons.Color.notifications.border,\n",
    "    color: Commons.Color.notifications.background\n"
    "    texture: Border.texture(\"notifications\")\n"
    "    borderSpec: Border.surfaceSpec(\"notifications\", \"border\", Commons.Color.notifications.border,\n",
    "Toast.qml notifications texture",
)
edit(
    "shell/plugins/polkit/PolkitAgent.qml",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      texture: Border.texture(\"polkit\")\n"
    "      padding: root.contentMargin\n",
    "PolkitAgent.qml polkit texture",
)
edit(
    "shell/plugins/reminders/ReminderFlow.qml",
    "      color: root.background\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "      color: root.background\n"
    "      texture: Border.texture(\"menu\")\n"
    "      borderSpec: root.borderSpec\n"
    "      padding: root.contentMargin\n",
    "ReminderFlow.qml menu texture",
)
edit(
    "shell/plugins/panels/monitor/Panel.qml",
    "        color: Commons.Color.popups.background\n"
    "        borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "        padding: Style.spacing.sm\n",
    "        color: Commons.Color.popups.background\n"
    "        texture: Border.texture(\"popups\")\n"
    "        borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "        padding: Style.spacing.sm\n",
    "monitor Panel.qml popups texture",
)

# --- indicator activeColor hunk (25197); PasswordlessLogin is absent at this pin ---
edit(
    "shell/plugins/bar/indicators/PasswordlessSudo.qml",
    "import qs.Commons\n"
    "import qs.Commons as Commons\n"
    "import qs.Ui\n",
    "import qs.Commons\n"
    "import qs.Ui\n",
    "PasswordlessSudo.qml drop unused Commons alias",
)
edit(
    "shell/plugins/bar/indicators/PasswordlessSudo.qml",
    "  useActiveColor: true\n"
    "  activeColor: Commons.Color.urgent\n"
    "  revealWhenInactive: false\n",
    "  useActiveColor: true\n"
    "  revealWhenInactive: false\n",
    "PasswordlessSudo.qml drop hard-coded activeColor",
)
edit(
    "shell/plugins/bar/indicators/RemoteSession.qml",
    "  useActiveColor: true\n"
    "  activeColor: Commons.Color.urgent\n"
    "  revealWhenInactive: false\n",
    "  useActiveColor: true\n"
    "  revealWhenInactive: false\n",
    "RemoteSession.qml drop hard-coded activeColor",
)

# --- AppGrid + DockWindow surfaces/textures and dock tokens (25197) ---
edit(
    "shell/plugins/dock/AppGrid.qml",
    "      y: fitsAbove ? card.y - height - gap : Math.min(card.y + card.height + gap, panel.height - height - Style.gapsOut)\n"
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.menu.background\n"
    "      borderSpec: Border.surfaceSpec(\"menu\", \"border\", Commons.Color.menu.border, root.borderWidth)\n",
    "      y: fitsAbove ? card.y - height - gap : Math.min(card.y + card.height + gap, panel.height - height - Style.gapsOut)\n"
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.menu.background\n"
    "      texture: Border.texture(\"menu\")\n"
    "      borderSpec: Border.surfaceSpec(\"menu\", \"border\", Commons.Color.menu.border, root.borderWidth)\n",
    "AppGrid.qml answer card texture",
)
edit(
    "shell/plugins/dock/AppGrid.qml",
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.menu.background\n"
    "      borderSpec: Border.surfaceSpec(\"menu\", \"border\", Commons.Color.menu.border, root.borderWidth)\n"
    "      padding: root.contentMargin\n"
    "      opacity: root.dragging ? 0 : 1\n",
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.menu.background\n"
    "      texture: Border.texture(\"menu\")\n"
    "      borderSpec: Border.surfaceSpec(\"menu\", \"border\", Commons.Color.menu.border, root.borderWidth)\n"
    "      padding: root.contentMargin\n"
    "      opacity: root.dragging ? 0 : 1\n",
    "AppGrid.qml menu card texture",
)
edit(
    "shell/plugins/dock/AppGrid.qml",
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.popups.background\n"
    "      borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n",
    "      radius: Style.cornerRadius\n"
    "      color: Commons.Color.popups.background\n"
    "      texture: Border.texture(\"popups\")\n"
    "      borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n",
    "AppGrid.qml popups texture",
)

edit(
    "shell/plugins/dock/DockWindow.qml",
    "  readonly property int iconSize: Math.round(36 * Style.fontScale)\n",
    "  // A theme's icons go no larger than lets the default apps fit a small screen.\n"
    "  readonly property int iconSize: Math.round(Math.max(16, Math.min(64, Number(Border.value(\"dock\", \"icon-size\")) || 36)) * Style.fontScale)\n",
    "DockWindow.qml dock icon-size",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "  Rectangle {\n"
    "    readonly property int inset: window.iconInset - Style.spacing.sm\n"
    "    readonly property int past: Style.spacing.xxs\n",
    "  // A theme's [dock] can draw it as a plate of its own.\n"
    "  BorderSurface {\n"
    "    readonly property int inset: window.iconInset - Style.spacing.sm\n"
    "    readonly property int past: Style.spacing.xxs\n",
    "DockWindow.qml shelf BorderSurface",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "    visible: on && window.present && body.tuck < window.slotSize + window.gap\n"
    "    opacity: body.opacity\n"
    "    color: Util.alpha(Commons.Color.background, 0.35)\n"
    "    radius: Math.round(window.slotSize * 0.2)\n",
    "    visible: on && window.present && body.tuck < window.slotSize + window.gap\n"
    "    opacity: body.opacity * Border.alpha(\"dock\", \"background-alpha\", 0.35)\n"
    "    color: Commons.Color.background\n"
    "    texture: Border.texture(\"dock\")\n"
    "    // Fades the lines, the border and what's under them as one.\n"
    "    layer.enabled: !!texture || usesOverlayBorder\n"
    "    borderSpec: Border.surfaceSpec(\"dock\", \"border\", \"transparent\", 0)\n"
    "    radius: texture ? 0 : Math.round(window.slotSize * 0.2)\n",
    "DockWindow.qml dock shelf tokens",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }\n"
    "\n"
    "      Grid {\n"
    "        // Snapped to device pixels, so a scaled display can use its half steps.\n",
    "      Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }\n"
    "\n"
    "      AppIcon {\n"
    "        id: appsIcon\n"
    "        // Only an icon's name: a theme doesn't get to point at a file.\n"
    "        readonly property string name: (String(Border.value(\"dock\", \"apps-icon\")).match(/^[\\w.+-]+$/) || [\"\"])[0]\n"
    "        anchors.fill: parent\n"
    "        // Without the icon, the library's stand-in for any app is no use here.\n"
    "        readonly property var library: window.dock ? window.dock.appLibrary : null\n"
    "        readonly property string found: name && library ? library.iconSource(name) : \"\"\n"
    "        source: found && found !== library.iconSource(\"\") ? found : \"\"\n"
    "      }\n"
    "\n"
    "      Grid {\n"
    "        visible: !appsIcon.ready\n"
    "        // Snapped to device pixels, so a scaled display can use its half steps.\n",
    "DockWindow.qml themed apps icon",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "    property url source\n"
    "\n"
    "    function reveal() {\n",
    "    property url source\n"
    "    readonly property bool ready: current.status === Image.Ready || previous.source.toString() !== \"\"\n"
    "\n"
    "    function reveal() {\n",
    "DockWindow.qml AppIcon ready",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "    x: window.popupX(window.menuSlot, menu)\n"
    "    y: window.popupY(window.menuSlot, menu)\n"
    "    radius: Style.cornerRadius\n"
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "    padding: Style.spacing.sm\n",
    "    x: window.popupX(window.menuSlot, menu)\n"
    "    y: window.popupY(window.menuSlot, menu)\n"
    "    radius: Style.cornerRadius\n"
    "    color: Commons.Color.popups.background\n"
    "    texture: Border.texture(\"popups\")\n"
    "    borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "    padding: Style.spacing.sm\n",
    "DockWindow.qml menu popups texture",
)
edit(
    "shell/plugins/dock/DockWindow.qml",
    "    x: window.submenuX(submenu)\n"
    "    y: window.submenuY(row, submenu)\n"
    "    radius: Style.cornerRadius\n"
    "    color: Commons.Color.popups.background\n"
    "    borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "    padding: Style.spacing.sm\n",
    "    x: window.submenuX(submenu)\n"
    "    y: window.submenuY(row, submenu)\n"
    "    radius: Style.cornerRadius\n"
    "    color: Commons.Color.popups.background\n"
    "    texture: Border.texture(\"popups\")\n"
    "    borderSpec: Border.surfaceSpec(\"popups\", \"border\", Commons.Color.popups.border, Style.normalBorderWidth)\n"
    "    padding: Style.spacing.sm\n",
    "DockWindow.qml submenu popups texture",
)

print("surface tokens and textures: %d edits applied" % changed)
