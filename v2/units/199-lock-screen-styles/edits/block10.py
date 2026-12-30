import sys

root = sys.argv[1]

# Service.qml: Escape closes preview
fp = root + "/shell/plugins/lock/Service.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.previewVisible = false
    }
'''
new = '''    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.previewVisible = false
      focus: true
      Keys.onEscapePressed: root.previewVisible = false
    }
'''
if old in s:
    s = s.replace(old, new, 1)
else:
    if "Keys.onEscapePressed: root.previewVisible = false" not in s:
        sys.exit("ERROR: lock preview MouseArea anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: lock preview closes on Escape (#25373)")

# MenuModel.js: guard readers for lock-screen commands
fp = root + "/shell/plugins/menu/MenuModel.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old2 = '  "hexciri-hyprland-workspace-layout-default",\n'
new2 = ('  "hexciri-hyprland-workspace-layout-default",\n'
        '  "hexciri-lock-screen blur",\n'
        '  "hexciri-lock-screen layout",\n')
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "omarchy-lock-screen layout" not in s:
        sys.exit("ERROR: MenuModel.js guard reader anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: MenuModel.js guards lock-screen commands (#25373)")
