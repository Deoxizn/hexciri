import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
marker = "# Battle.net icon (2026-11-24)"
if marker in s:
    print("already present, skipping")
    sys.exit(0)
anchor = 'update-desktop-database "$HOME/.local/share/applications" 2>/dev/null || true\n'
if anchor not in s:
    print("ERROR: 12-battlenet.sh: anchor not found in hexciri-install-gaming-battlenet, upstream script changed shape", file=sys.stderr)
    sys.exit(1)
block = anchor + '''
# Battle.net icon (2026-11-24): the desktop entry says Icon=battle-net,
# which only resolves from the hicolor theme. Same pattern as
# tui/webapp-install: install the upstream icon there and refresh the
# cache, so the launcher shows the Battle.net icon, not a generic one.
if [ -f "$HEXCIRI_PATH/applications/icons/Battle.net.png" ]; then
  mkdir -p "$HOME/.local/share/icons/hicolor/256x256/apps"
  install -m 644 "$HEXCIRI_PATH/applications/icons/Battle.net.png" \\
    "$HOME/.local/share/icons/hicolor/256x256/apps/battle-net.png"
  gtk-update-icon-cache "$HOME/.local/share/icons/hicolor" 2>/dev/null || true
fi
'''
s = s.replace(anchor, block, 1)
with open(path, "w") as f:
    f.write(s)
print("patched hexciri-install-gaming-battlenet: installs Battle.net icon to hicolor")
