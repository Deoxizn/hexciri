import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/plugins/menu/MenuModel.js',
     '    alt: value.alt || ""\n  }\n}', '    alt: value.alt || "",\n    important: value.important === true\n  }\n}',
     'MenuModel: normalizeItem carries important'),
    ('shell/plugins/menu/MenuModel.js',
     '    nextItems.root = { id: "root", parent: "", kind: "menu", icon: "", iconFont: "", label: (typeof rootLabel === "string" && rootLabel) ? rootLabel : "Go", title: "", target: "", description: "", aliases: [], searchTerms: [], when: "", checked: "", disabled: "", action: "", provider: "", alt: "" }', '    nextItems.root = { id: "root", parent: "", kind: "menu", icon: "", iconFont: "", label: (typeof rootLabel === "string" && rootLabel) ? rootLabel : "Go", title: "", target: "", description: "", aliases: [], searchTerms: [], when: "", checked: "", disabled: "", action: "", provider: "", alt: "", important: false }',
     'MenuModel: root item defaults important false'),
    ('shell/plugins/menu/MenuModel.js',
     'function termInSearchWords(term, text) {\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n', 'function termInSearchWords(term, text) {\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n\nfunction termPrefixesWord(term, text) {\n  if (!term) return false\n  var words = String(text || "").toLowerCase().split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i].indexOf(term) === 0) return true\n  }\n  return false\n}\n',
     'MenuModel: termPrefixesWord'),
    ('shell/plugins/menu/MenuModel.js',
     '  else if (label.indexOf(needle) === 0) score = 10\n  else if (label.indexOf(needle) >= 0) score = 30', '  else if (label.indexOf(needle) === 0) score = 10\n  // "chro" in "Google Chrome" is a word prefix, not a label prefix, so it\n  // would otherwise score as a contains-match and lose to Setup > Chrome.\n  // Just under a label prefix, so "vi" still puts Vim above Document Viewer.\n  else if (entry.kind === "app" && termPrefixesWord(needle, label)) score = 12\n  else if (label.indexOf(needle) >= 0) score = 30',
     'MenuModel: word-prefix score 12 tier'),
    ('shell/plugins/menu/MenuModel.js',
     '  if (entry.kind === "app") score -= 5\n\n  // Within a tier, a shallower entry wins', '  if (entry.kind === "app") score -= 5\n\n  // An important entry wins ties with equal matches, never a better match.\n  if (entry.important) score -= 1\n\n  // Within a tier, a shallower entry wins',
     'MenuModel: important entries win search ties'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  //   iconFont       font family used for the icon glyph, when it differs from the menu font\n', '  //   iconFont       font family used for the icon glyph, when it differs from the menu font\n  //   important      true ranks this entry above others matching a search equally well\n',
     'hexciri-menu.jsonc: document the important field'),
    ('default/hexciri/hexciri-menu.jsonc',
     '  "update.hexciri": {"icon":"\uf303","iconFont":"JetBrainsMono Nerd Font","label":"Hexciri","action":"hexciri-launch-floating-terminal-with-presentation hexciri-update"},', '  "update.hexciri": {"icon":"\uf303","iconFont":"JetBrainsMono Nerd Font","label":"Hexciri","important":true,"action":"hexciri-launch-floating-terminal-with-presentation hexciri-update"},',
     'hexciri-menu.jsonc: Update > Hexciri is important'),
    ('shell/plugins/menu/Menu.qml',
     '                anchors.left: parent.left\n                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(8)\n                y: contentColumn.y + labelText.y + (labelText.height - height) / 2\n              }', '                anchors.left: parent.left\n                anchors.leftMargin: root.rowReservedBorderLeft + Style.space(8)\n                y: contentColumn.y + labelText.y + (labelText.height - height) / 2\n\n                // Nerd Font icons overhang their advance to the right, so centre\n                // the ink instead, measured large as OpticalGlyph does.\n                TextMetrics {\n                  id: iconMetrics\n                  font.family: iconText.font.family\n                  font.pixelSize: iconText.font.pixelSize * 100\n                  text: iconText.text\n                }\n                transform: Translate {\n                  x: Math.round((iconMetrics.advanceWidth / 2 - (iconMetrics.tightBoundingRect.x + iconMetrics.tightBoundingRect.width / 2)) / 100)\n                }\n              }',
     'Menu.qml: centre menu icons by their ink'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 157: %d file edits applied" % len(changed))
