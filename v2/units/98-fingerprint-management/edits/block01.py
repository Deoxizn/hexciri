import sys

root = sys.argv[1]
ENROLL_REL = "bin/hexciri-setup-security-fingerprint-enroll"
try:
    with open(root + "/" + ENROLL_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (enroll enable-lock)" % ENROLL_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


applied = 0
old_args = "# omarchy:args=status | enroll <finger> | demo <finger> | demo-fail <finger>\n"
new_args = "# omarchy:args=status | enable-lock | enroll <finger> | demo <finger> | demo-fail <finger>\n"
if new_args in s:
    print("enroll: enable-lock arg already declared, skipping")
elif s.count(old_args) != 1:
    _die("enroll args anchor occurs %d times, want exactly 1" % s.count(old_args))
else:
    s = s.replace(old_args, new_args, 1)
    applied += 1
old_status = '  emit "ready"\n}'
new_status = '  [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] && emit "configured"\n  emit "ready"\n}'
if 'emit "configured"' in s:
    print("enroll: status already reports configured, skipping")
elif s.count(old_status) != 1:
    _die("enroll status anchor occurs %d times, want exactly 1" % s.count(old_status))
else:
    s = s.replace(old_status, new_status, 1)
    applied += 1
# enable-lock: called after a match when an existing enrollment needs the
# lock PAM service. Upstream calls /usr/bin/omarchy-apply-lock; Hexciri
# bins live in /usr/share/hexciri/bin, so call it by its placed path.
old_mode = 'finger=${2:-}\n\nif [[ $mode == "status" ]]; then'
new_mode = """finger=${2:-}

# Called after a match when an existing enrollment needs the lock PAM service.
if [[ $mode == "enable-lock" && $# == 1 ]]; then
  (( EUID == 0 )) && [[ ${PKEXEC_UID:-} =~ ^[0-9]+$ ]] || fail not-root
  export HEXCIRI_PATH=/usr/share/hexciri
  export PATH=/usr/share/hexciri/bin:/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/bin:/sbin
  cd / || fail secure
  "$HEXCIRI_PATH/bin/hexciri-apply-lock" && [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] || fail secure
  exit 0
fi

if [[ $mode == "status" ]]; then"""
if '"$HEXCIRI_PATH/bin/hexciri-apply-lock" && [[ -f /etc/pam.d/hexciri-lock-fingerprint ]]' in s:
    print("enroll: enable-lock already present, skipping")
elif s.count(old_mode) != 1:
    _die("enroll mode anchor occurs %d times, want exactly 1" % s.count(old_mode))
else:
    s = s.replace(old_mode, new_mode, 1)
    applied += 1
if applied:
    with open(root + "/" + ENROLL_REL, "w") as f:
        f.write(s)
    print("patched: enroll enable-lock + configured status")
