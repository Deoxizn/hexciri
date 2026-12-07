import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hexciri/hexciri-menu.jsonc"

# hunk 1 (eb3bc1d86, aaf366af0, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): "appearance.branding.screensaver.text": {"icon":"","label":"Edit Text","action":"hexciri-branding-s
OLD_0 = '  "appearance.branding.screensaver.text": {"icon":"\uf044","label":"Edit Text","action":"hexciri-branding-screensaver text"},\n  "appearance.branding.screensaver.image": {"icon":"\uf03e","label":"Set From Image","action":"hexciri-branding-screensaver image"},\n  "appearance.branding.screensaver.default": {"icon":"\uf46a","label":"Restore Default","action":"hexciri-branding-screensaver reset"},\n  "appearance.dock": {"icon":"\U000f10a9","label":"Dock","when":"[[ $(hexciri-hyprland-workspace-layout-current) == \\"floating\\" ]]"},\n  "appearance.workspace-layout": {"icon":"\U000f10ac","label":"Workspace Layout","title":"Default Workspace Layout"},\n  "appearance.workspace-layout.dwindle": {"icon":"\U000f14fb","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"dwindle\\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},\n  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},\n  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},\n'

NEW_0 = '  "appearance.branding.screensaver.text": {"icon":"\uf044","label":"Edit Text","action":"hexciri-branding-screensaver text"},\n  "appearance.branding.screensaver.image": {"icon":"\uf03e","label":"Set From Image","action":"hexciri-branding-screensaver image"},\n  "appearance.branding.screensaver.default": {"icon":"\uf46a","label":"Restore Default","action":"hexciri-branding-screensaver reset"},\n  "appearance.dock": {"icon":"\U000f10a9","label":"Dock"},\n  "appearance.dock.visibility": {"icon":"\U000f0208","label":"Dock Visibility"},\n  "appearance.dock.visibility.always": {"icon":"\U000f0208","label":"Show Dock","checked":"[[ $(hexciri-dock visibility) == \\"always\\" ]]","action":"hexciri-dock visibility always"},\n  "appearance.dock.visibility.first-app": {"icon":"\U000f05af","label":"Hide Dock on App","checked":"[[ $(hexciri-dock visibility) == \\"first-app\\" ]]","action":"hexciri-dock visibility first-app"},\n  "appearance.dock.visibility.hidden": {"icon":"\U000f0209","label":"Hide Dock","checked":"[[ $(hexciri-dock visibility) == \\"hidden\\" ]]","action":"hexciri-dock visibility hidden"},\n  "appearance.dock.visibility.off": {"icon":"\U000f0156","label":"Disable Dock","checked":"[[ $(hexciri-dock visibility) == \\"off\\" ]]","action":"hexciri-dock visibility off"},\n  "appearance.dock.background": {"icon":"\U000f00b5","label":"Dock Background"},\n  "appearance.dock.background.auto": {"icon":"\U000f0068","label":"Auto Dock","checked":"[[ $(hexciri-dock background) == \\"auto\\" ]]","action":"hexciri-dock background auto"},\n  "appearance.dock.background.glassy": {"icon":"\U000f00b5","label":"Glassy Dock","checked":"[[ $(hexciri-dock background) == \\"glassy\\" ]]","action":"hexciri-dock background glassy"},\n  "appearance.dock.background.clear": {"icon":"\U000f0763","label":"Clear Dock","checked":"[[ $(hexciri-dock background) == \\"none\\" ]]","action":"hexciri-dock background none"},\n  "appearance.workspace-layout": {"icon":"\U000f10ac","label":"Workspace Layout","title":"Default Workspace Layout"},\n  "appearance.workspace-layout.dwindle": {"icon":"\U000f14fb","label":"Tiling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"dwindle\\" ]]","action":"hexciri-hyprland-workspace-layout-default dwindle"},\n  "appearance.workspace-layout.floating": {"icon":"\U000f0536","label":"Floating","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"floating\\" ]]","action":"hexciri-hyprland-workspace-layout-default floating"},\n  "appearance.workspace-layout.scrolling": {"icon":"\U000f0765","label":"Scrolling","checked":"[[ $(hexciri-hyprland-workspace-layout-default) == \\"scrolling\\" ]]","action":"hexciri-hyprland-workspace-layout-default scrolling"},\n'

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
