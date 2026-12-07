import sys

root = sys.argv[1]
changed = []

# The palette defaults, verbatim from the PR. The old hardcoded literals
# become one named dict so loadColors() can reset omitted keys to them.
# Note the `+ '"'` on OLD_PALETTE's last line: a raw triple-quoted string
# cannot end in a content `"`, the terminator would swallow it (and the
# leftover quote would corrupt the patched file), so the closing quote is
# concatenated. Do not "simplify" that line back to plain `"""`.
OLD_PALETTE = r"""  property color foreground: "#cacccc"
  property color background: "#101315"
  property color accent: "#cacccc"
  property color urgent: "#a55555"
  // A caution short of urgent: the theme's yellow.
  property color warning: "#c4a35a"
  property color muted: "#707880""" + '"'

NEW_PALETTE = r"""  readonly property var _paletteDefaults: ({
    foreground: "#cacccc",
    background: "#101315",
    accent: "#cacccc",
    urgent: "#a55555",
    warning: "#c4a35a",
    muted: "#707880"
  })

  property color foreground: _paletteDefaults.foreground
  property color background: _paletteDefaults.background
  property color accent: _paletteDefaults.accent
  property color urgent: _paletteDefaults.urgent
  // A caution short of urgent: the theme's yellow.
  property color warning: _paletteDefaults.warning
  property color muted: _paletteDefaults.muted"""

# loadColors(), verbatim from the PR: collect every key from the file into
# `named` first, then resolve all six roles from that file alone, so a
# missing key resets to its default instead of keeping the previous
# theme's color. Explicit keys beat Base24 aliases regardless of order.
OLD_LOADCOLORS = r"""  function loadColors(raw) {
    var lines = String(raw || "").split("\n")
    var foundAccent = false
    var foundMuted = false
    var loadedForeground = false
    var loadedBackground = false
    var color0Value = ""
    var color4Value = ""
    var color7Value = ""
    var color8Value = ""
    for (var i = 0; i < lines.length; i++) {
      var match = lines[i].match(/^\s*([A-Za-z0-9_-]+)\s*=\s*["']?(#[0-9A-Fa-f]{6})/)
      if (!match) continue
      if (match[1] === "foreground") { foreground = match[2]; loadedForeground = true }
      else if (match[1] === "background") { background = match[2]; loadedBackground = true }
      // Prefer the explicit `accent` key; only fall back to color4 when the
      // theme doesn't define a separate accent. color4 appears later in the
      // file so the old single-property approach clobbered accent with it.
      else if (match[1] === "accent") { accent = match[2]; foundAccent = true }
      else if (match[1] === "muted") { muted = match[2]; foundMuted = true }
      else if (match[1] === "color0") color0Value = match[2]
      else if (match[1] === "color4") color4Value = match[2]
      else if (match[1] === "color7") color7Value = match[2]
      else if (match[1] === "color8") color8Value = match[2]
      else if (match[1] === "red" || match[1] === "color1") urgent = match[2]
      else if (match[1] === "yellow" || match[1] === "color3") warning = match[2]
    }
    if (!loadedBackground && color0Value.length > 0) background = color0Value
    if (!loadedForeground && color7Value.length > 0) foreground = color7Value
    if (!foundAccent && color4Value.length > 0) accent = color4Value
    if (!foundMuted) muted = color8Value.length > 0 ? color8Value : foreground
  }"""

NEW_LOADCOLORS = r"""  function loadColors(raw) {
    var lines = String(raw || "").split("\n")
    var named = Object.create(null)
    var nextUrgent = _paletteDefaults.urgent
    var nextWarning = _paletteDefaults.warning
    for (var i = 0; i < lines.length; i++) {
      var match = lines[i].match(/^\s*([A-Za-z0-9_-]+)\s*=\s*["']?(#[0-9A-Fa-f]{6})/)
      if (!match) continue
      var key = match[1]
      var value = match[2]
      named[key] = value
      if (key === "red" || key === "color1") nextUrgent = value
      else if (key === "yellow" || key === "color3") nextWarning = value
    }
    // Resolve every stop from this file so a missing key cannot retain a color
    // from the previous theme. Explicit foreground, background, and accent
    // take precedence over their Base24 aliases.
    foreground = named.foreground || named.color7 || _paletteDefaults.foreground
    background = named.background || named.color0 || _paletteDefaults.background
    accent = named.accent || named.color4 || _paletteDefaults.accent
    urgent = nextUrgent
    warning = nextWarning
    muted = named.muted || named.color8 || foreground
  }"""

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    ("shell/Commons/Color.qml",
     OLD_PALETTE, NEW_PALETTE,
     "Color palette: name the defaults as _paletteDefaults (PR #20353)"),
    ("shell/Commons/Color.qml",
     OLD_LOADCOLORS, NEW_LOADCOLORS,
     "Color loadColors: resolve every role from this file, reset omitted keys (PR #20353)"),
    # Dropdown.qml: the row MouseArea's onClicked used to trust hover to
    # have set currentIndex. Select the clicked row first so a pointer
    # that jumps and clicks in one event applies the row under the click.
    ("shell/Ui/Dropdown.qml",
     "              onClicked: optionList.selectCurrent()",
     "              onClicked: {\n"
     "                optionList.currentIndex = parent.index\n"
     "                optionList.selectCurrent()\n"
     "              }",
     "Dropdown: select clicked row before applying it (PR #20353)"),
    # SearchableDropdown.qml: same fix on resultList.
    ("shell/Ui/SearchableDropdown.qml",
     "                  onClicked: resultList.selectCurrent()",
     "                  onClicked: {\n"
     "                    resultList.currentIndex = parent.index\n"
     "                    resultList.selectCurrent()\n"
     "                  }",
     "SearchableDropdown: select clicked row before applying it (PR #20353)"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("dropdown-palette patch: %d file edits applied" % len(changed))
