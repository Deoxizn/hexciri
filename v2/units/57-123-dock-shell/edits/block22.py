import sys

# Upstream #13104 (2026-12-11): an emptied shell.json is a truncated write, not
# a fresh install. Refuse to seed it from the defaults and clobber the user's
# file. A missing file is still a legitimate reset.
root = sys.argv[1]
fp = root + "/bin/hexciri-shell-config"

OLD = """commit() {
  local program="$1" target
  shift
  mkdir -p "$(dirname "$CONFIG_FILE")"
"""
NEW = """commit() {
  local program="$1" target
  shift
  [[ ! -e $CONFIG_FILE || -s $CONFIG_FILE ]] || fail "shell.json is empty; refusing to overwrite it with defaults"
  mkdir -p "$(dirname "$CONFIG_FILE")"
"""

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, empty shell.json guard not added" % fp)
    sys.exit(0)

if NEW in s:
    print("shell-config empty-file guard: already present, skipping")
elif s.count(OLD) == 1:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: hexciri-shell-config refuses to overwrite an empty shell.json")
else:
    print("ERROR: commit() anchor occurs %d times, want exactly 1" % s.count(OLD), file=sys.stderr)
    sys.exit(1)
