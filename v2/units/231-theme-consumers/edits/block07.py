import json
import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


edit(
    "shell/Commons/qmldir",
    "singleton IpcRegistry 1.0 IpcRegistry.qml\n",
    "singleton IpcRegistry 1.0 IpcRegistry.qml\n"
    "singleton MinimizedWindows 1.0 MinimizedWindows.qml\n",
    "Commons/qmldir registers MinimizedWindows",
)

fp = os.path.join(root, "default/i18n/en/shell.json")
with open(fp, encoding="utf-8") as f:
    i18n = f.read()
needle = '  "menu.answer.days": {\n'
keys = '''  "menuBar.about": "About Hexciri",
  "menuBar.closeWindow": "Close Window",
  "menuBar.copy": "Copy",
  "menuBar.cut": "Cut",
  "menuBar.desktop": "Desktop",
  "menuBar.documents": "Documents",
  "menuBar.downloads": "Downloads",
  "menuBar.edit": "Edit",
  "menuBar.file": "File",
  "menuBar.go": "Go",
  "menuBar.hexciriMenu": "Hexciri Menu…",
  "menuBar.home": "Home",
  "menuBar.lock": "Lock Screen",
  "menuBar.logOut": "Log Out",
  "menuBar.minimize": "Minimize",
  "menuBar.newTerminal": "New Terminal",
  "menuBar.newWindow": "New Window",
  "menuBar.paste": "Paste",
  "menuBar.pictures": "Pictures",
  "menuBar.quit": "Quit %1",
  "menuBar.restart": "Restart",
  "menuBar.selectAll": "Select All",
  "menuBar.settings": "Settings…",
  "menuBar.shutDown": "Shut Down",
  "menuBar.sleep": "Sleep",
  "menuBar.undo": "Undo",
  "menuBar.window": "Window",
  "menuBar.zoom": "Zoom",
'''
if '"menuBar.hexciriMenu"' in i18n:
    print("default/i18n/en/shell.json menuBar keys already present, skipping")
elif needle not in i18n:
    print("ERROR: shell.json i18n anchor missing", file=sys.stderr)
    sys.exit(1)
else:
    i18n = i18n.replace(needle, keys + needle, 1)
    json.loads(i18n)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(i18n)
    changed += 1
    print("patched: menuBar i18n keys")

print("menu bar/desktop layout wiring: %d edits applied" % changed)
