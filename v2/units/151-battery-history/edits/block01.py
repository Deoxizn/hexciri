import sys

root = sys.argv[1]
fp = root + "/shell/plugins/services/battery/Service.qml"

# Upstream #23309: a machine with no battery still polled UPower every 30s.
# The history timer only runs when a display device is present.
OLD = """  Timer {
    interval: 30000
    running: true
    repeat: true
    triggeredOnStart: true
"""
NEW = """  Timer {
    interval: 30000
    running: !!(UPower.displayDevice && UPower.displayDevice.isPresent)
    repeat: true
    triggeredOnStart: true
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("battery poll only with a battery: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): battery poll" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: battery history timer runs only when a battery is present")
print("battery poll: done")
