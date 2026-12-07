import sys

root = sys.argv[1]
REMOVE_REL = "bin/hexciri-remove-security-fingerprint"
try:
    with open(root + "/" + REMOVE_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (remove names)" % REMOVE_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


old = 'sudo rm -rf -- "/var/lib/fprint/$fingerprint_user"\n'
new = """sudo rm -rf -- "/var/lib/fprint/$fingerprint_user"

# A freshly enrolled print can reuse any of these slots. Remove the display
# names as their owner, including when this command came through sudo.
if (( EUID == 0 )); then
  sudo -H -u "#${SUDO_UID:-0}" -- /bin/sh -c 'exec /usr/bin/rm -f -- "${1:-$HOME/.local/share}/hexciri/fingerprint-names.sqlite3"' sh "${XDG_DATA_HOME:-}" ||
    echo "Could not remove the saved fingerprint names." >&2
else
  rm -f -- "${XDG_DATA_HOME:-$HOME/.local/share}/hexciri/fingerprint-names.sqlite3" ||
    echo "Could not remove the saved fingerprint names." >&2
fi
"""
if "fingerprint-names.sqlite3" in s:
    print("remove: saved names already removed, skipping")
elif s.count(old) != 1:
    _die("remove names anchor occurs %d times, want exactly 1" % s.count(old))
else:
    s = s.replace(old, new, 1)
    with open(root + "/" + REMOVE_REL, "w") as f:
        f.write(s)
    print("patched: remove drops the saved fingerprint names")
