import sys

# Upstream #10205 (2026-12-11): closing the lid must not suspend during a
# package transaction. This is Hexciri's own updater sleep inhibitor
# (bin/hexciri-update-stay-awake), not the upstream file by name, so the
# equivalent lid-switch lock is added to the existing systemd-inhibit call.
# LidSwitchIgnoreInhibited defaults to yes, so logind only honours the
# low-level handle-lid-switch lock; sleep:idle alone is ignored on lid close.
root = sys.argv[1]
fp = root + "/bin/hexciri-update-stay-awake"

OLD = "    /usr/bin/systemd-inhibit --what=sleep:idle --who=hexciri-update\n"
NEW = "    /usr/bin/systemd-inhibit --what=sleep:idle:handle-lid-switch --who=hexciri-update\n"

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, lid-switch inhibitor not added" % fp)
    sys.exit(0)

if NEW in s:
    print("update stay-awake lid switch: already present, skipping")
elif s.count(OLD) == 1:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: update sleep inhibitor also blocks the lid switch")
else:
    print("ERROR: stay-awake systemd-inhibit anchor occurs %d times, want exactly 1" % s.count(OLD), file=sys.stderr)
    sys.exit(1)
