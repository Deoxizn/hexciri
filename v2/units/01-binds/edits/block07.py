import sys

root = sys.argv[1]
changed = 0


def edit(rel, old, new, label):
    global changed
    fp = root + "/" + rel
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if new in s and old not in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: %s anchor occurs %d times in %s, want 1: %s" % (rel, s.count(old), fp, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# PR #24661: only confirm a QR capture after the clipboard accepts it.
edit("bin/hexciri-capture-qr",
     'printf \'%s\' "$RESULT" | wl-copy --sensitive\n',
     'printf \'%s\' "$RESULT" | wl-copy --sensitive || exit 1\n',
     "capture-qr: fail when wl-copy fails (#24661)")

# PR #24837: stop the suspend toggle when its state cannot be saved.
edit("bin/hexciri-toggle-suspend",
     'hexciri-toggle suspend-off\n',
     'hexciri-toggle suspend-off || exit 1\n',
     "toggle-suspend: fail when the flag write fails (#24837)")

for label in []:
    pass
print("batch: %d file edits applied" % changed)
