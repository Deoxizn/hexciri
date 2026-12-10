import json
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #22263: symbols like € and → join the emoji picker.
# Anchors are written against the forked text after all 192 units: unit
# 43 bound the grid to filteredEmojis and unit 58 added emojisLoaded,
# but the rebuildDisplay filter line, loadEmojis and the cell Text are
# unchanged. The fork never had pointerGate.reset() in rebuildDisplay
# (absent from the pinned Emojis.qml), so the PR's pointerGate context
# line is not part of any anchor. PR #16956 (groups/favorites/recents)
# is NOT ported in Hexciri, so no rebase was needed. The fork carries
# no test/ dir, so the PR's test hunks are not ported. symbols.json
# itself arrives via files/, verbatim from the PR head, never
# hand-written. Non-ASCII literals below are \u escapes so the written
# bytes match upstream exactly regardless of locale; files are opened
# as UTF-8 explicitly.
REPLACEMENTS = [
    # The symbols list, beside the emojis list.
    ("shell/plugins/emojis/Emojis.qml",
     "  property var emojis: []\n",
     "  property var emojis: []\n"
     "  property var symbols: []\n",
     "Emojis.qml: symbols property",
     None),
    # loadSymbols() mirrors loadEmojis(), right after it.
    ("shell/plugins/emojis/Emojis.qml",
     "    if (root.opened) root.rebuildDisplay()\n"
     "  }\n"
     "\n"
     "  function rebuildDisplay() {\n",
     "    if (root.opened) root.rebuildDisplay()\n"
     "  }\n"
     "\n"
     "  function loadSymbols(raw) {\n"
     "    root.symbols = EmojiSearch.parseEmojis(raw)\n"
     "    if (root.opened) root.rebuildDisplay()\n"
     "  }\n"
     "\n"
     "  function rebuildDisplay() {\n",
     "Emojis.qml: loadSymbols()",
     None),
    # Symbols follow the emojis, so scrolling reaches them past the flags
    # and a search finds € beside 💶. The 1000 cap goes: each list is
    # capped at its own length instead.
    ("shell/plugins/emojis/Emojis.qml",
     "    var out = EmojiSearch.filterEmojis(root.emojis, root.filterText, 1000)\n",
     "    // Symbols follow the emojis, so scrolling reaches them past the flags\n"
     "    // and a search finds \u20ac beside \U0001F4B6.\n"
     "    var out = EmojiSearch.filterEmojis(root.emojis, root.filterText, root.emojis.length)\n"
     "      .concat(EmojiSearch.filterEmojis(root.symbols, root.filterText, root.symbols.length))\n",
     "Emojis.qml: rebuildDisplay appends filtered symbols",
     None),
    # A second FileView loads symbols.json beside emojis.json.
    ("shell/plugins/emojis/Emojis.qml",
     "  FileView {\n"
     "    path: root.omarchyPath + \"/shell/plugins/emojis/emojis.json\"\n"
     "    onLoaded: root.loadEmojis(text())\n"
     "  }\n",
     "  FileView {\n"
     "    path: root.omarchyPath + \"/shell/plugins/emojis/emojis.json\"\n"
     "    onLoaded: root.loadEmojis(text())\n"
     "  }\n"
     "\n"
     "  FileView {\n"
     "    path: root.omarchyPath + \"/shell/plugins/emojis/symbols.json\"\n"
     "    onLoaded: root.loadSymbols(text())\n"
     "  }\n",
     "Emojis.qml: FileView loads symbols.json",
     None),
    # Grid-cell text takes the selected colour under the cursor.
    ("shell/plugins/emojis/Emojis.qml",
     "                text: parent.modelData.e\n",
     "                text: parent.modelData.e\n"
     "                color: parent.hasCursor ? root.selectedText : root.foreground\n",
     "Emojis.qml: grid cell text uses selectedText under cursor",
     None),
    # Manifest description mentions symbols.
    ("shell/plugins/emojis/manifest.json",
     "  \"description\": \"Search, copy, and type emojis\",\n",
     "  \"description\": \"Search, copy, and type emojis and symbols\",\n",
     "emojis manifest: description mentions symbols",
     None),
    # Search placeholder mentions symbols.
    ("default/i18n/en/shell.json",
     "  \"emojis.search\": \"Search emojis\u2026\",\n",
     "  \"emojis.search\": \"Search emojis and symbols\u2026\",\n",
     "i18n: emojis.search mentions symbols",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("emoji-picker-symbols patch: %d file edits applied" % len(changed))
