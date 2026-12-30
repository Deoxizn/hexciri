import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''    var query = root.filterText.trim().toLowerCase()
    for (var i = 0; i < root.dmenuOptions.length; i++) {
'''
new = '''    var query = root.filterText.trim().toLowerCase()
    var terms = root.mode === "keybindings"
      ? (query.match(/"[^"]*"?|\\S+/g) || []).map(token => token.replace(/^"([^"]*)"?$/, "$1"))
      : [query]
    for (var i = 0; i < root.dmenuOptions.length; i++) {
'''
if old in s:
    s = s.replace(old, new, 1)
else:
    sys.exit("ERROR: Menu.qml query anchor not found")

old2 = '''      if (query && label.toLowerCase().indexOf(query) < 0
          && detail.toLowerCase().indexOf(query) < 0) continue
'''
new2 = '''      if (query && terms.some(term => !label.toLowerCase().includes(term)
          && !detail.toLowerCase().includes(term))) continue
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    sys.exit("ERROR: Menu.qml filter anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Menu.qml matches search terms in any order (#24941)")
