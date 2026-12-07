import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".default-browser-bangs.176.", suffix=".tmp")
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


# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # AppGrid.qml openBang(): xdg-open exists on stock Omarchy and
    # Hexciri alike and respects the system default browser, where
    # hexciri-launch-browser is a Hexciri-only name (stock Omarchy has
    # omarchy-launch-browser instead). The menu side makes the same
    # one-line change in Deoxizn/nyxiri-menu Menu.qml.
    ("shell/plugins/dock/AppGrid.qml",
     "    Util.execArgv([\"hexciri-launch-browser\", b.url])\n",
     "    Util.execArgv([\"xdg-open\", b.url])\n",
     "AppGrid openBang uses xdg-open"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        if s.count(new) != 1:
            _die("%s: new line occurs %d times, want exactly 1 (%s)" % (rel, s.count(new), label))
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("dock AppGrid patch: %d file edits applied" % len(changed))
