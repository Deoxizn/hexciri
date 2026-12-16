import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-plugin-validate"

# Upstream #23337: a plugin under development is often linked into the plugins
# folder. Without the trailing slash find does not enter a folder that is
# itself a symlink, so the link was never judged; with it, only its contents are.
OLD = 'link=$(find "$PLUGIN_DIR" -name .git -prune -o -type l -print -quit 2>/dev/null)\n'
NEW = 'link=$(find "$PLUGIN_DIR/" -name .git -prune -o -type l -print -quit 2>/dev/null)\n'

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("plugin validate follows a linked plugin folder: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): plugin validate find" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: plugin validate enters a linked plugin folder")
print("plugin validate: done")
