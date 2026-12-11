import sys

# Upstream #22169 (2026-12-11): keep the fallback bar alive after a custom bar
# fails. An unrelated shell.json change used to clear failedBarId and retry the
# broken bar, and a Loader active-change could null shell.bar out from under the
# fallback. failedBarId now clears only when a plugin reload actually finishes.
# Unit 83 already owns the bar-loader/deferral code in shell.qml.
root = sys.argv[1]
fp = root + "/shell/shell.qml"

PAIRS = [
    ("""  onShellConfigChanged: {
    if (failedBarId !== "") failedBarId = ""
    pluginRegistry.registryRevision++
""",
     """  onShellConfigChanged: {
    pluginRegistry.registryRevision++
"""),
    ("""    onActiveChanged: if (!active) shell.bar = null
""",
     """    onActiveChanged: if (!active && shell.bar !== defaultBarLoader.item) shell.bar = null
"""),
    ("""    onStatusChanged: {
      if (status === Loader.Error) {
        console.warn("bar option " + shell.activeBarId + " failed to load, falling back to " + shell.defaultBarId)
        shell.failedBarId = shell.activeBarId
      }
    }
""",
     """    onStatusChanged: {
      if (status === Loader.Error) {
        var failedId = shell.activeBarId
        console.warn("bar option " + failedId + " failed to load, falling back to " + shell.defaultBarId)
        Qt.callLater(function() {
          if (pluginBarLoader.status === Loader.Error && shell.activeBarId === failedId)
            shell.failedBarId = failedId
        })
      }
    }
"""),
    ("""    function onScanFinished() {
      if (shell.pluginReloadPending) {
        shell.pluginReloadPending = false
        shell.pluginReloading = false
        shell.pluginRescanPending = false
        Qt.callLater(shell.reloadPlugins)
        return
      }
      var wasReloading = shell.pluginReloading
      shell.pluginReloading = false
""",
     """    function onScanFinished() {
      if (shell.pluginReloadPending) {
        shell.pluginReloadPending = false
        shell.pluginReloading = false
        if (shell.failedBarId !== "") shell.failedBarId = ""
        shell.pluginRescanPending = false
        Qt.callLater(shell.reloadPlugins)
        return
      }
      var wasReloading = shell.pluginReloading
      shell.pluginReloading = false
      if (wasReloading && shell.failedBarId !== "") shell.failedBarId = ""
"""),
]

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, fallback bar fix skipped" % fp)
    sys.exit(0)

changed = 0
for old, new in PAIRS:
    if new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: shell.qml fallback-bar anchor occurs %d times, want exactly 1: %r"
              % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: shell.qml keeps the fallback bar after a custom-bar failure (%d edits)" % changed)
else:
    print("shell.qml fallback bar: already present, skipping")

for marker in ("onActiveChanged: if (!active && shell.bar !== defaultBarLoader.item) shell.bar = null",
               "if (wasReloading && shell.failedBarId !== \"\") shell.failedBarId = \"\""):
    if s.count(marker) < 1:
        print("ERROR: shell.qml marker %r missing after edit" % marker, file=sys.stderr)
        sys.exit(1)
