import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/helpers.lua"

# Pinned comment: the fork pin predates #20557, so it has no ", except a
# browser set to use the system title bar..." clause. The new comment drops
# that clause too; only the fork's own reality is described.
OLD_SELF_FRAMED = """-- Apps that draw their own header with a close button: those browsers and GNOME
-- apps with a header bar. Floating workspaces give them no titlebar. Web apps
-- keep theirs, having no tab strip to drag the window by.
--
-- Their maximize button stays off (GNOME's default button layout) and their
-- maximize requests stay suppressed: Hyprland reports every app as maximized and
-- takes any maximize request as a toggle, so Chrome's request to return to
-- "maximized" after leaving fullscreen would maximize a normal window.
o.self_framed_apps = "(" .. o.chromium_browsers .. "|org\\\\.gnome\\\\.(DiskUtility|Papers))"
"""

NEW_SELF_FRAMED = """-- Apps that draw their own header with a close button: those browsers.
-- Floating workspaces give them no titlebar. Web apps keep theirs, having no
-- tab strip to drag the window by. GTK apps with a header bar are not here:
-- Hexciri's empty GTK button layout leaves them no close button, so they take
-- the titlebar like any other window.
--
-- Their maximize requests stay suppressed: Hyprland reports every app as
-- maximized and takes any maximize request as a toggle, so Chrome's request to
-- return to "maximized" after leaving fullscreen would maximize a normal window.
o.self_framed_apps = o.chromium_browsers
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".helpers.118.", suffix=".tmp")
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

if NEW_SELF_FRAMED in raw:
    if raw.count(NEW_SELF_FRAMED) != 1:
        _die("new self_framed_apps occurs more than once, live file drifted")
    if OLD_SELF_FRAMED in raw:
        _die("both old and new self_framed_apps present, live file drifted")
    print("helpers.lua already present, skipping")
    sys.exit(0)

if OLD_SELF_FRAMED not in raw:
    _die("pinned self_framed_apps block not found, live file drifted")
if raw.count(OLD_SELF_FRAMED) != 1:
    _die("pinned self_framed_apps block occurs more than once, want exactly 1")

_atomic_write(target, raw.replace(OLD_SELF_FRAMED, NEW_SELF_FRAMED, 1))
print("patched: self_framed_apps is Chromium browsers only in helpers.lua")
