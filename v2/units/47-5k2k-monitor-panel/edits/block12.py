import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-monitor-resolution"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '  monitor_name="$2"\n  shift 2\nfi\n\nif [[ -n ${monitor_name:-} ]]; then\n'
new1 = '  monitor_name="$2"\n  shift 2\nfi\n\nif [[ ${1:-} == "-h" || ${1:-} == "--help" ]]; then\n  usage\n  exit 0\nfi\n\nif [[ -n ${monitor_name:-} ]]; then\n'
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    sys.exit("ERROR: monitor-resolution add anchor not found")

old2 = 'if [[ $1 == "-h" || $1 == "--help" ]]; then\n  usage\n  exit 0\nfi\n\nif [[ ! $1 =~ ^([0-9]+x[0-9]+)(@([0-9]+([.][0-9]+)?))?$ ]]; then\n'
new2 = 'if [[ ! $1 =~ ^([0-9]+x[0-9]+)(@([0-9]+([.][0-9]+)?))?$ ]]; then\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    sys.exit("ERROR: monitor-resolution remove anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor-resolution help works without focused monitor (#25452)")
