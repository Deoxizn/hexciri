import sys

root = sys.argv[1]
changed = []

# The typo-search implementation, verbatim from the PR (and from the
# MenuModel port in patch 14, which carries the same code), adapted to
# AppSearch entries: per-term exact matching uses termMatches, the folded
# "description" is genericName + comment + keywords, and scoring subsumes
# matching (entryTypoScore returns the worst tier or -1), so there is no
# separate boolean matcher.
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

function wordInText(term, text) {
  var words = String(text || "").split(/\s+/)
  for (var i = 0; i < words.length; i++) {
    if (words[i] === term) return true
  }
  return false
}

// Worst typo tier for the entry over every query term (35 folded-exact /
// 45 doubled-letter / 70 one-edit / 80 two-edit), or -1 when any term is
// out of budget. A term matches exactly first (termMatches), then folded,
// then squeezed, then within Damerau-Levenshtein budget of a search-text
// word prefix.
function entryTypoScore(entry, query) {
  if (!entry) return -1
  var foldedName = foldSearchText(entrySearchText(entry))
  var foldedWords = foldedName.split(/\s+/)
  var foldedDesc = foldSearchText([entry.genericName, entry.comment, keywordText(entry)].join(" "))
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)
  var worst = 0
  for (var i = 0; i < terms.length; i++) {
    if (!terms[i]) continue
    if (termMatches(entry, terms[i])) continue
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
  if (wordInText(folded, foldedDesc)) return 0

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
    # AppSearch.js: the typo-search functions, inserted between fuzzyScore
    # and sortedEntries. Additive only; every existing function untouched.
    ("shell/services/AppSearch.js",
     "  return 4000 - name.length\n"
     "}\n"
     "\n"
     "function sortedEntries(values, query, hiddenCallback) {",
     "  return 4000 - name.length\n"
     "}\n"
     "\n"
     "\n"
     + TYPO_FUNCTIONS +
     "\n"
     "\n"
     "function sortedEntries(values, query, hiddenCallback) {",
     "AppSearch: add typo-search functions (fold/squeeze/DP)"),
    # AppSearch.js: the second pass itself. Only when the query is
    # non-empty and the exact pass found nothing, so correct spellings
    # cost nothing, show no typo rows, and the menu's sortedEntries("")
    # path is untouched (q empty skips this branch entirely).
    ("shell/services/AppSearch.js",
     "    rows.push({ entry: entry, score: score, key: entrySortKey(entry), name: name.toLowerCase() })\n"
     "  }\n"
     "\n"
     "  rows.sort(function(a, b) {",
     "    rows.push({ entry: entry, score: score, key: entrySortKey(entry), name: name.toLowerCase() })\n"
     "  }\n"
     "\n"
     "  // Typo-tolerant second pass (PR #19938, dock AppGrid): only\n"
     "  // when the query is non-empty and the exact pass found nothing, so\n"
     "  // a correct spelling costs nothing and shows no typo rows. Typo\n"
     "  // rows score below every exact row (exact scores bottom out around\n"
     "  // 4000 - name.length), so they can never outrank one.\n"
     "  if (q && rows.length === 0) {\n"
     "    for (var j = 0; j < values.length; j++) {\n"
     "      var typoEntry = values[j]\n"
     "      if (!typoEntry || typoEntry.noDisplay) continue\n"
     "      if (hiddenCallback && hiddenCallback(typoEntry)) continue\n"
     "      var typoName = entryName(typoEntry)\n"
     "      if (!typoName) continue\n"
     "      var tier = entryTypoScore(typoEntry, q)\n"
     "      if (tier < 0) continue\n"
     "      rows.push({ entry: typoEntry, score: 3000 - tier, key: entrySortKey(typoEntry), name: typoName.toLowerCase() })\n"
     "    }\n"
     "  }\n"
     "\n"
     "  rows.sort(function(a, b) {",
     "AppSearch sortedEntries: re-run with typos when first pass finds nothing"),
    # Upstream #22660 (2026-12-11): accent-insensitive app search. Reuses
    # this unit's foldSearchText, no second fold helper. "cafe" finds "Café".
    ("shell/services/AppSearch.js",
     r'''  return [entry.name, entry.genericName, entry.comment, keywordText(entry), entry.id].join(" ").toLowerCase()''',
     r'''  return foldSearchText([entry.name, entry.genericName, entry.comment, keywordText(entry), entry.id].join(" "))''',
     "AppSearch entrySearchText: accent fold"),
    ("shell/services/AppSearch.js",
     r'''function wordText(value) {
  return String(value || "")
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .replace(/[._:/\\-]+/g, " ")
    .toLowerCase()
}''',
     r'''function wordText(value) {
  return foldSearchText(String(value || "")
    .replace(/([a-z0-9])([A-Z])/g, "$1 $2")
    .replace(/[._:/\\-]+/g, " "))
}''',
     "AppSearch wordText: accent fold"),
    ("shell/services/AppSearch.js",
     r'''function termMatches(entry, term) {
  if (!term) return true

  var name = entryName(entry).toLowerCase()
  var id = String((entry && entry.id) || "").toLowerCase()''',
     r'''function termMatches(entry, term) {
  if (!term) return true

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)''',
     "AppSearch termMatches: accent fold"),
    ("shell/services/AppSearch.js",
     r'''function allTermsMatch(entry, query) {
  var terms = String(query || "").toLowerCase().trim().split(/\s+/)''',
     r'''function allTermsMatch(entry, query) {
  var terms = foldSearchText(query).trim().split(/\s+/)''',
     "AppSearch allTermsMatch: accent fold"),
    ("shell/services/AppSearch.js",
     r'''  var q = String(query || "").trim().toLowerCase()
  if (!q) return 0
  if (!allTermsMatch(entry, q)) return -1

  var name = entryName(entry).toLowerCase()
  var id = String((entry && entry.id) || "").toLowerCase()''',
     r'''  var q = foldSearchText(query).trim()
  if (!q) return 0
  if (!allTermsMatch(entry, q)) return -1

  var name = foldSearchText(entryName(entry))
  var id = foldSearchText(entry && entry.id)''',
     "AppSearch fuzzyScore: accent fold"),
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
print("dock-typo-search patch: %d file edits applied" % len(changed))
