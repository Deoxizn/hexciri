import sys

root = sys.argv[1]
fp = root + "/shell/plugins/services/battery/Service.qml"

# Upstream #20879: a failed charge-limit write was retried in a tight loop by
# the exit handler; a successful one refreshes the shell itself.
OLD = """  Process {
    id: chargeLimitProcess
    onExited: root.refreshChargeLimit()
  }
"""
NEW = """  // No exit handler: a successful hexciri-battery-limit refreshes the shell
  // itself, and re-checking after a failed one would retry it in a tight loop.
  Process { id: chargeLimitProcess }
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("charge-limit process: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): charge-limit process" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: no retry loop after a failed charge-limit write")
print("charge-limit process: done")
