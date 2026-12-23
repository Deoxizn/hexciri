// Bang searches for the Hexciri search line: "!g query" opens the query in
// Google, "!b" Brave, "!ddg" DuckDuckGo, "!yt" YouTube, "!arch" Arch Wiki,
// "!wh <id>" a Wallhaven wallpaper and "!wallhaven <query>" its search.
// A bang is a command, not a question, so callers check it BEFORE the
// instant answers: a bang query never lights the answer card up, and Enter
// runs the bang instead of the selected row. Pure and synchronous: URL
// templates only, no network until the caller opens the URL in the browser.
//
// Built-ins mirror the provider table in v2/hexciri-web-search (the CLI web
// search); if that table gains a provider, add its bang here. Users add
// their own in ~/.config/hexciri/search-bangs.json:
//   { "bangs": { "r": { "url": "https://www.reddit.com/search/?q=%s", "label": "Reddit" } } }
// A user bang overrides a built-in of the same name. The file is watched,
// so edits apply without restarting the shell. Unknown bangs are not
// bangs: "!zz query" falls through to normal search.
//
// Twin copies: Deoxizn/nyxiri-menu Bangs.js (the menu) and
// shell/plugins/dock/Bangs.js in the Hexciri shell tree (the dock). The
// menu is an external plugin and the dock lives in the shell, so no single
// file is importable from both; keep the two in sync.
//
// A bang is { kind: "bang", name, label, query, url, text, detail, copy }:
// text is what the card shows big (the query, or the engine name when
// there is no query yet), detail is the small line under it, copy is the
// URL Tab would have copied in the answers flow (unused: Enter runs it).

var BUILTINS = {
  g: { url: "https://google.com/search?udm=8&q=%s", label: "Google", home: "https://google.com/" },
  b: { url: "https://search.brave.com/search?q=%s", label: "Brave", home: "https://search.brave.com/" },
  ddg: { url: "https://duckduckgo.com/?q=%s", label: "DuckDuckGo", home: "https://duckduckgo.com/" },
  yt: { url: "https://www.youtube.com/results?search_query=%s", label: "YouTube", home: "https://www.youtube.com/" },
  arch: { url: "https://wiki.archlinux.org/index.php?search=%s", label: "Arch Wiki", home: "https://wiki.archlinux.org/" },
  wiki: { url: "https://en.wikipedia.org/w/index.php?search=%s", label: "Wikipedia", home: "https://en.wikipedia.org/" },
  gh: { url: "https://github.com/search?q=%s&type=code", label: "GitHub", home: "https://github.com/" },
  aur: { url: "https://aur.archlinux.org/packages?K=%s", label: "AUR", home: "https://aur.archlinux.org/" },
  man: { url: "https://man.archlinux.org/search?q=%s", label: "Arch Man Pages", home: "https://man.archlinux.org/" },
  searxng: { url: "https://searx.be/search?q=%s", label: "SearXNG", home: "https://searx.be/" },
  wh: { url: "https://wallhaven.cc/w/%s", label: "Wallhaven", home: "https://wallhaven.cc/" },
  wallhaven: { url: "https://wallhaven.cc/search?q=%s", label: "Wallhaven", home: "https://wallhaven.cc/" }
}

var BANG_NAME = /^[a-z0-9]+$/

// "!g query", "!g" (homepage), or null. The name is lowercased; the query
// keeps its case. A "!" with no name, or a name with no "!" in front, is
// not a bang.
function parseBang(text) {
  var m = /^!([A-Za-z0-9]+)(?:\s+(.*))?$/.exec(String(text || "").trim())
  if (!m) return null
  var name = m[1].toLowerCase()
  var query = String(m[2] || "").trim()
  // A Wallhaven id is the only substitution that is validated: never build a
  // URL from unvalidated input. Anything else falls through to normal search.
  if (name === "wh" && query !== "" && !/^[A-Za-z0-9]+$/.test(query)) return null
  return { name: name, query: query }
}

// The user file: { "bangs": { name: url | { url, label } } }. A bare top
// level map of the same shape is accepted too. Bad JSON, a bad URL (not
// https, or no %s for the query), or a bad name is skipped, never fatal:
// one broken row must not take the built-ins down with it.
function parseUserBangs(text) {
  var out = ({})
  var parsed = null
  try { parsed = JSON.parse(String(text || "")) } catch (e) { return out }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed)) return out
  var table = parsed.bangs && typeof parsed.bangs === "object" && !Array.isArray(parsed.bangs) ? parsed.bangs : parsed
  for (var name in table) {
    if (!Object.prototype.hasOwnProperty.call(table, name)) continue
    var key = String(name).toLowerCase()
    if (!BANG_NAME.test(key)) continue
    var entry = table[name]
    var url = typeof entry === "string" ? entry : (entry && typeof entry === "object" ? entry.url : null)
    if (typeof url !== "string") continue
    url = url.trim()
    if (url.indexOf("https://") !== 0 || url.indexOf("%s") < 0) continue
    var label = entry && typeof entry === "object" && typeof entry.label === "string" && entry.label.trim()
      ? entry.label.trim() : key
    var home = /^https:\/\/[^/]+\/?/.exec(url)
    out[key] = { url: url, label: label, home: home ? home[0] : "https://" }
  }
  return out
}

function resolveBang(name, userBangs) {
  var user = userBangs && userBangs[name]
  if (user) return { url: user.url, label: user.label, home: user.home }
  var builtin = BUILTINS[name]
  if (builtin) return { url: builtin.url, label: builtin.label, home: builtin.home }
  return null
}

// The whole bang, or null: unknown names and non-bang text are null.
function bang(text, userBangs) {
  var parsed = parseBang(text)
  if (!parsed) return null
  var entry = resolveBang(parsed.name, userBangs)
  if (!entry) return null
  var url = parsed.query
    ? entry.url.replace("%s", encodeURIComponent(parsed.query))
    : entry.home
  return {
    kind: "bang", name: parsed.name, label: entry.label, query: parsed.query,
    url: url, text: parsed.query || entry.label, copy: url,
    detail: parsed.query
      ? "Search " + entry.label + " for \"" + parsed.query + "\""
      : "Open " + entry.label
  }
}

if (typeof module !== "undefined") {
  module.exports = { bang: bang, parseBang: parseBang, parseUserBangs: parseUserBangs, resolveBang: resolveBang, BUILTINS: BUILTINS }
}
