import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('shell/plugins/notifications/Delivery.js',
     "  return spaces >= 2\n}\n\n// The bar's thickness on one screen (a notch can thicken it on one only), 0\n// when hidden, the default when there is no bar.\nfunction barThickness(bar, screenName, defaultBarSize) {\n",
     '  return spaces >= 2\n}\n\n// What a screen reader says for a new card: who sent it, then its words. An\n// unnamed sender is left out, and so are icon-font glyphs, which have no words.\n// A long body is cut, as it is on the card.\nvar MAX_SPOKEN_BODY = 1000\n\nfunction spoken(row) {\n  var unnamed = row.app === "hexciri-action" || row.app === "notify-send"\n  var parts = [unnamed ? "" : row.source || row.app, row.summary, Security.bounded(row.bodyLine, MAX_SPOKEN_BODY)]\n  var out = "", last = ""\n  for (var i = 0; i < parts.length; i++) {\n    var part = String(parts[i] || "").replace(/[\\ue000-\\uf8ff]|[\\udb80-\\udbff][\\udc00-\\udfff]/g, "").replace(/\\s+/g, " ").trim()\n    if (!part || part === last) continue\n    out += (!out ? "" : /[.!?:…]$/.test(out) ? " " : ". ") + part\n    last = part\n  }\n  return out\n}\n\n// The bar\'s thickness on one screen (a notch can thicken it on one only), 0\n// when hidden, the default when there is no bar.\nfunction barThickness(bar, screenName, defaultBarSize) {\n',
     'shell/plugins/notifications/Delivery.js hunk 1')

print("Group C 35-notification-toast-skip: %d edits applied" % changed)
