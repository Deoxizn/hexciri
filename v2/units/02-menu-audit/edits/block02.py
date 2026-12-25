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


# Port of upstream PR #24357: keep percent signs in terminal app launchers.
edit("bin/hexciri-tui-install",
     'Exec=xdg-terminal-exec --app-id=$APP_CLASS -e $APP_EXEC\n',
     'Exec=xdg-terminal-exec --app-id=$APP_CLASS -e ${APP_EXEC//%/%%}\n',
     "tui-install keeps percent signs in commands")

print("tui-percent: %d edits applied" % changed)
