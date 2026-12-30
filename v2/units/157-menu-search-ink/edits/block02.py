import sys

root = sys.argv[1]

# Menu.qml
fp = root + "/shell/plugins/menu/Menu.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '''          var parsed = MenuModel.parseKeybindingsRecords(keybindingsProc.collected)
'''
new1 = '''          var workspaceLayouts = [
            Commons.I18n.t("dock.layoutTiling"),
            Commons.I18n.t("dock.layoutFloating"),
            Commons.I18n.t("dock.layoutScrolling")
          ].join(" \u00b7 ")
          var parsed = MenuModel.parseKeybindingsRecords(keybindingsProc.collected, workspaceLayouts)
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "parseKeybindingsRecords(keybindingsProc.collected, workspaceLayouts)" not in s:
        sys.exit("ERROR: Menu.qml keybindings anchor not found")
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Menu.qml passes workspace layouts (#24893)")

# MenuModel.js
fp = root + "/shell/plugins/menu/MenuModel.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old2 = "function parseKeybindingsRecords(raw) {\n"
new2 = "function parseKeybindingsRecords(raw, workspaceLayouts) {\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "parseKeybindingsRecords(raw, workspaceLayouts)" not in s:
        sys.exit("ERROR: parseKeybindingsRecords signature anchor not found")

old3 = '''  var entries = []
  var options = []
  for (var i = 0; i < lines.length; i++) {
'''
new3 = '''  var entries = []
  var options = []
  var cycle = "hexciri-hyprland-workspace-layout-toggle"
  for (var i = 0; i < lines.length; i++) {
'''
# upstream uses omarchy-... but hexciri renamed; keep hexciri
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if 'var cycle = "hexciri-hyprland-workspace-layout-toggle"' not in s:
        sys.exit("ERROR: parseKeybindingsRecords cycle anchor not found")

old4 = '''    entries.push({ label: label, dispatcher: dispatcher, arg: arg })
    options.push(label)
'''
new4 = '''    entries.push({ label: label, dispatcher: dispatcher, arg: arg })
    // Match the command so translated labels and rebound keys work too.
    var cyclesLayout = dispatcher === "exec" && (arg === cycle || arg === cycle + " back")
    options.push(cyclesLayout && workspaceLayouts ? "\\t" + label + "\\t" + workspaceLayouts : label)
'''
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if 'cyclesLayout && workspaceLayouts' not in s:
        sys.exit("ERROR: parseKeybindingsRecords options anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: MenuModel.js lists workspace layouts as searchable (#24893)")
