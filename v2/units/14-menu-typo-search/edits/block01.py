import sys

# Upstream #22733 (2026-12-11, approved by Devi): plugin menu rows and
# menu-file-declared providers. Ported against the pinned fork's MenuModel.
# Plugin commands get BOTH $HEXCIRI_PLUGIN_DIR and $OMARCHY_PLUGIN_DIR
# exported, quoted, so upstream plugins and Hexciri-native ones both work.
root = sys.argv[1]
fp = root + "/shell/plugins/menu/MenuModel.js"

PLUGIN_FUNCTIONS = r'''// A provider declared in a menu file rather than in Menu.qml:
//   "provider": { "command": "...", "action": "...", "icon": "", "volatile": true }
// command prints one `label\tvalue\tcurrent` line per row, the same contract
// as the shell's own providers; picking a row runs action with the row's value
// appended as one quoted argument. null for anything else.
function normalizeProviderSpec(value) {
  if (!value || typeof value !== "object" || Array.isArray(value)) return null
  if (typeof value.command !== "string" || !value.command.trim()) return null
  if (typeof value.action !== "string" || !value.action.trim()) return null
  return {
    command: value.command,
    action: value.action,
    icon: typeof value.icon === "string" ? value.icon : "",
    volatile: value.volatile === true
  }
}

function shellQuote(value) {
  return "'" + String(value).replace(/'/g, "'\\''") + "'"
}

// A command from a plugin's menu file may name its own folder as
// $HEXCIRI_PLUGIN_DIR (Hexciri-native) or $OMARCHY_PLUGIN_DIR (upstream API).
// Export both, quoted, so either name resolves to this plugin's folder. The
// prefix is per command, so one plugin's folder never leaks into another's.
function withPluginDir(command, dir) {
  var text = String(command || "")
  if (!text) return command
  if (text.indexOf("HEXCIRI_PLUGIN_DIR") < 0 && text.indexOf("OMARCHY_PLUGIN_DIR") < 0) return command
  return "export HEXCIRI_PLUGIN_DIR=" + shellQuote(dir) + " OMARCHY_PLUGIN_DIR=" + shellQuote(dir) + "; " + command
}

// How resolveRoute compares a route: lower case, "_" read as "-".
function routeKey(value) {
  return String(value || "").toLowerCase().replace(/_/g, "-")
}

// Every route the given rows answer to, by id and by alias, as routeKeys.
// "go" and "menu" always mean the root menu.
function routesOf(rows) {
  var routes = ({ go: true, menu: true })
  var list = Array.isArray(rows) ? rows : []
  for (var i = 0; i < list.length; i++) {
    var row = list[i]
    if (!row) continue
    if (row.id) routes[routeKey(row.id)] = true
    var aliases = Array.isArray(row.aliases) ? row.aliases : []
    for (var j = 0; j < aliases.length; j++) routes[routeKey(aliases[j])] = true
  }
  return routes
}

// The rows enabled plugins ship in their `menuEntries` files, in the order
// given (plugin-id order). sources: [{ id, dir, text }]. A plugin adds rows
// anywhere in the tree, but never replaces one the menu ships (takenIds) or
// one an earlier plugin added, and never takes a route that already means
// something (takenRoutes: the shipped rows' ids and aliases and the user's
// aliases, from routesOf). Ids win over aliases in resolveRoute, so a
// plugin row named "toggle" would otherwise answer Super+Ctrl+O. Its rows
// claim no aliases either: routes stay Hexciri's and the user's, and a
// plugin row is routable by its id. Returns { rows, skipped }, skipped
// listing { plugin, id } for the caller to report.
function pluginMenuRows(sources, takenIds, takenRoutes) {
  var taken = ({})
  for (var t in (takenIds || {})) taken[t] = true
  taken.root = true
  var routes = ({})
  for (var r in (takenRoutes || {})) routes[r] = true
  var rows = []
  var skipped = []
  var list = Array.isArray(sources) ? sources : []
  for (var i = 0; i < list.length; i++) {
    var source = list[i]
    if (!source || !source.id) continue
    var parsed = readMenuJsonc(source.text) || []
    for (var j = 0; j < parsed.length; j++) {
      var row = parsed[j]
      if (taken[row.id] || routes[routeKey(row.id)]) { skipped.push({ plugin: source.id, id: row.id }); continue }
      taken[row.id] = true
      routes[routeKey(row.id)] = true
      row.aliases = []
      row.plugin = source.id
      row.action = withPluginDir(row.action, source.dir)
      row.when = withPluginDir(row.when, source.dir)
      row.checked = withPluginDir(row.checked, source.dir)
      row.disabled = withPluginDir(row.disabled, source.dir)
      if (row.providerSpec) {
        row.providerSpec.command = withPluginDir(row.providerSpec.command, source.dir)
        row.providerSpec.action = withPluginDir(row.providerSpec.action, source.dir)
      }
      rows.push(row)
    }
  }
  return { rows: rows, skipped: skipped }
}

'''

PAIRS = [
    # normalizeItem: keep a declared provider as a spec keyed by the entry id.
    ('''    provider: value.provider || "",
''',
     '''    // A provider is a shell-defined name ("fonts"), or a row source declared
    // in place (see normalizeProviderSpec), keyed by the entry's own id.
    provider: typeof value.provider === "string" ? value.provider : (normalizeProviderSpec(value.provider) ? "@" + id : ""),
    providerSpec: normalizeProviderSpec(value.provider),
'''),
    # The new pure helpers, before parseMenuJsonc.
    ('''function parseMenuJsonc(raw) {
''',
     PLUGIN_FUNCTIONS + '''function parseMenuJsonc(raw) {
'''),
    # Merge order: shipped, then plugin rows, then the user's file.
    ('''function mergeMenuSources(defaultItems, userItems, rootLabel) {
  var nextItems = ({})
  var nextOrder = []
  var sources = [defaultItems || [], userItems || []]

  for (var s = 0; s < sources.length; s++) {
    var src = sources[s]
    for (var i = 0; i < src.length; i++) {
      var entry = src[i]
      if (!entry || !entry.id) continue
      if (!nextItems[entry.id]) nextOrder.push(entry.id)
      var prior = nextItems[entry.id] || {}
      var merged = {}
      for (var k in prior) merged[k] = prior[k]
      for (var k2 in entry) merged[k2] = entry[k2]
      merged.id = entry.id
      nextItems[entry.id] = merged
    }
  }
''',
     '''// pluginItems (from pluginMenuRows) sit between the two: a plugin adds to
// the shipped menu, and the user's file can still change or replace its rows.
function mergeMenuSources(defaultItems, userItems, rootLabel, pluginItems) {
  var nextItems = ({})
  var nextOrder = []
  var sources = [defaultItems || [], pluginItems || [], userItems || []]

  for (var s = 0; s < sources.length; s++) {
    var src = sources[s]
    for (var i = 0; i < src.length; i++) {
      var entry = src[i]
      if (!entry || !entry.id) continue
      if (!nextItems[entry.id]) nextOrder.push(entry.id)
      var prior = nextItems[entry.id] || {}
      var merged = {}
      for (var k in prior) merged[k] = prior[k]
      for (var k2 in entry) {
        // A user retitle of a plugin row keeps the plugin's provider unless the
        // user declares one: normalized rows fill absent fields with defaults.
        if (prior.plugin && (k2 === "provider" || k2 === "providerSpec") && !entry[k2]) continue
        merged[k2] = entry[k2]
      }
      merged.id = entry.id
      nextItems[entry.id] = merged
    }
  }
'''),
    # Exports.
    ('''    normalizeItem: normalizeItem,
''',
     '''    normalizeItem: normalizeItem,
    normalizeProviderSpec: normalizeProviderSpec,
    withPluginDir: withPluginDir,
    pluginMenuRows: pluginMenuRows,
    routesOf: routesOf,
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
        print("ERROR: MenuModel anchor occurs %d times, want exactly 1: %r"
              % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: MenuModel plugin menu rows + declared providers (%d edits)" % changed)
else:
    print("MenuModel plugin menu rows: already present, skipping")

for marker in ("function pluginMenuRows(sources, takenIds, takenRoutes)",
               "function normalizeProviderSpec(value)",
               "HEXCIRI_PLUGIN_DIR="):
    if s.count(marker) < 1:
        print("ERROR: MenuModel marker %r missing after edit" % marker, file=sys.stderr)
        sys.exit(1)
