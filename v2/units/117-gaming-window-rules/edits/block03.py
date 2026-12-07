import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/workspace-modes.lua"

# Matches #20552's post-image for this hunk. Upstream at 8b52200e reads
# "% CASCADE_SLOTS" here, from 02aa81bf4 (#20795, not in this cluster),
# so the port keeps the pinned "% 5".
OLD_CLAIM = """local function claim_opened(window)
  for _, tag in ipairs(window.tags or {}) do
    if tag == OPENED_TAG or tag == OPENED_TAG .. "*" then
      set_claimed(window, true)
      -- The next window the rule opens steps on from this one.
      cascade = (cascade + 1) % 5
      sync_open_rules()
      return
    end
  end
end
"""

NEW_CLAIM = """local function claim_opened(window)
  if o.has_tag(window, OPENED_TAG) then
    set_claimed(window, true)
    -- The next window the rule opens steps on from this one.
    cascade = (cascade + 1) % 5
    sync_open_rules()
  end
end
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".workspace-modes.117.", suffix=".tmp")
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

if NEW_CLAIM in raw:
    if raw.count(NEW_CLAIM) != 1:
        _die("new claim_opened occurs more than once, live file drifted")
    if OLD_CLAIM in raw:
        _die("both old and new claim_opened present, live file drifted")
    print("workspace-modes.lua already present, skipping")
    sys.exit(0)

if OLD_CLAIM not in raw:
    _die("pinned claim_opened block not found, live file drifted")
if raw.count(OLD_CLAIM) != 1:
    _die("pinned claim_opened block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_CLAIM, NEW_CLAIM, 1))
print("patched: claim_opened uses o.has_tag in workspace-modes.lua")
