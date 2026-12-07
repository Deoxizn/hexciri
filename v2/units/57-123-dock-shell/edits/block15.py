import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/shell.qml"

# hunk 1 (917d859e9): userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
OLD_0 = r"""    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
  }

  readonly property var barConfig: shellConfig && Util.isPlainObject(shellConfig.bar) ? shellConfig.bar : builtinShellConfig.bar
  onBarConfigChanged: {
    if (bar && "barConfig" in bar)
      bar.barConfig = shell.barConfigFor(shell.activeBarManifest)
"""

NEW_0 = r"""    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\n")
  }

  function effectiveBarConfig() {
    var config = shellConfig
    return config && Util.isPlainObject(config.bar) ? config.bar : builtinShellConfig.bar
  }

  readonly property var barConfig: effectiveBarConfig()
  onBarConfigChanged: {
    if (bar && "barConfig" in bar)
      bar.barConfig = shell.barConfigFor(shell.activeBarManifest)
"""

# hunk 2 (917d859e9): function syncPluginWidgets() {
OLD_1 = r"""
  function syncPluginWidgets() {
    var plugins = shell.pluginRegistry.installedPlugins
    var seen = ({})

    for (var pluginId in plugins) {
"""

NEW_1 = r"""
  function syncPluginWidgets() {
    var plugins = shell.pluginRegistry.installedPlugins
    // Config changes can trigger a sync before the barConfig binding refreshes.
    var placement = { bar: shell.effectiveBarConfig() }
    var seen = ({})

    for (var pluginId in plugins) {
"""

# hunk 3 (917d859e9): continue
OLD_2 = r"""        continue
      }

      var placed = shell.pluginRegistry.inBar(pluginId)

      if (!placed) {
"""

NEW_2 = r"""        continue
      }

      var placed = shell.pluginRegistry.findEntryLocation(placement, pluginId).kind === "bar"

      if (!placed) {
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2)]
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
    _m = '  function effectiveBarConfig() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '      var placed = shell.pluginRegistry.findEntryLocation(placement, pluginId).kind === "bar"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.qml effectiveBarConfig + findEntryLocation")
else:
    print("shell/shell.qml already present, skipping")
