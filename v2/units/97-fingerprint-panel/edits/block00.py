import sys

root = sys.argv[1]
SETUP_REL = "bin/hexciri-setup-security-fingerprint"
try:
    with open(root + "/" + SETUP_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (setup summon)" % SETUP_REL)
    sys.exit(0)

OLD = "set -e\n\n\n\n# A property of fprintd's default reader"
NEW = """set -e

# On the desktop the setup is the full-screen fingerprint panel, which does
# all of this in the background behind one authorization prompt. --terminal,
# or a session whose shell doesn't answer (SSH, a console), runs it right here.
# The menu and the first-run invitation start this with no terminal, so with
# the panel unavailable (its plugin disabled, say) it opens one for itself.
if [[ ${1:-} != "--terminal" ]]; then
  if [[ $(hexciri-shell shell summon hexciri.fingerprint 2>/dev/null) == "ok" ]]; then
    exit 0
  elif [[ ! -t 0 ]]; then
    exec hexciri-launch-floating-terminal-with-presentation "hexciri-setup-security-fingerprint --terminal"
  fi
fi

# A property of fprintd's default reader"""
if "hexciri-shell shell summon hexciri.fingerprint" in s:
    print("setup: panel summon already present, skipping")
elif s.count(OLD) != 1:
    print("ERROR: setup summon anchor not found exactly once in %s (count %d)" % (SETUP_REL, s.count(OLD)), file=sys.stderr)
    sys.exit(1)
else:
    s = s.replace(OLD, NEW, 1)
    with open(root + "/" + SETUP_REL, "w") as f:
        f.write(s)
    print("patched: setup summons the fingerprint panel on the desktop")
