import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]

# Upstream PR #21719 (35f3e12f2), UPDATE HALF ONLY: the two wkd-sync
# wait/timeout strings. update.repairingKeyring is deliberately NOT added:
# it belongs to the keyring half (stray pubring.kbx repair), which is out
# of scope because unit 08 wholly rewrites bin/hexciri-update-keyring
# with no Hexciri signing key.


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".pause-wkd.188.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


_cli = fork + "/default/i18n/en/cli.json"
_old = r"""  "update.signingKeys": "Update signing keys",
"""
_new = r"""  "update.signingKeys": "Update signing keys",
  "update.waitingKeyringSync": "Waiting for %1 to finish before updating...",
  "update.keyringSyncTimeout": "%1 is still running; retry once it finishes.",
"""
try:
    with open(_cli, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % _cli)

if _new in raw:
    if raw.count(_new) != 1:
        _die("%s: new block occurs %d times, want exactly 1" % (_cli, raw.count(_new)))
    print("default/i18n/en/cli.json wkd-sync strings: already present, skipping")
else:
    if raw.count(_old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (_cli, raw.count(_old)))
    out = raw.replace(_old, _new, 1)
    _atomic_write(_cli, out)
    print("patched: default/i18n/en/cli.json wkd-sync strings")

try:
    json.loads(open(_cli, encoding="utf-8").read())
except Exception as e:
    _die("%s does not parse after the wkd-sync edit: %s" % (_cli, e))
