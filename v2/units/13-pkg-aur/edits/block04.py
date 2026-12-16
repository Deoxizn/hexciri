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


# Upstream #17899: a failed package install left the editor/terminal installer
# returning success, so the default app changed to something not installed.
for script, name in (("hexciri-install-editor-emacs", "Emacs"),
                     ("hexciri-install-editor-helix", "Helix"),
                     ("hexciri-install-editor-vscode", "VSCode"),
                     ("hexciri-install-editor-zed", "Zed Editor")):
    edit("bin/" + script,
         'echo "Installing %s..."\n' % name,
         'set -e\n\necho "Installing %s..."\n' % name,
         "%s stops on a failed install" % script)

edit("bin/hexciri-install-terminal",
     '  echo "Failed to install $package"\n',
     '  echo "Failed to install $package"\n  exit 1\n',
     "install-terminal reports a failed install")

print("failed install exits: %d edits applied" % changed)
