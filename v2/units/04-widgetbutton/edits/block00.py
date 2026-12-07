import sys
root = sys.argv[1]
path = root + "/shell/Ui/WidgetButton.qml"
with open(path) as f:
    s = f.read()
orig = s
old_sig = "  signal pressed(int button)"
assert "signal pressed(int button, int modifiers)" in s or s.count(old_sig) == 1, "WidgetButton pressed signal anchor not found"
s = s.replace(old_sig, """  // Hexciri (2026-11-24): pressed carries the click modifiers too,
  // so a widget can tell Shift+right-click (open its settings) from a
  // plain right-click (clock: cycle format, weather: status notification).
  signal pressed(int button, int modifiers)""", 1)
old_trig = """  function triggerPress(button) {
    if (root.bar) root.bar.hideTooltip(root)
    root.pressed(button)
  }"""
assert "function triggerPress(button, modifiers)" in s or s.count(old_trig) == 1, "WidgetButton triggerPress anchor not found"
s = s.replace(old_trig, """  function triggerPress(button, modifiers) {
    if (root.bar) root.bar.hideTooltip(root)
    root.pressed(button, modifiers !== undefined ? modifiers : Qt.NoModifier)
  }""", 1)
old_click = "    onClicked: function(mouse) { if (root.pressable) root.triggerPress(mouse.button) }"
assert "triggerPress(mouse.button, mouse.modifiers)" in s or s.count(old_click) == 1, "WidgetButton onClicked anchor not found"
s = s.replace(old_click, "    onClicked: function(mouse) { if (root.pressable) root.triggerPress(mouse.button, mouse.modifiers) }", 1)
if s != orig:
    with open(path, "w") as f:
        f.write(s)
    print("WidgetButton: pressed forwards click modifiers (Shift+right-click distinguishable)")
else:
    print("WidgetButton: modifiers forwarding already applied, skipping")
