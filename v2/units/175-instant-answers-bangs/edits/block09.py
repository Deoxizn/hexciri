import sys

root = sys.argv[1]
fp = root + "/shell/services/PluginShellApi.qml"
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


edit('  property var idleConfig: ({})\n\n  property var _serviceLookup: null\n',
     '  property var idleConfig: ({})\n  property var menuConfig: ({})\n  property bool sessionLocked: false\n\n  property var _serviceLookup: null\n',
     'PluginShellApi.qml: menuConfig and sessionLocked properties')

print("PluginShellApi properties: %d edits applied" % changed)
