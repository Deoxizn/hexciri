import sys

root = sys.argv[1]
fp = root + "/default/hexciri/hexciri-menu.jsonc"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


# Populate Install > Hexciri Pkgs dynamically from [hexciri] via
# hexciri-repo-pkgs so every package published in the repo (hyprsm, hyprcalc,
# hyprshot, hyprtoolkit, maplemono-nf, and future additions) appears with its
# live installed state instead of hardcoding only hyprsm and hyprcalc.
with open(fp, encoding="utf-8") as f:
    current = f.read()

NEW_BLOCK = '''  // Install
  "install.hexciri-pkgs": {"icon":"󰏖","label":"Hexciri Pkgs","provider":{"command":"hexciri-repo-pkgs list","action":"hexciri-repo-pkgs install","icon":"󰏖","volatile":true}},
  "install.package": {"icon":"󰣇","label":"Package","action":"xdg-terminal-exec --app-id=org.hexciri.terminal hexciri-pkg-install"},
'''

OLD_STATIC = '''  // Install
  "install.hexciri-pkgs": {"icon":"󰏖","label":"Hexciri Pkgs"},
  "install.hexciri-pkgs.hyprsm": {"icon":"󰍛","label":"hyprsm","disabled":"hexciri-pkg-present hyprsm","action":"hexciri-install-and-launch hyprsm hyprsm hyprsm"},
  "install.hexciri-pkgs.hyprcalc": {"icon":"󰃬","label":"hyprcalc","disabled":"hexciri-pkg-present hyprcalc","action":"hexciri-install-and-launch hyprcalc hyprcalc hyprcalc"},
  "install.package": {"icon":"󰣇","label":"Package","action":"xdg-terminal-exec --app-id=org.hexciri.terminal hexciri-pkg-install"},
'''

OLD_BASE = '''  // Install
  "install.package": {"icon":"󰣇","label":"Package","action":"xdg-terminal-exec --app-id=org.hexciri.terminal hexciri-pkg-install"},
'''

if NEW_BLOCK in current:
    print("hexciri-menu.jsonc: dynamic Hexciri Pkgs provider already present, skipping")
elif OLD_STATIC in current:
    edit(OLD_STATIC, NEW_BLOCK, 'hexciri-menu.jsonc: dynamic Install > Hexciri Pkgs provider (upgrade from static)')
else:
    edit(OLD_BASE, NEW_BLOCK, 'hexciri-menu.jsonc: dynamic Install > Hexciri Pkgs provider')

print("hexciri optional package submenu: %d edits applied" % changed)
