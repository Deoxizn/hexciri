import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-bluetooth-power"

# Upstream #23638: a failed rfkill listing can still print some controllers.
# Never block from a partial list.
OLD = """  local -a ids=()
  local id device

  while read -r id device; do
    [[ $id =~ ^[0-9]+$ && $device == hci* ]] && ids+=("$id")
  done < <(LC_ALL=C rfkill --raw --noheadings --output ID,DEVICE list bluetooth 2>/dev/null)
"""
NEW = """  local -a ids=()
  local id device switches

  # A failed listing can still print some controllers. Never block from a partial list.
  switches=$(LC_ALL=C rfkill --raw --noheadings --output ID,DEVICE list bluetooth) || return 1
  while read -r id device; do
    [[ $id =~ ^[0-9]+$ && $device == hci* ]] && ids+=("$id")
  done <<<"$switches"
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("bluetooth rfkill listing: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): rfkill listing" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: bluetooth refuses to block from a failed rfkill listing")
print("bluetooth listing: done")
