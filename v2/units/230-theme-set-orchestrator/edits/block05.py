import json
import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- cli i18n strings for themed icons/screensavers ---
fp = os.path.join(root, "default/i18n/en/cli.json")
with open(fp, encoding="utf-8") as f:
    i18n = f.read()
if '"icons.themed"' in i18n:
    print("default/i18n/en/cli.json themes/screensaver strings already present, skipping")
else:
    a = '  "icons.repoPlaceholder": "Git repo URL (https or git@host:org/repo.git)",\n'
    b = '  "screensaver.enabled": "Screensaver enabled",\n'
    if a not in i18n or b not in i18n:
        print("ERROR: cli.json anchor missing", file=sys.stderr)
        sys.exit(1)
    i18n = i18n.replace(
        a,
        a + '  "icons.themed": "This theme has its own icons",\n'
            '  "icons.themedBody": "Your pick will show with other themes",\n',
        1,
    )
    i18n = i18n.replace(
        b,
        b + '  "screensaver.repoPlaceholder": "Git repo URL of a screensaver (https or git@host:org/repo.git)",\n'
            '  "screensaver.themed": "This theme has its own screensaver",\n'
            '  "screensaver.themedBody": "Your pick will show with other themes",\n',
        1,
    )
    json.loads(i18n)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(i18n)
    changed += 1
    print("patched: cli.json themed icons/screensaver keys")

print("theme set fonts + screening i18n: %d edits applied" % changed)
