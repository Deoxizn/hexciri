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
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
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


REPLACEMENTS = [
    ("default/hypr/bindings/regions/global.lua",
     "-- Hexciri: Super+Shift+S is web search in v1 (hexciri-web-search), not Google Maps.",
     "-- Hexciri: Super+Shift+S is unbound now (web search is !bangs in the menu and dock search), not Google Maps.",
     "global.lua Super+Shift+S comment"),
    ("default/hypr/bindings/regions/cn.lua",
     "-- Hexciri: Super+Shift+S is web search in v1 (hexciri-web-search), not Amap.",
     "-- Hexciri: Super+Shift+S is unbound now (web search is !bangs in the menu and dock search), not Amap.",
     "cn.lua Super+Shift+S comment"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("region comment patch: %d file edits applied" % len(changed))
