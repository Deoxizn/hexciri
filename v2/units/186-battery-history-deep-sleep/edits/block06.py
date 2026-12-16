import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-battery-status"

# Upstream #22218: UPower's enabled flag stays "yes" when the driver refused
# the threshold UPower wrote, so prefer the kernel's sysfs end threshold.
OLD = """    if [[ $upower_threshold_enabled == "yes" ]] || { [[ -n $threshold_end ]] && (( threshold_end < 100 )); }; then
"""
NEW = """    # UPower's flag only counts without a sysfs threshold: it stays "yes" when
    # the driver refused the values UPower wrote and sysfs is still at 100%.
    if [[ -z $sysfs_threshold_end && $upower_threshold_enabled == "yes" ]] || { [[ -n $threshold_end ]] && (( threshold_end < 100 )); }; then
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("battery status trusts the kernel threshold: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): battery limit state" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: battery status trusts the kernel threshold over UPower's flag")
print("battery status: done")
