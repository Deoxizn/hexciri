import sys

root = sys.argv[1]


def edit(rel, old, new, label):
    fp = root + "/" + rel
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        sys.exit("ERROR: %s anchor occurs %d times, want 1: %s" % (rel, s.count(old), label))
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: %s" % label)


edit(
    "default/i18n/en/cli.json",
    '  "crash.processCrashed": "Process crashed: %1",\n  "default.browserSet"',
    '  "crash.processCrashed": "Process crashed: %1",\n'
    '  "cursors.removeExtraTitle": "Remove extra cursor set",\n'
    '  "cursors.repoPlaceholder": "Cursor set git repository URL",\n'
    '  "cursors.themed": "This theme has its own cursors",\n'
    '  "cursors.themedBody": "Your pick will show with other themes",\n'
    '  "default.browserSet"',
    "cli.json: cursor strings",
)

edit(
    "bin/hexciri",
    'GROUP_DESCRIPTIONS[crash]="Crash notification controls"\n',
    'GROUP_DESCRIPTIONS[crash]="Crash notification controls"\n'
    'GROUP_DESCRIPTIONS[cursors]="Mouse cursor set management"\n',
    "dispatcher: cursors group description",
)
