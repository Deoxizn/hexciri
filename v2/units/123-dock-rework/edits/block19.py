import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/arcade/application-x-executable.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Application</title>
  <desc>A generic application window in pixels: a dark frame with a titlebar in the main color and buttons and mark in the highlight.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M60 88h308v28h-308zM396 88h28v28h-28z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M368 88h28v28h-28zM424 88h28v28h-28zM228 256h56v56h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 116h392v84h-392zM60 200h112v168h-112zM340 200h112v168h-112zM200 228h112v28h-112zM200 256h28v56h-28zM284 256h28v56h-28zM200 312h112v28h-112zM60 368h392v56h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v364h-28zM452 88h28v364h-28zM172 200h168v28h-168zM172 228h28v112h-28zM312 228h28v112h-28zM172 340h168v28h-168zM60 424h392v28h-392z"/>
</svg>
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
        print("icons/arcade/application-x-executable.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/arcade/application-x-executable.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/arcade/application-x-executable.svg.tpl created (10 lines)")
