import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# Anchor is the RENAMED text: the fork-shell rename map rewrites "Omarchy"
# to "Hexciri" before patches run, so the live file says Hexciri's here.
TAIL_ANCHOR = """-- Opt a window in to Hexciri's standard active/inactive transparency. The tag
-- lets Appearance > Windows > Window Opacity turn these windows opaque or glassy.
function o.transparent_window(match, opacity)
  o.window(match, { opacity = opacity or "0.985 0.96", tag = "+transparent-window" })
end
"""

HAS_TAG = """
-- Dynamic tags carry their name; rule-applied tags carry a trailing "*".
function o.has_tag(window, name)
  for _, tag in ipairs(window.tags or {}) do
    if tag == name or tag == name .. "*" then
      return true
    end
  end
  return false
end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".helpers.117.", suffix=".tmp")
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


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if "function o.has_tag(window, name)" in raw:
    if raw.count("function o.has_tag(window, name)") != 1:
        _die("o.has_tag occurs more than once, live file drifted")
    if not raw.endswith(TAIL_ANCHOR + HAS_TAG):
        _die("o.has_tag present but not appended after transparent_window, live file drifted")
    print("helpers.lua already present, skipping")
    sys.exit(0)

if not raw.endswith(TAIL_ANCHOR):
    _die("helpers.lua does not end with the transparent_window block, live file drifted")

_atomic_write(target, raw + HAS_TAG)
print("patched: o.has_tag appended to helpers.lua")
