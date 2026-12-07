import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-hyprland-workspace-layout-toggle"

# hunk 1 (eb3bc1d86): # omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating la
OLD_0 = r"""#!/bin/bash

# omarchy:summary=Cycle the current active workspace through the dwindle, scrolling, and floating layouts
# omarchy:args=[back]

# Layout changes replace one notification instead of stacking a new one for
# each press, so cycling through the layouts leaves a single, current one.
"""

NEW_0 = '#!/bin/bash\n\n# omarchy:summary=Cycle the current active workspace through the dwindle, floating, and scrolling layouts, or set one\n# omarchy:args=[back|dwindle|floating|scrolling]\n\n# Layout changes replace one notification instead of stacking a new one for\n# each press, so cycling through the layouts leaves a single, current one.\n'

# hunk 2 (eb3bc1d86): TARGET=${1:-next}
OLD_1 = r"""  fi
}

DIRECTION=${1:-next}
if [[ $DIRECTION != "next" && $DIRECTION != "back" ]]; then
  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back]" >&2
  exit 1
fi
"""

NEW_1 = '  fi\n}\n\nTARGET=${1:-next}\nif [[ ! $TARGET =~ ^(next|back|dwindle|floating|scrolling)$ ]]; then\n  echo "Usage: hexciri-hyprland-workspace-layout-toggle [back|dwindle|floating|scrolling]" >&2\n  exit 1\nfi\n'

# hunk 3 (eb3bc1d86): if [[ $TARGET == "back" ]]; then
OLD_2 = '\nCURRENT_MODE=$(hexciri-hyprland-workspace-layout-current)\n\nif [[ $DIRECTION == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    scrolling) NEW_MODE=floating ;;\n'

NEW_2 = '\nCURRENT_MODE=$(hexciri-hyprland-workspace-layout-current)\n\nif [[ $TARGET == "back" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    scrolling) NEW_MODE=floating ;;\n'

# hunk 4 (eb3bc1d86): floating) NEW_MODE=scrolling ;;
OLD_3 = '    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelse\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=scrolling ;;\n    floating) NEW_MODE=scrolling ;;\n'

NEW_3 = '    scrolling) NEW_MODE=floating ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelif [[ $TARGET == "next" ]]; then\n  case "$CURRENT_MODE" in\n    dwindle) NEW_MODE=floating ;;\n    floating) NEW_MODE=scrolling ;;\n'

# hunk 5 (eb3bc1d86): scrolling) NEW_MODE=floating ;;
OLD_4 = r"""    scrolling) NEW_MODE=floating ;;
    *) NEW_MODE=dwindle ;;
  esac
fi

APPLY="o.workspace_mode({ workspace = \"$ACTIVE_WORKSPACE\", mode = \"$NEW_MODE\" })"
"""

NEW_4 = '    floating) NEW_MODE=scrolling ;;\n    *) NEW_MODE=dwindle ;;\n  esac\nelse\n  NEW_MODE=$TARGET\nfi\n\n# A workspace asked for the layout it has is left alone.\nif [[ $NEW_MODE == "$CURRENT_MODE" ]]; then\n  exit 0\nfi\n\nAPPLY="o.workspace_mode({ workspace = \\"$ACTIVE_WORKSPACE\\", mode = \\"$NEW_MODE\\" })"\n'

# hunk 6 (eb3bc1d86): notify_layout "$UNSAVED_MESSAGE"
OLD_5 = r"""  notify_layout "$UNSAVED_MESSAGE"
fi

# The bar shows the focused workspace's layout, and the dock shows on floating ones.
if (( APPLIED )); then
  hexciri-shell -q hexciri.workspaces refresh
  hexciri-shell -q hexciri.dock refresh
"""

NEW_5 = r"""  notify_layout "$UNSAVED_MESSAGE"
fi

# The bar shows the focused workspace's layout, and the dock follows it.
if (( APPLIED )); then
  hexciri-shell -q hexciri.workspaces refresh
  hexciri-shell -q hexciri.dock refresh
"""

# hunk 7 (eb3bc1d86): hexciri-shell -q hexciri.dock refresh
OLD_6 = r"""  hexciri-shell -q hexciri.dock refresh
fi

# A workspace starting to float sets up its titlebars as the mode applies. The
# titlebar plugin itself is only loaded while the config loads, so the first
# floating workspace of a session still needs a reload to bring it in.
if (( APPLIED )) && [[ $NEW_MODE == "floating" ]] && ! hyprctl plugin list -j 2>/dev/null | jq -e 'any(.[]?; .name == "hyprbars")' >/dev/null 2>&1; then
  hexciri-restart-hyprctl
fi
"""

NEW_6 = r"""  hexciri-shell -q hexciri.dock refresh
fi

# The titlebar plugin is loaded while the config loads, so a session whose config
# predates that, or that could not load it then, needs a reload to bring it in.
if (( APPLIED )) && [[ $NEW_MODE == "floating" ]] && ! hyprctl plugin list -j 2>/dev/null | jq -e 'any(.[]?; .name == "hyprbars")' >/dev/null 2>&1; then
  hexciri-restart-hyprctl
fi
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6)]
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
    _m = '# omarchy:summary=Cycle the current active workspace through the dwindle, floating, and scrolling layouts, or set one'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '# A workspace asked for the layout it has is left alone.'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-hyprland-workspace-layout-toggle direct mode set")
else:
    print("bin/hexciri-hyprland-workspace-layout-toggle already present, skipping")
