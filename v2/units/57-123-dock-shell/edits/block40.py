#!/usr/bin/env python3
"""Unit 57-123 block40: Upstream #25993 — divide pinned apps from running ones in the dock."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

dm = fork / "shell/plugins/dock/DockModel.js"
dm_raw = dm.read_text(encoding="utf-8")
if "function dividedAt(" not in dm_raw:
    old_fn = (
        "// Pinned apps come first, in pin order, whether or not they run."
    )
    new_fn = (
        "// Whether a divider goes before the slot at index: where pinned apps meet those\n"
        "// only in the dock because they run. That can be in more than one place, as an\n"
        "// app pinned from its menu goes to the end, after the others running.\n"
        "function dividedAt(items, index) {\n"
        "  var list = items || []\n"
        "  return index > 0 && index < list.length && list[index].pinned !== list[index - 1].pinned\n"
        "}\n\n"
        + old_fn
    )
    if dm_raw.count(old_fn) != 1:
        raise SystemExit(f"DockModel.js: expected 1 match for buildItems comment, got {dm_raw.count(old_fn)}")
    dm_raw = dm_raw.replace(old_fn, new_fn, 1)

    old_exp = "    standInKey: standInKey,\n"
    new_exp = "    standInKey: standInKey,\n    dividedAt: dividedAt,\n"
    if dm_raw.count(old_exp) != 1:
        raise SystemExit(f"DockModel.js: expected 1 match for standInKey export, got {dm_raw.count(old_exp)}")
    dm_raw = dm_raw.replace(old_exp, new_exp, 1)
    dm.write_text(dm_raw, encoding="utf-8")
    print("patched: shell/plugins/dock/DockModel.js (#25993)")
else:
    print("shell/plugins/dock/DockModel.js: already patched (#25993), skipping")

dw = fork / "shell/plugins/dock/DockWindow.qml"
dw_raw = dw.read_text(encoding="utf-8")
if "DockModel.dividedAt(" not in dw_raw:
    old_dw = (
        "    // With animations off it holds still rather than spinning through\n"
        "    // zero-length steps.\n"
        "    SequentialAnimation {\n"
    )
    new_dw = (
        "    // Sets the pinned apps apart from those that are only running. Out of the\n"
        "    // way while a drag moves the slots around it.\n"
        "    Rectangle {\n"
        "      visible: !!window.dock && !window.dragging && window.insertIndex < 0 && DockModel.dividedAt(window.dock.items, appSlot.index)\n"
        "      x: window.leftInset + (window.vertical ? (window.slotSize - width) / 2 : 0)\n"
        "      y: window.topInset + (window.vertical ? 0 : (window.slotSize - height) / 2)\n"
        "      width: window.vertical ? Math.round(window.iconSize * 0.7) : 1\n"
        "      height: window.vertical ? 1 : Math.round(window.iconSize * 0.7)\n"
        "      color: Commons.Color.bar.text\n"
        "      opacity: 0.35\n\n"
        "      Behavior on color { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }\n"
        "    }\n\n"
        + old_dw
    )
    if dw_raw.count(old_dw) != 1:
        raise SystemExit(f"DockWindow.qml: expected 1 match for SequentialAnimation anchor, got {dw_raw.count(old_dw)}")
    dw.write_text(dw_raw.replace(old_dw, new_dw, 1), encoding="utf-8")
    print("patched: shell/plugins/dock/DockWindow.qml (#25993)")
else:
    print("shell/plugins/dock/DockWindow.qml: already patched (#25993), skipping")
