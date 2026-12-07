import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/apps/hexciri-shell.lua"

# hunk 1 (eb3bc1d86): hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-
OLD_0 = r"""-- animations. Overlays open as soon as their scale is ready, without a
-- compositor fade or slide. Panels keep their own QML opacity transition
-- for normal open/close, and skip it for panel handoff.
hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-apps)$" }, no_anim = true, animation = "none" })

-- A boot intro hands the desktop between OWE's video layer and the shell's
-- background layer. The media fades itself, so a compositor fade on either
"""

NEW_0 = r"""-- animations. Overlays open as soon as their scale is ready, without a
-- compositor fade or slide. Panels keep their own QML opacity transition
-- for normal open/close, and skip it for panel handoff.
hl.layer_rule({ match = { namespace = "^(hexciri-menu|hexciri-image-selector|hexciri-emojis|hexciri-clipboard|hexciri-keyboard-panel|hexciri-osd|hexciri-reminders|hexciri-network-qr|hexciri-dock|hexciri-dock-preview|hexciri-dock-apps)$" }, no_anim = true, animation = "none" })

-- A boot intro hands the desktop between OWE's video layer and the shell's
-- background layer. The media fades itself, so a compositor fade on either
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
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


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'hexciri-dock-preview'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-shell.lua dock-preview namespace")
else:
    print("default/hypr/apps/hexciri-shell.lua already present, skipping")
