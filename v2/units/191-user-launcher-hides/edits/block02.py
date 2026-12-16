import sys

root = sys.argv[1]
changed = 0


def edit(old, new, label):
    global changed
    fp = root + "/shell/services/AppSearch.js"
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


# Upstream #23409: two apps with the same name were indistinguishable. The
# second part of the label is the first metadata field that differs across the
# group (generic name, then comment), else the desktop id.
edit("""function keywordText(entry) {
""",
     """function duplicateLabelSuffix(entry, group) {
  for (var property of ["genericName", "comment"]) {
    var values = []
    var distinct = true
    for (var i = 0; i < group.length; i++) {
      var value = String(group[i] && group[i][property] || "").trim()
      var key = value.toLowerCase()
      if (!key || values.indexOf(key) !== -1) {
        distinct = false
        break
      }
      values.push(key)
    }
    if (distinct) return String(entry[property]).trim().replace(/\\s+app$/i, "")
  }
  return String((entry && entry.id) || "")
}

function keywordText(entry) {
""",
     "AppSearch: duplicate-label suffix helper")

edit("""function sortedEntries(values, query, hiddenCallback, baseTerms) {
  var q = String(query || "").trim()
  var rows = []

  for (var i = 0; i < values.length; i++) {
    var entry = values[i]
    if (!entry || entry.noDisplay) continue
    if (hiddenCallback && hiddenCallback(entry)) continue
    var name = entryName(entry)
    if (!name) continue
    var terms = baseTerms && baseTerms[entry.id]
    if (typeof terms !== "string") terms = ""
    var score = fuzzyScore(entry, q, terms)
    if (score < 0) continue
    rows.push({ entry: entry, score: score, key: entrySortKey(entry), name: name.toLowerCase(), baseTerms: terms })
  }
""",
     """function sortedEntries(values, query, hiddenCallback, baseTerms) {
  var q = String(query || "").trim()
  var rows = []
  var groups = Object.create(null)

  for (var i = 0; i < values.length; i++) {
    var entry = values[i]
    if (!entry || entry.noDisplay) continue
    if (hiddenCallback && hiddenCallback(entry)) continue
    var name = entryName(entry)
    if (!name) continue
    var key = entrySortKey(entry)
    if (!groups[key]) groups[key] = []
    groups[key].push(entry)
    var terms = baseTerms && baseTerms[entry.id]
    if (typeof terms !== "string") terms = ""
    var score = fuzzyScore(entry, q, terms)
    if (score < 0) continue
    rows.push({
      entry: entry,
      score: score,
      key: key,
      name: name.toLowerCase(),
      label: name,
      baseTerms: terms
    })
  }

  for (var j = 0; j < rows.length; j++) {
    var group = groups[rows[j].key]
    if (group.length > 1) rows[j].label += " (" + duplicateLabelSuffix(rows[j].entry, group) + ")"
  }
""",
     "AppSearch: duplicate names get a distinguishing suffix")

edit("""    if (a.name < b.name) return -1
    if (a.name > b.name) return 1
    return 0
""",
     """    if (a.name < b.name) return -1
    if (a.name > b.name) return 1
    var aId = String((a.entry && a.entry.id) || "")
    var bId = String((b.entry && b.entry.id) || "")
    if (aId < bId) return -1
    if (aId > bId) return 1
    return 0
""",
     "AppSearch: stable desktop-id order for equal names")

print("duplicate app labels: %d edits applied" % changed)
