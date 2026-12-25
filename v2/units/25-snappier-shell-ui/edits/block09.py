import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Port of upstream PR #24364: show clipboard text mentioning a file URL as text.
edit("shell/plugins/clipboard/ClipboardHistory.js",
     """  var lines = String(entry.text || "").split(/\\r?\\n/)
  var paths = []
  for (var i = 0; i < lines.length; i++) {
    var path = decodeFileUri(lines[i])
    if (path) paths.push(path)
  }
  return paths""",
     """  var lines = String(entry.text || "").split(/\\r?\\n/)
  var paths = []
  for (var i = 0; i < lines.length; i++) {
    if (!lines[i].trim()) continue
    var path = decodeFileUri(lines[i])
    if (!path) return []
    paths.push(path)
  }
  return paths""",
     "ClipboardHistory.js shows text mentioning a file URL as text")

print("clipboard-url-text: %d edits applied" % changed)
