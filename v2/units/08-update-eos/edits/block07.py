import sys

# Upstream #22422 (2026-12-11): a failed update check is not "up to date".
# hexciri-update-available now exits 2 on a failed check (exit 1 stays the
# honest up-to-date), and the bar widget keeps its previous state on 2 instead
# of clearing the icon. Exit 0 and 1 keep their old meanings.
root = sys.argv[1]
fp = root + "/shell/plugins/bar/widgets/SystemUpdate.qml"

OLD = """    onExited: function(exitCode) {
      root.updateAvailable = exitCode === 0
"""
NEW = """    onExited: function(exitCode) {
      if (exitCode === 0) root.updateAvailable = true
      else if (exitCode === 1) root.updateAvailable = false
"""

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, update-check exit code not handled" % fp)
    sys.exit(0)

if NEW in s:
    print("SystemUpdate.qml exit-code handling: already present, skipping")
elif s.count(OLD) == 1:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: SystemUpdate.qml keeps its state on a failed check (exit 2)")
else:
    print("ERROR: SystemUpdate.qml onExited anchor occurs %d times, want exactly 1" % s.count(OLD), file=sys.stderr)
    sys.exit(1)
