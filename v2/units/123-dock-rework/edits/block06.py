import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hexciri/hexciri-menu.jsonc"

# hunk 1 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-s
OLD_0 = r"""  "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-screensaver text"},
  "appearance.branding.screensaver.image": {"icon":"","label":"Set From Image","action":"hexciri-branding-screensaver image"},
  "appearance.branding.screensaver.default": {"icon":"","label":"Restore Default","action":"hexciri-branding-screensaver reset"},
  "appearance.dock": {"icon":"󱂩","label":"Dock","when":"[[ $(hexciri-hyprland-workspace-layout-current) == \"floating\" ]]"},
  "appearance.workspace-layout": {"icon":"󱂬","label":"Workspace Layout","title":"Default Workspace Layout"},
  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"dwindle\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},
  "appearance.workspace-layout.scrolling": {"icon":"󰝥","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"scrolling\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},
"""

NEW_0 = r"""  "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-screensaver text"},
  "appearance.branding.screensaver.image": {"icon":"","label":"Set From Image","action":"hexciri-branding-screensaver image"},
  "appearance.branding.screensaver.default": {"icon":"","label":"Restore Default","action":"hexciri-branding-screensaver reset"},
  "appearance.dock": {"icon":"󱂩","label":"Dock"},
  "appearance.dock.visibility": {"icon":"󰈈","label":"Dock Visibility"},
  "appearance.dock.visibility.always": {"icon":"󰈈","label":"Show Dock","checked":"[[ $(hexciri-dock visibility) == \"always\" ]]","action":"hexciri-dock visibility always"},
  "appearance.dock.visibility.first-app": {"icon":"󰖯","label":"Hide Dock on App","checked":"[[ $(hexciri-dock visibility) == \"first-app\" ]]","action":"hexciri-dock visibility first-app"},
  "appearance.dock.visibility.hidden": {"icon":"󰈉","label":"Hide Dock","checked":"[[ $(hexciri-dock visibility) == \"hidden\" ]]","action":"hexciri-dock visibility hidden"},
  "appearance.dock.visibility.off": {"icon":"󰅖","label":"Disable Dock","checked":"[[ $(hexciri-dock visibility) == \"off\" ]]","action":"hexciri-dock visibility off"},
  "appearance.dock.background": {"icon":"󰂵","label":"Dock Background"},
  "appearance.dock.background.auto": {"icon":"󰁨","label":"Auto Dock","checked":"[[ $(hexciri-dock background) == \"auto\" ]]","action":"hexciri-dock background auto"},
  "appearance.dock.background.glassy": {"icon":"󰂵","label":"Glassy Dock","checked":"[[ $(hexciri-dock background) == \"glassy\" ]]","action":"hexciri-dock background glassy"},
  "appearance.dock.background.clear": {"icon":"󰝣","label":"Clear Dock","checked":"[[ $(hexciri-dock background) == \"none\" ]]","action":"hexciri-dock background none"},
  "appearance.workspace-layout": {"icon":"󱂬","label":"Workspace Layout","title":"Default Workspace Layout"},
  "appearance.workspace-layout.dwindle": {"icon":"󱓻","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"dwindle\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},
  "appearance.workspace-layout.scrolling": {"icon":"󰝥","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \"scrolling\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},
"""

# hunk 2 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-f
OLD_1 = r"""  "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprsunset"},
  "setup.config.factory-reset.tmux": {"icon":"","label":"Tmux","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-tmux"},
  "setup.config.factory-reset.shell": {"icon":"󰍜","label":"Shell","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-shell"},
  "setup.config.factory-reset.all": {"icon":"","label":"All configs","action":"hexciri-launch-floating-terminal-with-presentation hexciri-reinstall-configs"},
  "setup.keyboard": {"icon":"","label":"Keyboard"},
  "setup.keyboard.keybindings": {"icon":"","label":"Keybindings","when":"[[ -f ~/.config/hypr/bindings.lua ]]","action":"hexciri-launch-editor \"$HOME/.config/hypr/bindings.lua\""},
"""

NEW_1 = r"""  "setup.config.factory-reset.hyprsunset": {"icon":"","label":"Hyprsunset","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-hyprsunset"},
  "setup.config.factory-reset.tmux": {"icon":"","label":"Tmux","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-tmux"},
  "setup.config.factory-reset.shell": {"icon":"󰍜","label":"Shell","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-shell"},
  "setup.config.factory-reset.dock": {"icon":"󱂩","label":"Dock","action":"hexciri-launch-floating-terminal-with-presentation hexciri-refresh-dock"},
  "setup.config.factory-reset.all": {"icon":"","label":"All configs","action":"hexciri-launch-floating-terminal-with-presentation hexciri-reinstall-configs"},
  "setup.keyboard": {"icon":"","label":"Keyboard"},
  "setup.keyboard.keybindings": {"icon":"","label":"Keybindings","when":"[[ -f ~/.config/hypr/bindings.lua ]]","action":"hexciri-launch-editor \"$HOME/.config/hypr/bindings.lua\""},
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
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
    _m = '"appearance.dock.visibility.always"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"setup.config.factory-reset.dock"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-menu.jsonc dock block + factory-reset.dock row")
else:
    print("default/hexciri/hexciri-menu.jsonc already present, skipping")
