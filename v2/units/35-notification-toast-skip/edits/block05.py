import sys

root = sys.argv[1]
fp = root + "/shell/plugins/notifications/Toast.qml"

# Upstream #23654: the toast hardcoded Liberation Sans instead of the shell's
# chosen font.
OLD = 'font.family: "Liberation Sans"\n'
NEW = 'font.family: Style.font.family\n'

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("toast font follows the shell: already present, skipping")
else:
    if s.count(OLD) != 3:
        print("ERROR: expected 3 toast font anchors in %s, found %d" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW))
    print("patched: toast text follows the shell font (3 sites)")
print("toast font: done")
