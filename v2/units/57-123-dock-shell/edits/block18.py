import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/toggles/dock-glassy.lua"

CONTENT = r"""-- The dock's shelf: the shell draws it see-through, and Hyprland blurs what
-- is behind it.
require("default.hypr.glass")()

hl.layer_rule({
  match = { namespace = "^hexciri-dock$" },
  blur = true,
  ignore_alpha = 0.3,
})
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == CONTENT:
        print("default/hypr/toggles/dock-glassy.lua already present, skipping")
        sys.exit(0)
    _die("default/hypr/toggles/dock-glassy.lua exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: default/hypr/toggles/dock-glassy.lua created (9 lines)")
