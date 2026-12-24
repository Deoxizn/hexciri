import sys

root = sys.argv[1]
fp = root + "/default/hexciri/hexciri-menu.jsonc"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


# Optional Hexciri packages in an Install submenu. btm and GNOME Calculator
# stay the defaults until the live test.
edit('''  // Install
  "install.package": {"icon":"󰣇","label":"Package","action":"xdg-terminal-exec --app-id=org.hexciri.terminal hexciri-pkg-install"},
''',
     '''  // Install
  "install.hexciri-pkgs": {"icon":"󰏖","label":"Hexciri Pkgs"},
  "install.hexciri-pkgs.hyprsm": {"icon":"󰍛","label":"hyprsm","disabled":"hexciri-pkg-present hyprsm","action":"hexciri-install-and-launch hyprsm hyprsm hyprsm"},
  "install.hexciri-pkgs.hyprcalc": {"icon":"󰃬","label":"hyprcalc","disabled":"hexciri-pkg-present hyprcalc","action":"hexciri-install-and-launch hyprcalc hyprcalc hyprcalc"},
  "install.package": {"icon":"󰣇","label":"Package","action":"xdg-terminal-exec --app-id=org.hexciri.terminal hexciri-pkg-install"},
''',
     'hexciri-menu.jsonc: Install > Hexciri Pkgs submenu')

print("hexciri optional package submenu: %d edits applied" % changed)
