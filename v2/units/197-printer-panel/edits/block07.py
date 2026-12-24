import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-launch-browser"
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


edit('  systemd-run --user --quiet --collect --unit="hexciri-browser-$(date +%s%N)" \\\n',
     '  systemd-run --user --quiet --collect --expand-environment=no --unit="hexciri-browser-$(date +%s%N)" \\\n',
     'launch-browser: keep $ in URLs and args literal')

print("launch-browser systemd-run: %d edits applied" % changed)
