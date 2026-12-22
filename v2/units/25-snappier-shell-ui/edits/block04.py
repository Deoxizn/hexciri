import sys

root = sys.argv[1]
fp = root + "/shell/plugins/clipboard/ClipboardHistory.js"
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
    print("patched: %s" % label)


edit('  }\n}\n\nfunction addEntry(history, entry, limit) {\n  var normalized = normalizeEntry(entry)\n  var max = limit === undefined || limit === null ? 100 : Number(limit)\n  if (isNaN(max)) max = 100\n  max = Math.max(0, max)\n  if (!normalized) return Array.isArray(history) ? history.slice(0, max) : []\n  if (max === 0) return []\n\n',
     '  }\n}\n\n// Serialized size of a history list, for the byte bound.\nfunction historyBytes(history) {\n  var total = 0\n  for (var i = 0; i < history.length; i++) total += JSON.stringify(history[i]).length\n  return total\n}\n\nfunction addEntry(history, entry, limit, byteLimit) {\n  var normalized = normalizeEntry(entry)\n  var max = limit === undefined || limit === null ? 100 : Number(limit)\n  if (isNaN(max)) max = 100\n  max = Math.max(0, max)\n  var maxBytes = byteLimit === undefined || byteLimit === null ? 8 * 1024 * 1024 : Number(byteLimit)\n  if (isNaN(maxBytes) || maxBytes < 0) maxBytes = 8 * 1024 * 1024\n  if (!normalized) return Array.isArray(history) ? history.slice(0, max) : []\n  if (max === 0) return []\n\n',
     'clipboard bound hunk 1')

edit('    if (!existing || entryKey(existing) === key) continue\n    next.push(existing)\n  }\n\n  return next\n}\n',
     '    if (!existing || entryKey(existing) === key) continue\n    next.push(existing)\n  }\n\n  // Whole entries only: a huge entry is never truncated, the oldest are\n  // dropped, and the newest always stays.\n  while (next.length > 1 && historyBytes(next) > maxBytes) next.pop()\n\n  return next\n}\n',
     'clipboard bound hunk 2')

print("clipboard byte bound: %d edits applied" % changed)
