import sys

# Upstream #22689 (2026-12-11): keep plugin widget components alive across bar
# switches. Components are parented to the shell, so tearing down a bar Loader
# tree cannot destroy a component the replacement bar still needs; a component
# is destroyed only once nothing references it. Units 24/58/59 already rewrite
# these functions, so this block runs last (unit 59) against their final code,
# re-derived for the pinned fork (no _pendingWidgetRegistrations there).
root = sys.argv[1]
fp = root + "/shell/shell.qml"

PAIRS = [
    # Unplaced widget: destroy through the one helper (no pending-registration
    # map in this fork version).
    ("""        if (existing) {

          if (existing.component && typeof existing.component.destroy === "function")

            existing.component.destroy()

          shell.setPluginWidgetComponent(registryKey, null)

        }
""",
     """        if (existing) {

          shell.destroyPluginWidgetComponent(existing)

          shell.setPluginWidgetComponent(registryKey, null)

        }
"""),
    # Drop track of components and destroy them only after the map is swapped.
    ("""    var nextWidgets = null
    for (var i = 0; i < trackedIds.length; i++) {
      var id = trackedIds[i]
      if (seen[id]) continue
      if (shell.barWidgetRegistry.has(id)) shell.barWidgetRegistry.unregister(id)
      if (pluginWidgetComponents[id] !== undefined) {
        if (!nextWidgets) {
          nextWidgets = ({})
          for (var k in pluginWidgetComponents) nextWidgets[k] = pluginWidgetComponents[k]
        }
        delete nextWidgets[id]
      }
    }
    if (nextWidgets) pluginWidgetComponents = nextWidgets
""",
     """    var nextWidgets = null
    var dropped = null
    for (var i = 0; i < trackedIds.length; i++) {
      var id = trackedIds[i]
      if (seen[id]) continue
      if (shell.barWidgetRegistry.has(id)) shell.barWidgetRegistry.unregister(id)
      if (pluginWidgetComponents[id] !== undefined) {
        if (!dropped) dropped = []
        dropped.push(pluginWidgetComponents[id])
        if (!nextWidgets) {
          nextWidgets = ({})
          for (var k in pluginWidgetComponents) nextWidgets[k] = pluginWidgetComponents[k]
        }
        delete nextWidgets[id]
      }
    }
    if (nextWidgets) pluginWidgetComponents = nextWidgets
    if (dropped) {
      for (var d = 0; d < dropped.length; d++) shell.destroyPluginWidgetComponent(dropped[d])
    }
"""),
    ("""  function unloadPluginWidgets() {
    var registered = shell.barWidgetRegistry.widgets || ({})
    var ids = Object.keys(pluginWidgetComponents)
""",
     """  function unloadPluginWidgets() {
    var dropped = pluginWidgetComponents
    var registered = shell.barWidgetRegistry.widgets || ({})
    var ids = Object.keys(dropped)
"""),
    ("""    for (var i = 0; i < ids.length; i++) shell.barWidgetRegistry.unregister(ids[i])
    pluginWidgetComponents = ({})
  }
""",
     """    for (var i = 0; i < ids.length; i++) shell.barWidgetRegistry.unregister(ids[i])
    pluginWidgetComponents = ({})
    for (var key in dropped) shell.destroyPluginWidgetComponent(dropped[key])
  }
"""),
    # One helper for every teardown, including a token's previous component.
    ("""  function setPluginWidgetComponent(registryKey, entry) {
""",
     """  function destroyPluginWidgetComponent(entry) {
    var component = entry ? (entry.component || (entry.previous ? entry.previous.component : null)) : null
    if (component && typeof component.destroy === "function")
      component.destroy()
  }

  function setPluginWidgetComponent(registryKey, entry) {
"""),
    ("""    var token = { url: url, component: null }
    setPluginWidgetComponent(registryKey, token)

    var comp = Qt.createComponent(url, Component.Asynchronous)
""",
     """    var existing = pluginWidgetComponents[registryKey]
    var previous = existing && !existing.component ? existing.previous : existing
    var token = { url: url, component: null, previous: previous }
    setPluginWidgetComponent(registryKey, token)

    // Parented to the shell so tearing down a bar Loader tree does not destroy
    // shared widget components needed by the replacement bar.
    var comp = Qt.createComponent(url, Component.Asynchronous, shell)
"""),
    ("""      if (pluginWidgetComponents[registryKey] !== token || !stillWidget || shell.pluginReloading) {
        if (pluginWidgetComponents[registryKey] === token) shell.setPluginWidgetComponent(registryKey, null)
        comp.destroy()
        return
      }
      if (comp.status === Component.Ready) {
        shell.barWidgetRegistry.register(registryKey, comp, meta)
        shell.setPluginWidgetComponent(registryKey, { url: url, component: comp })
      } else if (comp.status === Component.Error) {
        console.warn("Plugin widget " + registryKey + " failed: " + comp.errorString())
        // Drop the claim so a later rescan can retry.
        shell.setPluginWidgetComponent(registryKey, null)
""",
     """      if (pluginWidgetComponents[registryKey] !== token || !stillWidget || shell.pluginReloading) {
        if (pluginWidgetComponents[registryKey] === token) {
          shell.setPluginWidgetComponent(registryKey, null)
          shell.destroyPluginWidgetComponent(previous)
        }
        comp.destroy()
        return
      }
      if (comp.status === Component.Ready) {
        shell.barWidgetRegistry.register(registryKey, comp, meta)
        shell.setPluginWidgetComponent(registryKey, { url: url, component: comp })
        shell.destroyPluginWidgetComponent(previous)
      } else if (comp.status === Component.Error) {
        console.warn("Plugin widget " + registryKey + " failed: " + comp.errorString())
        // Keep any prior working component; otherwise drop the claim so a later rescan can retry.
        shell.setPluginWidgetComponent(registryKey, previous && previous.component ? previous : null)
"""),
]

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: shell/shell.qml not in fork output, widget reuse fix skipped")
    sys.exit(0)

changed = 0
for old, new in PAIRS:
    if new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: shell.qml widget-reuse anchor occurs %d times, want exactly 1: %r"
              % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: shell.qml keeps shared plugin widget components alive (%d edits)" % changed)
else:
    print("shell.qml widget reuse: already present, skipping")

for marker in ("function destroyPluginWidgetComponent(entry)",
               "Qt.createComponent(url, Component.Asynchronous, shell)",
               "var previous = existing && !existing.component ? existing.previous : existing"):
    if s.count(marker) != 1:
        print("ERROR: shell.qml marker %r occurs %d times after edit, want 1"
              % (marker, s.count(marker)), file=sys.stderr)
        sys.exit(1)
