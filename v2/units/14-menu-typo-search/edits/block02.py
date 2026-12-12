import sys

# Upstream #22733 (2026-12-11, approved by Devi): Menu.qml side.
# Plugin menu files are merged between shipped rows and the user file,
# watched for edits, and re-listed on every open. Declared providers resolve
# through providerFor(). No visual change.
root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"

PLUGIN_BLOCK = r'''  // Rows enabled plugins ship through a `menuEntries` entry point (a JSONC
  // file in the same format as the user's extension file), merged between
  // the shipped menu and the user's file. The shell hands every menu,
  // clones included, the same { id, path, dir } list; it is checked on every
  // open and at startup, so a plugin enabled or disabled since shows up (or
  // goes) on the next open.
  property var pluginMenuSources: []
  property var pluginMenuTexts: ({})
  property var pluginMenuWarned: ({})

  function refreshPluginMenuSources() {
    var sources = root.shell && typeof root.shell.menuEntrySources === "function"
      ? root.shell.menuEntrySources() : []
    if (JSON.stringify(sources) === JSON.stringify(root.pluginMenuSources)) return
    var texts = ({})
    for (var i = 0; i < sources.length; i++)
      if (root.pluginMenuTexts[sources[i].id] !== undefined) texts[sources[i].id] = root.pluginMenuTexts[sources[i].id]
    root.pluginMenuTexts = texts
    root.pluginMenuSources = sources
    root.rebuildItemsFromSources()
  }

  function setPluginMenuText(id, text) {
    if (root.pluginMenuTexts[id] === text) return
    var texts = ({})
    for (var key in root.pluginMenuTexts) texts[key] = root.pluginMenuTexts[key]
    texts[id] = text
    root.pluginMenuTexts = texts
    root.rebuildItemsFromSources()
  }

  function pluginMenuItems(shippedItems) {
    var sources = []
    for (var i = 0; i < root.pluginMenuSources.length; i++) {
      var source = root.pluginMenuSources[i]
      var text = root.pluginMenuTexts[source.id]
      if (text) sources.push({ id: source.id, dir: source.dir, text: text })
    }
    if (sources.length === 0) return []
    var shipped = ({})
    for (var j = 0; j < shippedItems.length; j++) shipped[shippedItems[j].id] = true
    // Routes already taken: every shipped id and alias, and the user's aliases
    // (a user id is how the user overrides a plugin row, so it stays free).
    var userAliases = root.userMenuItems.map(function(row) { return { aliases: row.aliases } })
    var result = MenuModel.pluginMenuRows(sources, shipped, MenuModel.routesOf(shippedItems.concat(userAliases)))
    for (var k = 0; k < result.skipped.length; k++) {
      var skip = result.skipped[k]
      var warnKey = skip.plugin + ":" + skip.id
      if (root.pluginMenuWarned[warnKey]) continue
      // A fresh map: a write into one a QML var holds can be lost.
      var warned = ({})
      for (var w in root.pluginMenuWarned) warned[w] = true
      warned[warnKey] = true
      root.pluginMenuWarned = warned
      console.warn("Menu: plugin " + skip.plugin + " cannot replace the existing menu entry " + skip.id)
    }
    return result.rows
  }

'''

PAIRS = [
    ('''  function open(payloadJson) {
    var payload = ({})
''',
     '''  function open(payloadJson) {
    root.refreshPluginMenuSources()
    var payload = ({})
'''),
    ('''  property var defaultMenuItems: []
  property var userMenuItems: []
''',
     '''  property var defaultMenuItems: []
  property var userMenuItems: []
''' + PLUGIN_BLOCK),
    ('''    var mergedMenu = MenuModel.mergeMenuSources(translatedDefaults, root.userMenuItems, rootCatalog && rootCatalog.label)
''',
     '''    var mergedMenu = MenuModel.mergeMenuSources(translatedDefaults, root.userMenuItems, rootCatalog && rootCatalog.label, root.pluginMenuItems(translatedDefaults))
'''),
    ('''  function slugify(value) {
    return MenuModel.slugify(value)
  }
''',
     '''  function slugify(value) {
    return MenuModel.slugify(value)
  }

  // The spec behind a provider key: a shell provider by name, or one a menu
  // file declared in place ("@<entry id>", see MenuModel.normalizeProviderSpec).
  function providerFor(key) {
    key = String(key || "")
    if (key.charAt(0) !== "@") return root.providers[key] || null
    var entry = root.item(key.slice(1))
    var spec = entry && entry.providerSpec
    if (!spec) return null
    return {
      script: spec.command,
      icon: spec.icon,
      volatile: spec.volatile,
      actionFor: function(value) { return spec.action + " " + Util.shellQuote(value) }
    }
  }
'''),
    ('''    var spec = root.providers[entry.provider]
''',
     '''    var spec = root.providerFor(entry.provider)
'''),
    ('''    var spec = root.providers[providerKey]
''',
     '''    var spec = root.providerFor(providerKey)
'''),
    ('''    var spec = entry && entry.provider ? root.providers[entry.provider] : null
''',
     '''    var spec = entry && entry.provider ? root.providerFor(entry.provider) : null
'''),
    ('''  // The language choice and its catalog are watched the same way, so
''',
     '''  // Each plugin's menu file, watched like the two above. blockLoading makes
  // text() answer at creation, so a row a plugin just shipped is there for
  // the open (or summon) that found the plugin.
  Instantiator {
    model: root.pluginMenuSources

    delegate: FileView {
      required property var modelData
      path: modelData.path
      blockLoading: true
      watchChanges: true
      printErrors: false
      Component.onCompleted: root.setPluginMenuText(modelData.id, text())
      onLoaded: root.setPluginMenuText(modelData.id, text())
      onLoadFailed: root.setPluginMenuText(modelData.id, "")
      onFileChanged: reload()
    }
  }

  Component.onCompleted: root.refreshPluginMenuSources()

  // The language choice and its catalog are watched the same way, so
'''),
]

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("ERROR: %s not in fork output" % fp, file=sys.stderr)
    sys.exit(1)

changed = 0
for old, new in PAIRS:
    if new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: Menu.qml anchor occurs %d times, want exactly 1: %r"
              % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: Menu.qml plugin menu sources + declared providers (%d edits)" % changed)
else:
    print("Menu.qml plugin menu sources: already present, skipping")

for marker in ("function refreshPluginMenuSources()", "function providerFor(key)",
               "model: root.pluginMenuSources", "root.pluginMenuItems(translatedDefaults)"):
    if s.count(marker) != 1:
        print("ERROR: Menu.qml marker %r occurs %d times after edit, want 1"
              % (marker, s.count(marker)), file=sys.stderr)
        sys.exit(1)
