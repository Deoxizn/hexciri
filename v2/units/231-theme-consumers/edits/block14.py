#!/usr/bin/env python3
"""Unit 231 block14: Upstream #25873 — grouped deletion in the clipboard manager."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#25873), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#25873)")


patch_file(
    "shell/plugins/clipboard/ClipboardHistory.js",
    [
        (
            "function entryKey(entry) {\n"
            '  if (!entry) return ""\n'
            '  if (entry.type === "image") return "image:" + String(entry.path || "")\n'
            '  return "text:" + String(entry.text || "")\n'
            "}\n",
            "function entryKey(entry) {\n"
            '  if (!entry) return ""\n'
            '  if (entry.type === "image") return "image:" + String(entry.path || "")\n'
            '  var text = String(entry.text || "")\n'
            "  if (text.length > displayTextLimit) text = text.slice(0, displayTextLimit)\n"
            '  return "text:" + text\n'
            "}\n",
        ),
        (
            "function clearHistory() {\n",
            "function removeEntries(history, keys) {\n"
            "  var values = Array.isArray(history) ? history : []\n"
            "  var targets = Array.isArray(keys) ? keys : []\n"
            "  if (targets.length === 0) return values.slice()\n"
            "  var wanted = {}\n"
            "  for (var i = 0; i < targets.length; i++) wanted[String(targets[i])] = true\n"
            "  return values.filter(function(entry) { return !wanted[entryKey(entry)] })\n"
            "}\n\n"
            "function clearHistory() {\n",
        ),
        (
            "    removeEntryAt: removeEntryAt,\n",
            "    removeEntryAt: removeEntryAt,\n"
            "    removeEntries: removeEntries,\n",
        ),
    ],
    "function removeEntries(",
)

patch_file(
    "shell/plugins/clipboard/Clipboard.qml",
    [
        (
            "  property bool clearConfirmOpen: false\n",
            "  property bool clearConfirmOpen: false\n"
            "  property var markedKeys: []\n"
            "  property bool groupDeleteOnThisPress: false\n",
        ),
        (
            "    root.filterText = \"\"\n"
            "    root.selectedIndex = 0\n",
            "    root.filterText = \"\"\n"
            "    root.markedKeys = []\n"
            "    root.selectedIndex = 0\n",
        ),
        (
            "  function close() {\n"
            "    root.cancelClearHistory()\n"
            "    root.opened = false\n",
            "  function close() {\n"
            "    root.cancelClearHistory()\n"
            "    root.markedKeys = []\n"
            "    root.opened = false\n",
        ),
        (
            "  function removeDisplayIndex(index) {\n"
            "    if (index < 0 || index >= displayModel.count) return\n\n"
            "    var row = displayModel.get(index)\n"
            "    root.history = ClipboardHistory.removeEntryAt(root.history, row.historyIndex)\n"
            "    root.saveHistory()\n",
            "  function toggleMarked(index) {\n"
            "    if (index < 0 || index >= displayModel.count) return\n"
            '    var key = String(displayModel.get(index).rowKey || "")\n'
            '    if (key === "") return\n'
            "    var next = root.markedKeys.slice()\n"
            "    var at = next.indexOf(key)\n"
            "    if (at === -1) next.push(key)\n"
            "    else next.splice(at, 1)\n"
            "    root.markedKeys = next\n"
            "  }\n\n"
            "  function removeMarkedEntries() {\n"
            "    if (root.markedKeys.length === 0) return false\n"
            "    root.history = ClipboardHistory.removeEntries(root.history, root.markedKeys)\n"
            "    root.markedKeys = []\n"
            "    root.saveHistory()\n"
            "    if (root.history.length === 0) root.cursorActive = false\n"
            "    var remaining = ClipboardHistory.displayRows(root.history, root.filterText, 50, Commons.I18n.t, Commons.I18n.tn, Commons.I18n.formatNumber).length\n"
            "    root.selectedIndex = Math.min(root.selectedIndex, Math.max(0, remaining - 1))\n"
            "    root.disarmPointer()\n"
            "    root.rebuildDisplay()\n"
            "    return true\n"
            "  }\n\n"
            "  function deleteAt(index) {\n"
            "    if ((root.markedKeys || []).length > 0) root.removeMarkedEntries()\n"
            "    else root.removeDisplayIndex(index)\n"
            "  }\n\n"
            "  function removeDisplayIndex(index) {\n"
            "    if (index < 0 || index >= displayModel.count) return\n\n"
            "    var row = displayModel.get(index)\n"
            "    root.history = ClipboardHistory.removeEntryAt(root.history, row.historyIndex)\n"
            '    root.markedKeys = (root.markedKeys || []).filter(function(key) { return key !== String(row.rowKey || "") })\n'
            "    root.saveHistory()\n",
        ),
        (
            "        mime: row.mime,\n"
            "        historyIndex: row.index\n",
            "        mime: row.mime,\n"
            "        rowKey: ClipboardHistory.entryKey(root.history[row.index] || {}),\n"
            "        historyIndex: row.index\n",
        ),
        (
            "  function setFilter(nextFilter) {\n"
            "    root.filterText = nextFilter\n"
            "    root.selectedIndex = 0\n",
            "  function setFilter(nextFilter) {\n"
            "    root.filterText = nextFilter\n"
            "    root.markedKeys = []\n"
            "    root.selectedIndex = 0\n",
        ),
        (
            "        Keys.onPressed: function(event) {\n",
            "        Keys.onReleased: function(event) {\n"
            "          if (event.key === Qt.Key_Delete) root.groupDeleteOnThisPress = false\n"
            "        }\n"
            "        Keys.onPressed: function(event) {\n",
        ),
        (
            "          } else if (event.key === Qt.Key_Delete) {\n"
            "            if (event.modifiers & Qt.ShiftModifier) root.requestClearHistory()\n"
            "            else root.removeDisplayIndex(root.selectedIndex)\n"
            "            event.accepted = true\n",
            "          } else if (event.key === Qt.Key_Space && (event.modifiers & Qt.ControlModifier)) {\n"
            "            if (root.cursorActive && root.selectedIndex < displayModel.count) root.toggleMarked(root.selectedIndex)\n"
            "            event.accepted = true\n"
            "          } else if (event.key === Qt.Key_Delete) {\n"
            "            if (event.modifiers & Qt.ShiftModifier) root.requestClearHistory()\n"
            "            else if (event.isAutoRepeat && root.groupDeleteOnThisPress) {\n"
            "              // Ignore repeats once the marked group has been removed by this press.\n"
            "            } else {\n"
            "              root.groupDeleteOnThisPress = (root.markedKeys || []).length > 0\n"
            "              root.deleteAt(root.selectedIndex)\n"
            "            }\n"
            "            event.accepted = true\n",
        ),
        (
            "                  required property string previewImage\n\n"
            "                  readonly property bool hasCursor: root.cursorActive && index === root.selectedIndex\n\n"
            "                  width: ListView.view.width\n"
            "                  height: root.rowHeight\n"
            "                  radius: root.cornerRadius\n"
            '                  color: hasCursor ? root.selectedBackground : "transparent"\n'
            "                  fillGradient: hasCursor ? Commons.Color.menu.selectedBackgroundGradient : null\n\n"
            "                  Row {\n"
            "                    anchors.fill: parent\n"
            "                    anchors.leftMargin: Style.space(12)\n",
            "                  required property string previewImage\n"
            "                  required property string rowKey\n\n"
            "                  readonly property bool hasCursor: root.cursorActive && index === root.selectedIndex\n"
            "                  readonly property bool marked: root.markedKeys.indexOf(rowKey) !== -1\n\n"
            "                  width: ListView.view.width\n"
            "                  height: root.rowHeight\n"
            "                  radius: root.cornerRadius\n"
            '                  color: hasCursor || marked ? root.selectedBackground : "transparent"\n'
            "                  fillGradient: hasCursor || marked ? Commons.Color.menu.selectedBackgroundGradient : null\n\n"
            "                  Text {\n"
            "                    visible: row.marked\n"
            "                    anchors.left: parent.left\n"
            "                    anchors.leftMargin: Style.space(10)\n"
            "                    anchors.verticalCenter: parent.verticalCenter\n"
            '                    text: "󰄬"\n'
            "                    color: root.selectedText\n"
            "                    font.family: root.fontFamily\n"
            "                    font.pixelSize: Style.font.body\n"
            "                  }\n\n"
            "                  Row {\n"
            "                    anchors.fill: parent\n"
            "                    anchors.leftMargin: row.marked ? Style.space(30) : Style.space(12)\n",
        ),
        (
            "                    onClicked: {\n"
            "                      root.cursorActive = true\n"
            "                      root.selectedIndex = row.index\n"
            "                      root.activateIndex(row.index)\n"
            "                    }\n",
            "                    onClicked: function(mouse) {\n"
            "                      root.cursorActive = true\n"
            "                      root.selectedIndex = row.index\n"
            "                      if (mouse.modifiers & Qt.ControlModifier) root.toggleMarked(row.index)\n"
            "                      else root.activateIndex(row.index)\n"
            "                    }\n",
        ),
    ],
    "property var markedKeys:",
)
