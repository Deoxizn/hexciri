import sys

root = sys.argv[1]
changed = []

# The typo-search implementation, verbatim from the PR (and from the
# nyxiri-menu port, which carries the same code). Only searchScore's
# integration differs: the fork keeps its own scoring composite.
TYPO_FUNCTIONS = r"""// Folds case, strips optional combining diacritics (Latin/Greek/Cyrillic/
// Arabic/Hebrew) via NFD, and maps non-decomposing Latin letters so unaccented
// queries match localized labels without spending typo budget. NFD also
// decomposes Korean Hangul syllables into Jamo so single-jamo typos stay within
// one edit. Indic/Thai vowel signs are left intact because they are core vowels.
function foldSearchText(value) {
  var folded = String(value || "").toLowerCase()
  if (!/[^\x00-\x7f]/.test(folded)) return folded
  if (typeof folded.normalize === "function") folded = folded.normalize("NFD")
  return folded
    .replace(/[\u0300-\u036f\u0591-\u05bd\u05bf\u05c1\u05c2\u05c4\u05c5\u05c7\u0610-\u061a\u064b-\u065f\u0670]/g, "")
    .replace(/\u0131/g, "i")
    .replace(/\u0142/g, "l")
    .replace(/\u0111/g, "d")
    .replace(/\u00f8/g, "o")
    .replace(/\u00df/g, "ss")
    .replace(/\u00e6/g, "ae")
    .replace(/\u0153/g, "oe")
}

function toCodePoints(value) {
  var str = String(value || "")
  return /[\ud800-\udfff]/.test(str) ? Array.from(str) : str
}

// Collapses consecutive duplicate codepoints ("ffiles" -> "files").
function squeezeRepeats(value) {
  var chars = toCodePoints(value)
  if (chars.length <= 1) return String(value || "")
  var out = chars[0]
  for (var i = 1; i < chars.length; i++) {
    if (chars[i] !== chars[i - 1]) out += chars[i]
  }
  return out
}

// Skip edit distance for CJK ideograph/kana terms: 2-3 character words collide
// too easily at distance 1, while folded/squeezed matching still applies.
function hasCjkChars(value) {
  return /[\u3040-\u30ff\u3400-\u4dbf\u4e00-\u9fff]/.test(String(value || ""))
}

// A search that found nothing runs again forgiving typos: each term matches as
// typed, after diacritic/Hangul folding, after collapsing doubled letters, or
// within Damerau-Levenshtein budget of a name word prefix.
function matchesQueryWithTypos(entry, query, visible) {
  if (!entry || entry.id === "root" || !visible) return false
  var foldedName = foldSearchText(nameSearchText(entry))
  var foldedWords = foldedName.split(/\s+/)
  var foldedDesc = foldSearchText(entry.description || "")
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)
  for (var i = 0; i < terms.length; i++) {
    if (!terms[i]) continue
    if (matchesQuery(entry, terms[i], true)) continue
    if (termTypoDistance(terms[i], foldedName, foldedWords, foldedDesc) >= 0) continue
    return false
  }
  return true
}

function queryTypoScore(entry, query) {
  var foldedName = foldSearchText(nameSearchText(entry))
  var foldedWords = foldedName.split(/\s+/)
  var foldedDesc = foldSearchText(entry.description || "")
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)
  var worst = 0
  for (var i = 0; i < terms.length; i++) {
    if (!terms[i]) continue
    if (matchesQuery(entry, terms[i], true)) continue
    var dist = termTypoDistance(terms[i], foldedName, foldedWords, foldedDesc)
    if (dist < 0) return -1
    if (dist > worst) worst = dist
  }
  if (worst === 0) return 35
  if (worst === 0.5) return 45
  if (worst === 1) return 70
  return 80
}

// Returns 0 for diacritic-folded exact match, 0.5 for doubled-letter prefix
// match ("ffiles" -> "files"), 1..2 for Damerau-Levenshtein prefix distance,
// or -1 when out of budget. Uses length and character-overlap prefilters before
// running DP so worst-case queries stay fast on older CPUs.
function termTypoDistance(term, foldedName, foldedWords, foldedDesc) {
  var folded = foldSearchText(term)
  if (!folded) return -1
  if (foldedName.indexOf(folded) >= 0) return 0
  if (termInSearchWords(folded, foldedDesc)) return 0

  var squeezed = squeezeRepeats(folded)
  if (squeezed.length >= 3) {
    for (var s = 0; s < foldedWords.length; s++) {
      if (!foldedWords[s]) continue
      if (squeezeRepeats(foldedWords[s]).indexOf(squeezed) === 0) return 0.5
    }
  }

  if (hasCjkChars(folded)) return -1

  var termChars = toCodePoints(folded)
  var limit = termChars.length >= 8 ? 2 : termChars.length >= 4 ? 1 : 0
  if (!limit) return -1

  var best = limit + 1
  for (var i = 0; i < foldedWords.length; i++) {
    var word = foldedWords[i]
    if (word.length < termChars.length - limit) continue
    var wordChars = toCodePoints(word)
    if (wordChars.length < termChars.length - limit) continue
    var start = wordChars.slice(0, termChars.length + limit)
    var missing = 0
    for (var c = 0; c < termChars.length && missing <= limit; c++) {
      if (start.indexOf(termChars[c]) < 0) missing++
    }
    if (missing > limit) continue
    var distances = prefixDistances(termChars, start)
    for (var n = termChars.length - limit; n < distances.length; n++) {
      if (distances[n] < best) best = distances[n]
    }
    if (best <= 1) break
  }

  return best <= limit ? best : -1
}

// Damerau-Levenshtein distances (optimal string alignment, so a swapped pair
// counts as one typo) from codepoint array a to each prefix of b, using three
// rolling rows to minimize allocations.
function prefixDistances(a, b) {
  var prevPrev = null
  var prev = []
  for (var j = 0; j <= b.length; j++) prev[j] = j

  for (var i = 1; i <= a.length; i++) {
    var curr = [i]
    for (var k = 1; k <= b.length; k++) {
      var cost = a[i - 1] === b[k - 1] ? 0 : 1
      var val = Math.min(prev[k] + 1, curr[k - 1] + 1, prev[k - 1] + cost)
      if (i > 1 && k > 1 && a[i - 1] === b[k - 2] && a[i - 2] === b[k - 1]) {
        val = Math.min(val, prevPrev[k - 2] + 1)
      }
      curr[k] = val
    }
    prevPrev = prev
    prev = curr
  }
  return prev
}"""

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # MenuModel.js: searchScore gains the typos param.
    ("shell/plugins/menu/MenuModel.js",
     "function searchScore(items, entry, query) {",
     "function searchScore(items, entry, query, typos) {",
     "MenuModel searchScore: add typos param"),
    # MenuModel.js: typo-tier branch, ported verbatim from the PR. It sits
    # after the description branch and before the app -5 adjustment, so a
    # typo match keeps its tier (35/45/70/80) and app rows still sort after
    # menu rows inside that tier. Fork scoring tiers and composite untouched.
    ("shell/plugins/menu/MenuModel.js",
     "  else if (descriptionTextMatches(needle, descriptionText)) score = 60\n"
     "\n"
     "  // App rows sort after all menu items, so they lose the tiebreak below to an",
     "  else if (descriptionTextMatches(needle, descriptionText)) score = 60\n"
     "  else if (typos) {\n"
     "    var typoTier = queryTypoScore(entry, needle)\n"
     "    if (typoTier >= 0) score = typoTier\n"
     "  }\n"
     "\n"
     "  // App rows sort after all menu items, so they lose the tiebreak below to an",
     "MenuModel searchScore: typo-tier branch (PR #19938)"),
    # MenuModel.js: the typo-search functions, inserted between searchScore
    # and displayRow. Additive only; altVariant and everything else untouched.
    ("shell/plugins/menu/MenuModel.js",
     "  return score * 10000000 + depthFor(items, entry.id) * 100000 + (opensMenu ? 0 : 50000) + entry.order\n"
     "}\n"
     "\n"
     "function displayRow(items, itemOrder, checkedResults, disabledResults, entry, detail, score, section) {",
     "  return score * 10000000 + depthFor(items, entry.id) * 100000 + (opensMenu ? 0 : 50000) + entry.order\n"
     "}\n"
     "\n"
     "\n"
     + TYPO_FUNCTIONS +
     "\n"
     "\n"
     "function displayRow(items, itemOrder, checkedResults, disabledResults, entry, detail, score, section) {",
     "MenuModel: add typo-search functions (fold/squeeze/DP)"),
    # MenuModel.js: export the helpers the tests (and Menu.qml) use.
    ("shell/plugins/menu/MenuModel.js",
     "    matchesQuery: matchesQuery,\n"
     "    searchScore: searchScore,",
     "    matchesQuery: matchesQuery,\n"
     "    matchesQueryWithTypos: matchesQueryWithTypos,\n"
     "    foldSearchText: foldSearchText,\n"
     "    squeezeRepeats: squeezeRepeats,\n"
     "    searchScore: searchScore,",
     "MenuModel: export typo-search helpers"),
    # Menu.qml: matchesQuery gains the typos param and dispatches to the
    # typo matcher on the second pass.
    ("shell/plugins/menu/Menu.qml",
     "  function matchesQuery(entry, query) {\n"
     "    return MenuModel.matchesQuery(entry, query, root.isVisible(entry) && !root.isDisabled(entry))\n"
     "  }",
     "  function matchesQuery(entry, query, typos) {\n"
     "    var visible = root.isVisible(entry) && !root.isDisabled(entry)\n"
     "    return typos ? MenuModel.matchesQueryWithTypos(entry, query, visible) : MenuModel.matchesQuery(entry, query, visible)\n"
     "  }",
     "Menu.qml matchesQuery: add typos param, typo second-pass dispatch"),
    # Menu.qml: searchScore gains the typos param and passes it through.
    ("shell/plugins/menu/Menu.qml",
     "  function searchScore(entry, query) {\n"
     "    return MenuModel.searchScore(root.items, entry, query)\n"
     "  }",
     "  function searchScore(entry, query, typos) {\n"
     "    return MenuModel.searchScore(root.items, entry, query, typos)\n"
     "  }",
     "Menu.qml searchScore: add typos param"),
    # Menu.qml: rebuildDisplay gains the typos param.
    ("shell/plugins/menu/Menu.qml",
     "  function rebuildDisplay() {",
     "  function rebuildDisplay(typos) {",
     "Menu.qml rebuildDisplay: add typos param"),
    # Menu.qml: the search loop passes typos through to the matcher.
    ("shell/plugins/menu/Menu.qml",
     "        if (!root.matchesQuery(entry, query)) continue",
     "        if (!root.matchesQuery(entry, query, typos)) continue",
     "Menu.qml rebuildDisplay: pass typos to matchesQuery"),
    # Menu.qml: the search loop passes typos through to the scorer.
    ("shell/plugins/menu/Menu.qml",
     "        var row = root.displayRow(entry, detail, root.searchScore(entry, query))",
     "        var row = root.displayRow(entry, detail, root.searchScore(entry, query, typos))",
     "Menu.qml rebuildDisplay: pass typos to searchScore"),
    # Menu.qml: the second pass itself. Only when the exact search found
    # nothing, so correct spellings cost nothing and show no typo rows.
    ("shell/plugins/menu/Menu.qml",
     "      }\n"
     "\n"
     "      var searchSort = function(a, b) {",
     "      }\n"
     "\n"
     "      // Typos only fill a search that found nothing, so a correct spelling\n"
     "      // gets exactly the rows it always did at zero extra cost.\n"
     "      if (!typos && currentRows.length + drilldownRows.length === 0) return root.rebuildDisplay(true)\n"
     "\n"
     "      var searchSort = function(a, b) {",
     "Menu.qml rebuildDisplay: re-run with typos=true when first pass finds nothing"),
    # Upstream #22660 (2026-12-11): accent-insensitive search. Reuses this
    # unit's broader foldSearchText instead of adding a second fold helper.
    # "espanol" finds "Español".
    ("shell/plugins/menu/MenuModel.js",
     r'''  return [entry.label, searchableToken(leafIdFor(entry.id)), aliases.join(" ")].join(" ").toLowerCase()''',
     r'''  return foldSearchText([entry.label, searchableToken(leafIdFor(entry.id)), aliases.join(" ")].join(" "))''',
     "MenuModel nameSearchText: accent fold"),
    ("shell/plugins/menu/MenuModel.js",
     r'''function termInSearchWords(term, text) {
  var words = String(text || "").toLowerCase().split(/\s+/)''',
     r'''function termInSearchWords(term, text) {
  var words = foldSearchText(text).split(/\s+/)''',
     "MenuModel termInSearchWords: accent fold"),
    ("shell/plugins/menu/MenuModel.js",
     r'''function descriptionTextMatches(query, text) {
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)''',
     r'''function descriptionTextMatches(query, text) {
  var terms = foldSearchText(query).trim().split(/\s+/)''',
     "MenuModel descriptionTextMatches: accent fold"),
    ("shell/plugins/menu/MenuModel.js",
     r'''  var descriptionText = String(entry.description || "").toLowerCase()
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)''',
     r'''  var descriptionText = foldSearchText(entry.description)
  var terms = foldSearchText(query).trim().split(/\s+/)''',
     "MenuModel matchesQuery: accent fold"),
    ("shell/plugins/menu/MenuModel.js",
     r'''function searchScore(items, entry, query, typos) {
  var needle = String(query || "").toLowerCase().trim()
  var label = entry.label.toLowerCase()
  var nameText = nameSearchText(entry)
  var descriptionText = String(entry.description || "").toLowerCase()''',
     r'''function searchScore(items, entry, query, typos) {
  var needle = foldSearchText(query).trim()
  var label = foldSearchText(entry.label)
  var nameText = nameSearchText(entry)
  var descriptionText = foldSearchText(entry.description)''',
     "MenuModel searchScore: accent fold"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("menu-typo-search patch: %d file edits applied" % len(changed))
