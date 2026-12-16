import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #23451: a 4K display that defaulted to 30Hz offered no way to pick
# 60Hz, because the refresh row only appeared when a rate was above 60.
edit("shell/plugins/panels/monitor/Model.js",
     """var REFRESH_MIN = 59.5

function refreshOptions(availableModes, width, height) {
  if (!Array.isArray(availableModes)) return []

  var prefix = Number(width) + "x" + Number(height) + "@"
  var rates = {}
  for (var i = 0; i < availableModes.length; i++) {
    var mode = String(availableModes[i])
    if (mode.indexOf(prefix) !== 0) continue
    var rate = parseFloat(mode.slice(prefix.length))
    if (!(rate >= REFRESH_MIN)) continue
    var whole = Math.round(rate)
    if (!rates[whole] || rate > rates[whole]) rates[whole] = rate
  }

  var wholes = Object.keys(rates).map(Number).sort(function(a, b) { return a - b })
  if (wholes.length < 2 || wholes[wholes.length - 1] <= 60) return []
""",
     """var REFRESH_MIN = 59.5

function refreshOptions(availableModes, width, height, currentRefresh) {
  if (!Array.isArray(availableModes)) return []

  var prefix = Number(width) + "x" + Number(height) + "@"
  var rates = {}
  var subRates = {}
  for (var i = 0; i < availableModes.length; i++) {
    var mode = String(availableModes[i])
    if (mode.indexOf(prefix) !== 0) continue
    var rate = parseFloat(mode.slice(prefix.length))
    if (!isFinite(rate) || !(rate > 0)) continue
    var whole = Math.round(rate)
    var bucket = rate >= REFRESH_MIN ? rates : subRates
    if (!bucket[whole] || rate > bucket[whole]) bucket[whole] = rate
  }

  var current = Number(currentRefresh)
  var currentWhole = current > 0 && current < REFRESH_MIN ? Math.round(current) : 0
  if (currentWhole > 0 && subRates[currentWhole] && Object.keys(rates).length > 0) {
    rates[currentWhole] = subRates[currentWhole]
  }

  var wholes = Object.keys(rates).map(Number).sort(function(a, b) { return a - b })
  if (wholes.length < 2 && !(currentWhole > 0 && wholes.length > 0)) return []
""",
     "monitor model offers 60Hz beside an active sub-60Hz rate")

edit("shell/plugins/panels/monitor/Panel.qml",
     "        refreshes: Model.refreshOptions(display.availableModes, display.width, display.height),\n",
     "        refreshes: Model.refreshOptions(display.availableModes, display.width, display.height, display.refreshRate),\n",
     "monitor panel passes the active refresh rate")

print("refresh-rate offer: %d edits applied" % changed)
