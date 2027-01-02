#!/usr/bin/env python3
"""Unit 22 block04: Upstream #26400 — highlight the bar when a non-primary layout is active."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/plugins/bar/widgets/KeyboardLayoutModel.js', '  return multipleInputs || (layoutLabel !== "" && multipleLayouts)\n}\n\nfunction layoutIndex(keyboard) {\n  return (keyboard && keyboard.active_layout_index) || 0\n}\n', '  return multipleInputs || (layoutLabel !== "" && multipleLayouts)\n}\n\n// Whether typing has left the input it starts on: the first layout, or for a\n// composition engine the direct input that Super + I counts as the first stop.\n// The engine is asked first because its glyph is what the label shows then.\nfunction isSecondaryInput(state, index, count) {\n  var current = (state && state.current) || ""\n  if (current && current.indexOf("keyboard-") !== 0) {\n    var methods = state.methods || []\n    var primary = methods.find(function (method) { return method.indexOf("keyboard-") === 0 }) || methods[0]\n    return methods.length > 1 && current !== primary\n  }\n  return count > 1 && index > 0\n}\n\nfunction layoutIndex(keyboard) {\n  return (keyboard && keyboard.active_layout_index) || 0\n}\n'),
  ('shell/plugins/bar/widgets/KeyboardLayoutModel.js', 'if (typeof module !== "undefined") {\n  module.exports = {\n    eventKeyboardName: eventKeyboardName,\n    isTypedKeyboard: isTypedKeyboard,\n    layoutBriefs: layoutBriefs,\n    selectKeyboard: selectKeyboard,\n', 'if (typeof module !== "undefined") {\n  module.exports = {\n    eventKeyboardName: eventKeyboardName,\n    isSecondaryInput: isSecondaryInput,\n    isTypedKeyboard: isTypedKeyboard,\n    layoutBriefs: layoutBriefs,\n    selectKeyboard: selectKeyboard,\n'),
  ('shell/plugins/bar/widgets/KeyboardLayout.qml', '    bar: root.bar\n    text: root.inputLabel\n    fontSize: Style.font.caption', '    bar: root.bar\n    text: root.inputLabel\n    active: KeyboardLayoutModel.isSecondaryInput(root.inputState, root.layoutIndex, root.layoutCount)\n    fontSize: Style.font.caption'),
]

changed = 0
for rel, old, new in edits:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if old not in raw and new in raw:
        continue
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {rel}")

if changed:
    print(f"{Path(__file__).name}: {changed} edit(s) applied")
else:
    print(f"{Path(__file__).name}: already present, skipping")
