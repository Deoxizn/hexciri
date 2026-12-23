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


edit('bin/hexciri-bar',
     '    commit "$NORMALIZE | .bar.id = \\$plugin" --arg plugin "$plugin"\n  fi\n  echo "Using $plugin as the active bar"\n}\n\ncmd_defaults() {\n',
     '    commit "$NORMALIZE | .bar.id = \\$plugin" --arg plugin "$plugin"\n  fi\n  echo "Using $plugin as the active bar"\n}\n\ncmd_reset() {\n  (( $# == 0 )) || fail "reset does not take arguments"\n  cmd_use omarchy.bar\n}\n\ncmd_defaults() {\n',
     'bin/hexciri-bar hunk 1')

print("Group C 168-169-running-checks: %d edits applied" % changed)
