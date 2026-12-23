import sys

root = sys.argv[1]
fp = root + "/shell/plugins/dock/Bangs.js"
changed = 0


def edit(old, new, label):
    global changed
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


edit('// Bang searches for the Hexciri search line: "!g query" opens the query in\n// Google, "!b" Brave, "!ddg" DuckDuckGo, "!yt" YouTube, "!arch" Arch Wiki.\n// A bang is a command, not a question, so callers check it BEFORE the\n// instant answers: a bang query never lights the answer card up, and Enter\n// runs the bang instead of the selected row. Pure and synchronous: URL\n',
     '// Bang searches for the Hexciri search line: "!g query" opens the query in\n// Google, "!b" Brave, "!ddg" DuckDuckGo, "!yt" YouTube, "!arch" Arch Wiki,\n// "!wh <id>" a Wallhaven wallpaper and "!wallhaven <query>" its search.\n// A bang is a command, not a question, so callers check it BEFORE the\n// instant answers: a bang query never lights the answer card up, and Enter\n// runs the bang instead of the selected row. Pure and synchronous: URL\n',
     'bangs hunk 1')

edit('  gh: { url: "https://github.com/search?q=%s&type=code", label: "GitHub", home: "https://github.com/" },\n  aur: { url: "https://aur.archlinux.org/packages?K=%s", label: "AUR", home: "https://aur.archlinux.org/" },\n  man: { url: "https://man.archlinux.org/search?q=%s", label: "Arch Man Pages", home: "https://man.archlinux.org/" },\n  searxng: { url: "https://searx.be/search?q=%s", label: "SearXNG", home: "https://searx.be/" }\n}\n\nvar BANG_NAME = /^[a-z0-9]+$/\n',
     '  gh: { url: "https://github.com/search?q=%s&type=code", label: "GitHub", home: "https://github.com/" },\n  aur: { url: "https://aur.archlinux.org/packages?K=%s", label: "AUR", home: "https://aur.archlinux.org/" },\n  man: { url: "https://man.archlinux.org/search?q=%s", label: "Arch Man Pages", home: "https://man.archlinux.org/" },\n  searxng: { url: "https://searx.be/search?q=%s", label: "SearXNG", home: "https://searx.be/" },\n  wh: { url: "https://wallhaven.cc/w/%s", label: "Wallhaven", home: "https://wallhaven.cc/" },\n  wallhaven: { url: "https://wallhaven.cc/search?q=%s", label: "Wallhaven", home: "https://wallhaven.cc/" }\n}\n\nvar BANG_NAME = /^[a-z0-9]+$/\n',
     'bangs hunk 2')

edit('function parseBang(text) {\n  var m = /^!([A-Za-z0-9]+)(?:\\s+(.*))?$/.exec(String(text || "").trim())\n  if (!m) return null\n  return { name: m[1].toLowerCase(), query: String(m[2] || "").trim() }\n}\n\n// The user file: { "bangs": { name: url | { url, label } } }. A bare top\n',
     'function parseBang(text) {\n  var m = /^!([A-Za-z0-9]+)(?:\\s+(.*))?$/.exec(String(text || "").trim())\n  if (!m) return null\n  var name = m[1].toLowerCase()\n  var query = String(m[2] || "").trim()\n  // A Wallhaven id is the only substitution that is validated: never build a\n  // URL from unvalidated input. Anything else falls through to normal search.\n  if (name === "wh" && query !== "" && !/^[A-Za-z0-9]+$/.test(query)) return null\n  return { name: name, query: query }\n}\n\n// The user file: { "bangs": { name: url | { url, label } } }. A bare top\n',
     'bangs hunk 3')

print("Wallhaven bangs: %d edits applied" % changed)
