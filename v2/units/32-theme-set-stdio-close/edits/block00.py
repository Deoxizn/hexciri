import os
import sys

root = sys.argv[1]
changed = []

link = root + "/bin/hexciri-theme-set"
# bin/hexciri-theme-set is a symlink to bin/hexciri-theme on live nyx;
# realpath follows it (and is a no-op for a real file), so the edit lands
# in the file that actually holds set_theme_background either way.
target = os.path.realpath(link)
if not os.path.lexists(link):
    print("WARN: bin/hexciri-theme-set not in fork output, skipping (snapshot cleanup stdio)")
    sys.exit(0)
if not os.path.isfile(target):
    print("WARN: bin/hexciri-theme-set resolves to %s, not in fork output, skipping (snapshot cleanup stdio)" % target)
    sys.exit(0)

REPLACEMENTS = [
    ('    (sleep 3; rm -f "$OLD_BACKGROUND_SNAPSHOT" "$new_background_snapshot") &',
     '    (sleep 3; rm -f "$OLD_BACKGROUND_SNAPSHOT" "$new_background_snapshot") </dev/null >/dev/null 2>&1 9>&- &',
     "theme-set: both-snapshots cleanup closes stdio"),
    ('    (sleep 3; rm -f "$new_background_snapshot") &',
     '    (sleep 3; rm -f "$new_background_snapshot") </dev/null >/dev/null 2>&1 9>&- &',
     "theme-set: new-snapshot cleanup closes stdio"),
    ('      (sleep 3; rm -f "$OLD_BACKGROUND_SNAPSHOT") &',
     '      (sleep 3; rm -f "$OLD_BACKGROUND_SNAPSHOT") </dev/null >/dev/null 2>&1 9>&- &',
     "theme-set: old-snapshot cleanup closes stdio"),
]

with open(target) as f:
    s = f.read()
for old, new, label in REPLACEMENTS:
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (target, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed.append(label)
if changed:
    with open(target, "w") as f:
        f.write(s)

for label in changed:
    print("patched: %s" % label)
print("theme-set-stdio-close patch: %d file edits applied" % len(changed))
