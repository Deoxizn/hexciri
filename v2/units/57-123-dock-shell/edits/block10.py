import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/Dock.qml"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): // An app dock: pinned apps, running apps, and a grid of every app. A floating
OLD_0 = r"""import qs.Commons
import "DockModel.js" as DockModel

// An app dock that shows on floating workspaces. A floating workspace has no
// tiles to hand the apps out, so the dock gives back a place to find them:
// pinned apps, running apps, and a grid of every app.
Item {
  id: root
"""

NEW_0 = r"""import qs.Commons
import "DockModel.js" as DockModel

// An app dock: pinned apps, running apps, and a grid of every app. A floating
// workspace has no tiles to hand the apps out, so the dock is a place to find
// them there. Tiled workspaces get it too, unless turned off. It stays out
// on an empty workspace and hides once there is a window, and it is where
// minimized windows wait.
Item {
  id: root
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock 
OLD_1 = r"""  readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock ? shell.defaultsConfig.dock : ({})
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property bool autohide: dockConfig.autohide === true

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
"""

NEW_1 = r"""  readonly property var defaultDockConfig: shell && shell.defaultsConfig && shell.defaultsConfig.dock ? shell.defaultsConfig.dock : ({})
  readonly property string position: DockModel.normalizePosition(dockConfig.position)
  readonly property bool vertical: DockModel.isVertical(position)
  readonly property string visibility: DockModel.normalizeVisibility(dockConfig.visibility, dockConfig.autohide)
  // Auto unless set to glassy or none, or turned on or off as the
  // backdrop it used to be.
  readonly property string background: dockConfig.background || (dockConfig.backdrop === false ? "none" : dockConfig.backdrop === true ? "glassy" : "auto")
  // Hyprland blurs behind the dock only while its toggle follows a dock that is
  // turned on and may show its shelf, so whatever wrote shell.json, the shell
  // brings it along, from its first start onwards.
  readonly property bool blurred: background !== "none" && visibility !== "off"
  onBlurredChanged: Util.execDetached("hexciri-dock sync-glass")

  // A dock being dragged by its apps button: the screen it is on, the edge it
  // would land on, and its size, for the outline that previews the move.
  property var moveScreen: null
  property string moveEdge: ""
  property real moveLength: 0
  property real moveThickness: 0

  // The dock's order for the session, as desktop ids, set when the user moves
  // an app: a drag moves it, and keeping it in the dock puts it at the end. An
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): property var order: []
OLD_2 = r"""  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  property var pendingPins: null
  onDockConfigChanged: pendingPins = null

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
"""

NEW_2 = r"""  property var order: []

  // A reorder shows at once rather than when the saved config comes back.
  // Pins saved from outside the dock in another order, such as a reset to the
  // defaults, take over from the session's order.
  property var pendingPins: null
  onDockConfigChanged: {
    if (!pendingPins && !DockModel.orderKeepsPins(order, DockModel.pinnedIds(dockConfig, defaultDockConfig))) order = []
    pendingPins = null
  }

  // Entries that can claim a terminal app's window: those run in a terminal,
  // and those that hand the terminal an app id of their own.
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): return out
OLD_3 = r"""    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
"""

NEW_3 = r"""    return out
  }

  // Entries that name a web app's window, which can claim that app's other
  // windows.
  readonly property var webAppEntries: {
    var values = DesktopEntries.applications.values
    var out = []
    for (var i = 0; i < values.length; i++) {
      var entry = values[i]
      if (String(entry.startupClass || "").indexOf("chrome-") === 0)
        out.push({ id: entry.id, startupClass: entry.startupClass })
    }
    return out
  }

  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): function entryForAppId(appId) {
OLD_4 = r"""  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries)
    return id ? DesktopEntries.byId(id) : null
  }
"""

NEW_4 = r"""  function entryForAppId(appId) {
    var entry = DesktopEntries.heuristicLookup(appId)
    if (entry) return entry
    var id = DockModel.claimingEntryId(appId, root.terminalEntries) || DockModel.webAppEntryId(appId, root.webAppEntries)
    return id ? DesktopEntries.byId(id) : null
  }
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): var toplevels = Hyprland.toplevels.values
OLD_5 = r"""    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId || toplevel.parent) continue
      var entry = root.entryForAppId(toplevel.appId)
      var workspace = toplevels[i].workspace
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
"""

NEW_5 = r"""    var toplevels = Hyprland.toplevels.values
    for (var i = 0; i < toplevels.length; i++) {
      var toplevel = toplevels[i].wayland
      if (!toplevel || !toplevel.appId) continue
      var workspace = toplevels[i].workspace
      var minimized = !!workspace && DockModel.isMinimizedWorkspace(workspace.name)
      // A dialog belongs to its parent's window and has no place of its own,
      // unless it is minimized: the dock is then the only way back to it.
      if (toplevel.parent && !minimized) continue
      var entry = root.entryForAppId(toplevel.appId)
      windows.push({
        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
"""

# hunk 7 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
OLD_6 = r"""        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: !!workspace && DockModel.isMinimizedWorkspace(workspace.name),
        address: toplevels[i].address,
        toplevel: toplevel
      })
"""

NEW_6 = r"""        key: entry ? DockModel.standInKey(entry.id, entry.categories, pinned) : toplevel.appId,
        hasEntry: !!entry && !entry.noDisplay,
        workspaceId: workspace ? workspace.id : -1,
        minimized: minimized,
        address: toplevels[i].address,
        toplevel: toplevel
      })
"""

# hunk 8 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): function iconFor(item) {
OLD_7 = r"""
  function iconFor(item) {
    var entry = entryFor(item)
    var icon = entry && entry.icon ? entry.icon : (item ? item.key : "")
    return root.appLibrary ? root.appLibrary.iconSource(icon) : Quickshell.iconPath(icon, true)
  }

  function launch(item) {
"""

NEW_7 = r"""
  function iconFor(item) {
    var entry = entryFor(item)
    var candidates = DockModel.iconCandidates(entry ? entry.icon : "", item ? item.key : "")
    if (root.appLibrary) return root.appLibrary.iconSource(candidates)
    for (var i = 0; i < candidates.length; i++) {
      var themed = Quickshell.iconPath(candidates[i], true)
      if (themed.length > 0) return themed
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  function launch(item) {
"""

# hunk 9 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): }
OLD_8 = r"""  }

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the clicked dock's workspace.
  function bringForward(window) {
    if (!window) return
    var address = String(window.address || "").trim()
"""

NEW_8 = r"""  }

  // A window the dock brings forward lands on top of the others, focused; a
  // minimized one first comes back to the workspace in front of the user.
  function bringForward(window) {
    if (!window) return
    var address = String(window.address || "").trim()
"""

# hunk 10 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): Component.onCompleted: {
OLD_9 = r"""  Component.onCompleted: {
    refresh()
    syncItemModel()
  }

  Process {
"""

NEW_9 = r"""  Component.onCompleted: {
    refresh()
    syncItemModel()
    Util.execDetached("hexciri-dock sync-glass")
  }

  Process {
"""

# hunk 11 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, e3c73b38f, f0f1d7294, 6436f4ee5, e7f1cf6b8, bf59c5123, 8210b67b7, 5742de23c): }
OLD_10 = r"""    }
  }

  AppGrid {
    id: appGrid
    appLibrary: root.appLibrary
"""

NEW_10 = r"""    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      DockMovePreview {
        required property var modelData

        screen: modelData
        showOn: modelData
        dock: root
      }
    }
  }

  AppGrid {
    id: appGrid
    appLibrary: root.appLibrary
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10)]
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
    _m = '  readonly property string visibility: DockModel.normalizeVisibility(dockConfig.visibility, dockConfig.autohide)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  readonly property string background: dockConfig.background || (dockConfig.backdrop === false ? "none" : dockConfig.backdrop === true ? "glassy" : "auto")'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  onBlurredChanged: Util.execDetached("hexciri-dock sync-glass")'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: Dock.qml visibility/background/move/webapps")
else:
    print("shell/plugins/dock/Dock.qml already present, skipping")
