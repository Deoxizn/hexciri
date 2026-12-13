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


# Upstream #23035: on a non-English desktop the translated Keywords replace the
# original ones, so an English keyword stops finding the app (German Pinta has
# "malen", "paint" should still find it). desktop-entries.sh keeps the base
# GenericName/Keywords when a translation may replace them, AppLibrary carries
# them per desktop id, AppSearch adds them to the match haystack, and Menu
# passes them as search terms. Display names stay localized.

edit("shell/services/AppSearch.js",
     """function termMatches(entry, term) {
  if (!term) return true

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)
  var haystack = entrySearchText(entry)

  if (name.indexOf(term) >= 0) return true
""",
     """function termMatches(entry, term, haystack) {
  if (!term) return true
  // The typo pass still calls with two arguments: keep its old behaviour.
  if (haystack === undefined) haystack = entrySearchText(entry)

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)

  if (name.indexOf(term) >= 0) return true
""",
     "AppSearch.termMatches takes the extended haystack")

edit("shell/services/AppSearch.js",
     """function allTermsMatch(entry, query) {
  var terms = foldSearchText(query).trim().split(/\\s+/)
  for (var i = 0; i < terms.length; i++) {
    if (terms[i] && !termMatches(entry, terms[i])) return false
""",
     """function allTermsMatch(entry, query, haystack) {
  var terms = foldSearchText(query).trim().split(/\\s+/)
  for (var i = 0; i < terms.length; i++) {
    if (terms[i] && !termMatches(entry, terms[i], haystack)) return false
""",
     "AppSearch.allTermsMatch forwards the haystack")

edit("shell/services/AppSearch.js",
     """function fuzzyScore(entry, query) {
  var q = foldSearchText(query).trim()
  if (!q) return 0
  if (!allTermsMatch(entry, q)) return -1

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)
  var haystack = entrySearchText(entry)
""",
     """function fuzzyScore(entry, query, baseTerms) {
  var q = foldSearchText(query).trim()
  if (!q) return 0
  var haystack = entrySearchText(entry)
  if (baseTerms) haystack += " " + foldSearchText(baseTerms)
  if (!allTermsMatch(entry, q, haystack)) return -1

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)
""",
     "AppSearch.fuzzyScore matches base terms too")

edit("shell/services/AppSearch.js",
     """function sortedEntries(values, query, hiddenCallback) {
""",
     """function sortedEntries(values, query, hiddenCallback, baseTerms) {
""",
     "AppSearch.sortedEntries takes base terms")

edit("shell/services/AppSearch.js",
     """    var score = fuzzyScore(entry, q)
    if (score < 0) continue
    rows.push({ entry: entry, score: score, key: entrySortKey(entry), name: name.toLowerCase() })
""",
     """    var terms = baseTerms && baseTerms[entry.id]
    if (typeof terms !== "string") terms = ""
    var score = fuzzyScore(entry, q, terms)
    if (score < 0) continue
    rows.push({ entry: entry, score: score, key: entrySortKey(entry), name: name.toLowerCase(), baseTerms: terms })
""",
     "AppSearch rows carry their base terms")

edit("shell/services/AppLibrary.qml",
     """  property var desktopHiddenEntryIds: ({})
""",
     """  property var desktopHiddenEntryIds: ({})
  // Desktop id -> original GenericName/Keywords a translation may replace.
  property var baseSearchTerms: ({})
""",
     "AppLibrary holds the base search terms")

edit("shell/services/AppLibrary.qml",
     """    return AppSearch.sortedEntries(values, query, function(entry) { return root.isHiddenEntry(entry) })
""",
     """    return AppSearch.sortedEntries(values, query, function(entry) { return root.isHiddenEntry(entry) }, root.baseSearchTerms)
""",
     "AppLibrary passes base terms to AppSearch")

edit("shell/services/AppLibrary.qml",
     """    var hidden = ({})
    var dockClicks = ({})
""",
     """    var hidden = ({})
    var dockClicks = ({})
    var terms = Object.create(null)
""",
     "AppLibrary scan collects search terms")

edit("shell/services/AppLibrary.qml",
     """      else if (fields[0] === "dock-click") dockClicks[id] = fields[1]
""",
     """      else if (fields[0] === "dock-click") dockClicks[id] = fields[1]
      else if (fields[0] === "search") terms[id] = fields[1]
""",
     "AppLibrary scan reads the search lines")

edit("shell/services/AppLibrary.qml",
     """    root.desktopHiddenEntryIds = hidden
    root.dockClickModes = dockClicks
""",
     """    root.desktopHiddenEntryIds = hidden
    root.dockClickModes = dockClicks
    root.baseSearchTerms = terms
""",
     "AppLibrary publishes the base search terms")

print("app search base terms: %d edits applied" % changed)
