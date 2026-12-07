import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-window-tile"

# #20778's version, renamed: the 8b52200e file carries a later commit's Tiny
# notification-id guard, which is not in this cluster. The "# omarchy:"
# marker lines stay: the rename map has no omarchy: rule, and the sibling
# hexciri-hyprland-window-minimize keeps them too.
TILE_SH = r'''#!/bin/bash

# omarchy:summary=Tile a floating window
# omarchy:args=[window-address]

# The active window when given no address. This is what the titlebar's tile
# button runs. A dispatch that fails tiled nothing, so it says nothing either.
if [[ -n ${1:-} ]]; then
  hyprctl dispatch "hl.dsp.window.float({ action = \"off\", window = \"address:$1\" })" >/dev/null || exit 1
else
  hyprctl dispatch 'hl.dsp.window.float({ action = "off" })' >/dev/null || exit 1
fi

# A tiled window has no titlebar, so no button to float it again with. The
# first time says which key does, and never again.
HINTED="${XDG_STATE_HOME:-$HOME/.local/state}/hexciri/window-tile-hinted"

if [[ ! -e $HINTED ]] && hexciri-notification-send -g 󱂬 "$(hexciri-i18n window.tiled)" "$(hexciri-i18n window.tiledHint)" >/dev/null; then
  mkdir -p "$(dirname "$HINTED")" && touch "$HINTED"
fi
'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".window-tile.118.", suffix=".tmp")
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
    if existing == TILE_SH:
        if stat.S_IMODE(os.stat(target).st_mode) != 0o755:
            os.chmod(target, 0o755)
            print("patched: hexciri-hyprland-window-tile mode fixed to 0755")
            sys.exit(0)
        print("hexciri-hyprland-window-tile already present, skipping")
        sys.exit(0)
    _die("hexciri-hyprland-window-tile exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, TILE_SH, 0o755)
print("patched: hexciri-hyprland-window-tile created (%d lines)" % len(TILE_SH.splitlines()))
