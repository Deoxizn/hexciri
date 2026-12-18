import sys

root = sys.argv[1]
fp = root + "/shell/services/BrightnessKeys.qml"

# Upstream #23629: a failed or crashed backlight write leaves nothing honest
# to show, so the key OSD is skipped.
OLD = """  Process {
    id: setProc
    onExited: root.showOsd()
  }
"""
NEW = """  Process {
    id: setProc
    onExited: function(exitCode, exitStatus) {
      // A failed or crashed backlight write leaves nothing honest to show.
      if (exitCode === 0 && exitStatus === 0) root.showOsd()
    }
  }
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("brightness keys OSD guard: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): brightness keys" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: brightness keys skip the OSD on failure")
print("brightness keys: done")
