import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/MenuModel.js"
changed = 0


def edit(old, new, label):
    global changed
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


edit('''  return out
}

if (typeof module !== "undefined") {
''',
     '''  return out
}

// `configured` is menu.width in shell.json and `own` the width a menu sets for
// its long labels. The setting only widens: labels are written to fit 300.
function cardWidth(configured, own) {
  return Math.max(own || 300, typeof configured === "number" ? configured : 0)
}

if (typeof module !== "undefined") {
''',
     'MenuModel.js: cardWidth helper')

edit('    displayRow: displayRow,\n    applyTranslations: applyTranslations\n  }\n}\n',
     '    displayRow: displayRow,\n    applyTranslations: applyTranslations,\n    cardWidth: cardWidth\n  }\n}\n',
     'MenuModel.js: export cardWidth')

print("menu model cardWidth: %d edits applied" % changed)
