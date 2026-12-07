import sys

root = sys.argv[1]
SETUP_REL = "bin/hexciri-setup-security-fingerprint"
try:
    with open(root + "/" + SETUP_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (setup --manage)" % SETUP_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


applied = 0
old_args = "# omarchy:args=[--terminal]\n"
new_args = "# omarchy:args=[--terminal | --manage]\n"
if new_args in s:
    print("setup: --manage arg already declared, skipping")
elif s.count(old_args) != 1:
    _die("setup args anchor occurs %d times, want exactly 1" % s.count(old_args))
else:
    s = s.replace(old_args, new_args, 1)
    applied += 1
old_branch = 'if [[ ${1:-} != "--terminal" ]]; then'
new_branch = """if [[ ${1:-} == "--manage" ]]; then
  exec hexciri-shell shell summon hexciri.fingerprint '{"manage":true}'
fi

if [[ ${1:-} != "--terminal" ]]; then"""
if "'{\"manage\":true}'" in s:
    print("setup: --manage branch already present, skipping")
elif s.count(old_branch) != 1:
    _die("setup --manage anchor occurs %d times, want exactly 1" % s.count(old_branch))
else:
    s = s.replace(old_branch, new_branch, 1)
    applied += 1
if applied:
    with open(root + "/" + SETUP_REL, "w") as f:
        f.write(s)
    print("patched: setup --manage opens the management view")
