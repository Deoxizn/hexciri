import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/envs.lua"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


ANCHOR = 'hl.env("XDG_SESSION_TYPE", "wayland")'
COMMENT = "-- Use LibreOffice's Qt6 VCL backend so it follows qtengine theming and starts ~25-30% faster than gtk3."
MARKER = 'hl.env("SAL_USE_VCLPLUGIN", "qt6")'
NEXT = "-- Allow better support for screen sharing (Google Meet, Discord, etc)."

try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if MARKER not in lines:
    print("envs: LibreOffice Qt6 backend already absent, skipping")
    sys.exit(0)
if lines.count(MARKER) != 1:
    _die("SAL_USE_VCLPLUGIN line occurs %d times, want exactly 1" % lines.count(MARKER))
i = lines.index(MARKER)
# The line before the env line must be the patch-70 comment, the line
# before that the blank after the anchor, the line after the env line
# a blank, and the one after that the screen-sharing comment. Anything
# else means the live file drifted; die loud instead of guessing.
if i < 2 or lines[i - 1] != COMMENT:
    _die("line before the SAL_USE_VCLPLUGIN line is not the patch 70 comment, live file drifted")
if lines[i - 2] != "":
    _die("line two above the SAL_USE_VCLPLUGIN line is not blank, live file drifted")
if i + 2 >= len(lines) or lines[i + 1] != "":
    _die("line after the SAL_USE_VCLPLUGIN line is not blank, live file drifted")
if lines[i + 2] != NEXT:
    _die("line two below the SAL_USE_VCLPLUGIN line is not the screen-sharing comment, live file drifted")
# Delete comment + env line + following blank (the 3 lines upstream #21208 removes).
del lines[i - 1:i + 2]
print("patched: LibreOffice Qt6 VCL backend removed from default/hypr/envs.lua")

# --- validation: the env line and its comment are gone, anchors intact.
if MARKER in lines:
    _die("SAL_USE_VCLPLUGIN line still present after edit")
if COMMENT in lines:
    _die("LibreOffice Qt6 comment still present after edit")
if lines.count(ANCHOR) != 1:
    _die("XDG_SESSION_TYPE anchor occurs %d times after edit" % lines.count(ANCHOR))
if lines.count(NEXT) != 1:
    _die("screen-sharing comment occurs %d times after edit" % lines.count(NEXT))
j = lines.index(ANCHOR)
if j + 2 >= len(lines) or lines[j + 1] != "" or lines[j + 2] != NEXT:
    _die("layout after the XDG_SESSION_TYPE anchor is not blank + screen-sharing comment after edit")
print("envs validates (%d lines)" % len(lines))

# Atomic write: temp file in the same directory + rename, mode preserved.
mode = stat.S_IMODE(os.stat(target).st_mode)
fd, tmp = tempfile.mkstemp(dir=os.path.dirname(target), prefix=".envs.lua.115.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")
    os.chmod(tmp, mode)
    os.replace(tmp, target)
except BaseException:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    raise
