import sys

root = sys.argv[1]
fp = root + "/shell/Ui/KeyboardPanel.qml"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''        // Compare by output name: the anchor screen must be known before any
        // twin maps, or a twin would cover the panel's own output.
        visible: root.open && !!root.screen && modelData.name !== root.screen.name
'''
new = '''        // Variants defers deletion. Hide the twin as soon as its screen leaves the list.
        visible: root.open && !!root.screen && Quickshell.screens.indexOf(modelData) >= 0
          && modelData.name !== root.screen.name
'''
if old in s:
    s = s.replace(old, new, 1)
else:
    if "Quickshell.screens.indexOf(modelData) >= 0" not in s:
        sys.exit("ERROR: KeyboardPanel visible anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: KeyboardPanel keeps shell running when mirroring (#25700)")
