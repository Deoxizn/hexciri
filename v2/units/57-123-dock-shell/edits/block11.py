import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/dock/DockModel.js"

# hunk 1 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): var position = String(value || "").trim().toLowerCase()
OLD_0 = r"""function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

function isVertical(position) {
"""

NEW_0 = r"""function normalizePosition(value) {
  var position = String(value || "").trim().toLowerCase()
  return POSITIONS.indexOf(position) >= 0 ? position : "bottom"
}

// When the dock is out: always, until the workspace has a window, only while
// the pointer is at its edge, or never. A config from before this setting said
// autohide instead, which hid it always.
var VISIBILITIES = ["always", "first-app", "hidden", "off"]

function normalizeVisibility(value, autohide) {
  var visibility = String(value || "").trim().toLowerCase()
  if (VISIBILITIES.indexOf(visibility) >= 0) return visibility
  return autohide === true ? "hidden" : "first-app"
}

// The screen edge a point is closest to, for the dock dragged by its apps
// button. The bar's edge is left out: the dock would sit on top of the bar.
function nearestEdge(x, y, width, height, excluded) {
  var distances = { left: x, right: width - x, top: y, bottom: height - y }
  var best = ""
  for (var i = 0; i < POSITIONS.length; i++) {
    var edge = POSITIONS[i]
    if (edge === excluded) continue
    if (!best || distances[edge] < distances[best]) best = edge
  }
  return best
}

function isVertical(position) {
"""

# hunk 2 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j]
OLD_1 = r"""    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// The launcher's Terminal and Browser open the default terminal and browser,
"""

NEW_1 = r"""    if (list[j].runInTerminal && program.slice(program.lastIndexOf("/") + 1) === command) return list[j].id
  }
  return ""
}

// A web app's window is named after the address it opened at, and its launcher
// names only the window the app starts at. One opened further into the app,
// such as HEY's compose window from an email link or a Zoom meeting, is no
// entry's class, so the entry whose own window is on the same host claims it.
// Entries are { id, startupClass }.
function webAppEntryId(appId, entries) {
  var id = String(appId || "")
  var end = id.indexOf("__")
  if (id.indexOf("chrome-") !== 0 || end <= "chrome-".length) return ""
  var host = id.slice(0, end + 2)
  var list = entries || []
  for (var i = 0; i < list.length; i++) {
    if (String(list[i].startupClass || "").indexOf(host) === 0) return list[i].id
  }
  return ""
}

// Icon names to try for a dock slot in order, matching the titlebars plugin:
// the claiming entry's icon if it has one, else the window's app id, and for
// unclaimed Hexciri windows (org.hexciri.<name> or Hexciri) the suffix and
// then Hexciri's own icon.
function iconCandidates(entryIcon, key) {
  var icon = String(entryIcon || "").trim()
  if (icon) return [icon]
  var id = String(key || "").trim()
  if (!id) return []
  var names = [id]
  if (id.indexOf("org.hexciri.") === 0) {
    var suffix = id.slice("org.hexciri.".length)
    if (suffix && suffix !== "hexciri") names.push(suffix)
    names.push("hexciri")
  } else if (id.toLowerCase() === "hexciri" && id !== "hexciri") {
    names.push("hexciri")
  }
  return names
}

// The launcher's Terminal and Browser open the default terminal and browser,
"""

# hunk 3 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): if (!placed[items[k].key]) result.push(items[k])
OLD_2 = r"""    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// The order with key moved to index, counted once key has left its old slot.
"""

NEW_2 = r"""    if (!placed[items[k].key]) result.push(items[k])
  }
  return result
}

// Whether the session order still shows the pins in the order they are saved
// in. Pins set from outside the dock, such as a reset to the defaults, can
// disagree with it.
function orderKeepsPins(order, pins) {
  var items = (pins || []).map(function(key) { return { key: key } })
  var shown = orderItems(items, order)
  for (var i = 0; i < shown.length; i++) {
    if (shown[i].key !== pins[i]) return false
  }
  return true
}

// The order with key moved to index, counted once key has left its old slot.
"""

# hunk 4 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): module.exports = {
OLD_3 = r"""if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    isVertical: isVertical,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
"""

NEW_3 = r"""if (typeof module !== "undefined") {
  module.exports = {
    normalizePosition: normalizePosition,
    normalizeVisibility: normalizeVisibility,
    isVertical: isVertical,
    nearestEdge: nearestEdge,
    normalizeId: normalizeId,
    pinnedIds: pinnedIds,
    isDockWindow: isDockWindow,
"""

# hunk 5 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): isDockWindow: isDockWindow,
OLD_4 = r"""    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
"""

NEW_4 = r"""    isDockWindow: isDockWindow,
    isMinimizedWorkspace: isMinimizedWorkspace,
    claimingEntryId: claimingEntryId,
    webAppEntryId: webAppEntryId,
    iconCandidates: iconCandidates,
    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
"""

# hunk 6 (eb3bc1d86, 4212df48a, aaf366af0, 5dcc3c493, f0f1d7294, 6436f4ee5): standInKey: standInKey,
OLD_5 = r"""    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
"""

NEW_5 = r"""    standInKey: standInKey,
    buildItems: buildItems,
    orderItems: orderItems,
    orderKeepsPins: orderKeepsPins,
    orderWithKeyAt: orderWithKeyAt,
    dropIndex: dropIndex,
    pinsInOrder: pinsInOrder,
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5)]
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
    _m = 'function normalizeVisibility(value, autohide) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'function orderKeepsPins(order, pins) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = 'function iconCandidates(entryIcon, key) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: DockModel.js normalizeVisibility/iconCandidates/orderKeepsPins")
else:
    print("shell/plugins/dock/DockModel.js already present, skipping")
