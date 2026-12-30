import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-monitor-watch"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '''    close_fds
    flock -w 1 9 || exit 0
'''
new1 = '''    close_fds
    flock -n 8 || exit 0
    flock 9 || exit 0
    exec 8>&-

'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "flock -n 8 || exit 0" not in s:
        sys.exit("ERROR: monitor-watch flock anchor not found")

old2 = '''  ) 9>"$MODELESS_LOCK" &
'''
new2 = '''  ) 8>"$MODELESS_LOCK.wait" 9>"$MODELESS_LOCK" &
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if '8>"$MODELESS_LOCK.wait"' not in s:
        sys.exit("ERROR: monitor-watch lock file anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: monitor-watch preserves late events (#24868)")
