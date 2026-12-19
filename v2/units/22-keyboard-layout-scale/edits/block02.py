import sys

root = sys.argv[1]
fp = root + "/shell/Ui/KeyboardPanel.qml"

# Upstream #23494: the watcher reports items moving and resizing, not an anchor
# changing parent. A popout hung from a widget a drag set down would keep the
# position read mid-drag. Reading `open` makes it read again on each open.
OLD = "    anchorWatcher.transform  // reactive dependency\n"
NEW = "    const _ = [open, anchorWatcher.transform]  // reactive dependencies\n"

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("anchor screen position: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): anchor screen pos" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: anchor position rereads when the panel opens")
print("anchor position: done")
