import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
old = """    if (id === otherInOpenCode) {
      openOpenCodeLogin()
      return
    }"""
new = """    if (id === otherInOpenCode) {
      openOpenCodeLogin()
      return
    }
    if (id === "opencode") {
      // OpenCode's free models need no account (v1 behaviour: install
      // and start using). Make it the default and open it instead of
      // the Console device login, which is for paid Go only. The Go
      // tile signs in as opencode and still reaches account-add below.
      var opencodeTile = signInProviders.find(function(p) { return p.providerId === "opencode" })
      makeDefault(opencodeTile, null)
      runLine(opencodeTile)
      return
    }"""
assert "OpenCode's free models need no account" in s or s.count(old) == 1, "Panel.qml chooseAddProvider anchor not found exactly once"
s = s.replace(old, new, 1) if "OpenCode's free models need no account" not in s else s
with open(path, "w") as f:
    f.write(s)
print("agents panel: plain OpenCode tile opens opencode with no sign-in (Go tile unchanged)")
