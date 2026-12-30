import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# hunk 1 (eb3bc1d86): o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivald
OLD_0 = r"""
-- Chromium-based browsers. Rule classes match the whole name, so their web apps
-- (chrome-<host>_<path>-<profile>) aren't included.
o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-browser|[mM]icrosoft-edge|Vivaldi-stable|helium)"

-- Apps that draw their own header with a close button: those browsers and GNOME
-- apps with a header bar. Floating workspaces give them no titlebar. Web apps
-- keep theirs, having no tab strip to drag the window by.
--
-- Their maximize button stays off (GNOME's default button layout) and their
-- maximize requests stay suppressed: Hyprland reports every app as maximized and
-- takes any maximize request as a toggle, so Chrome's request to return to
-- "maximized" after leaving fullscreen would maximize a normal window.
"""

NEW_0 = r"""
-- Chromium-based browsers. Rule classes match the whole name, so their web apps
-- (chrome-<host>_<path>-<profile>) aren't included.
o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)"

-- Apps that draw their own header with a close button: those browsers and GNOME
-- apps with a header bar. Floating workspaces give them no titlebar, except a
-- browser set to use the system title bar, which then has no frame of its own.
-- Web apps keep theirs, having no tab strip to drag the window by.
--
-- Their maximize button stays off (GNOME's default button layout) and their
-- maximize requests stay suppressed: Hyprland reports every app as maximized and
-- takes any maximize request as a toggle, so Chrome's request to return to
-- "maximized" after leaving fullscreen would maximize a normal window.
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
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
    _m = 'o.chromium_browsers = "((google-)?[cC]hrom(e|ium)|[bB]rave-(browser|origin)|[mM]icrosoft-edge|Vivaldi-stable|helium)"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: helpers.lua brave-origin")
else:
    print("default/hypr/helpers.lua already present, skipping")
