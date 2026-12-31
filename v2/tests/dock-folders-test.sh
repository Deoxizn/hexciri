#!/usr/bin/env bash
# Dock folder containers: model, config path/shape, CRUD/IPC, QML load.
# Usage: dock-folders-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: dock-folders-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
DOCK="$FORK_OUT/shell/plugins/dock"

fail() { echo "FAIL: $*" >&2; exit 1; }

for f in Dock.qml DockWindow.qml DockModel.js FolderIcon.qml FolderPopover.qml FOLDERS-LICENSE; do
  [ -f "$DOCK/$f" ] || fail "missing shell/plugins/dock/$f"
done

if grep -rn 'omarchy\|Omarchy' \
  "$DOCK/Dock.qml" "$DOCK/DockWindow.qml" "$DOCK/DockModel.js" \
  "$DOCK/FolderIcon.qml" "$DOCK/FolderPopover.qml" 2>/dev/null | grep -q .; then
  fail "omarchy name leaked into dock folder files"
fi
grep -Fq 'Quickshell.env("HOME") + "/.config/hexciri/dock-folders.json"' "$DOCK/Dock.qml" \
  || fail "dock folders config path missing"
grep -Fq 'target: "hexciri.dock"' "$DOCK/Dock.qml" || fail "hexciri.dock IPC target missing"
for fn in reloadFolders openFolder closeFolder toggleFolder; do
  grep -Fq "function $fn(" "$DOCK/Dock.qml" || fail "folder IPC $fn missing"
done
grep -Fq 'id: folderPopover' "$DOCK/DockWindow.qml" || fail "FolderPopover instance missing"
grep -Fq 'FolderIcon {' "$DOCK/DockWindow.qml" || fail "FolderIcon slot rendering missing"
grep -Fq 'texture: Border.texture("popups")' "$DOCK/FolderPopover.qml" \
  || fail "FolderPopover popup texture missing"
grep -Fq 'Border.surfaceSpec("popups"' "$DOCK/FolderPopover.qml" \
  || fail "FolderPopover popup border token missing"
grep -Fq 'Commons.Color.popups.background' "$DOCK/FolderPopover.qml" \
  || fail "FolderPopover popup color token missing"
if grep -En '(^|[^.A-Za-z])Color\.' "$DOCK/FolderIcon.qml" "$DOCK/FolderPopover.qml" | grep -v 'Commons.Color\.' | grep -q .; then
  fail "bare Color reference in folder QML"
fi

for q in "$DOCK/Dock.qml" "$DOCK/DockWindow.qml" "$DOCK/FolderIcon.qml" "$DOCK/FolderPopover.qml"; do
  o=$(tr -cd '{' < "$q" | wc -c)
  c=$(tr -cd '}' < "$q" | wc -c)
  [ "$o" = "$c" ] || fail "unbalanced braces in $q ($o open, $c close)"
done

node - "$DOCK/DockModel.js" <<'JS' || fail "DockModel folder tests failed"
const assert = require('node:assert/strict')
const fs = require('node:fs')
let source = fs.readFileSync(process.argv[2], 'utf8').replace(/^\.pragma library\s*/m, '')
const moduleObj = { exports: {} }
new Function('module', 'exports', source)(moduleObj, moduleObj.exports)
const m = moduleObj.exports

assert.equal(typeof m.fullscreenMode, 'function', 'fullscreenMode must remain exported')
assert.equal(m.normalizeId('firefox.desktop'), 'firefox')
assert.equal(m.FOLDER_PREFIX, 'folder:')
assert.equal(m.folderKey('Browsers!'), 'folder:browsers')
assert.equal(m.folderKey(''), '')
assert.equal(m.isFolderKey('folder:browsers'), true)
assert.equal(m.isFolderKey('folder:'), false)
assert.equal(m.folderIdFromKey('folder:browsers'), 'browsers')
assert.equal(m.sanitizeFolderName('  Bad\u0007  Name  '), 'Bad Name')
assert.deepEqual(m.pinnedIds({ pinned: ['folder:browsers', 'firefox.desktop', 'folder:browsers'] }), ['folder:browsers', 'firefox'])

assert.deepEqual(m.parseFolders('not json'), [])
const parsed = m.parseFolders(JSON.stringify({ folders: [
  { id: 'Browsers', name: ' Browsers ', apps: ['firefox.desktop', 'folder:nested', 'firefox', 'brave'] },
  { id: 'browsers', name: 'Duplicate', apps: ['zed'] },
  { id: 'tools', name: '', apps: [] }
] }))
assert.deepEqual(parsed, [
  { id: 'browsers', name: 'Browsers', apps: ['firefox', 'brave'] },
  { id: 'tools', name: 'tools', apps: [] }
])
const many = Array.from({ length: 40 }, (_, i) => ({ id: 'f' + i, name: 'F' + i, apps: Array.from({ length: 80 }, (_, j) => 'a' + j) }))
const capped = m.parseFolders(JSON.stringify({ folders: many }))
assert.equal(capped.length, 32)
assert.equal(capped[0].apps.length, 64)
const unique = m.uniqueFolderId('Browsers', [{ id: 'browsers' }])
assert.equal(unique, 'browsers-2')

const folders = [
  { id: 'web', name: 'Web', apps: ['firefox', 'brave'] },
  { id: 'work', name: 'Work', apps: ['zed'] }
]
const pins = ['folder:web', 'firefox', 'brave', 'folder:work', 'zed', 'spotify', 'folder:missing']
const windows = [
  { key: 'firefox', hasEntry: true, workspaceId: 1, minimized: false },
  { key: 'brave', hasEntry: true, workspaceId: 1, minimized: false },
  { key: 'zed', hasEntry: true, workspaceId: 1, minimized: false },
  { key: 'spotify', hasEntry: true, workspaceId: 1, minimized: false },
  { key: 'calc', hasEntry: true, workspaceId: 1, minimized: false }
]
const items = m.buildItemsWithFolders(pins, windows, folders)
const byKey = Object.fromEntries(items.map(item => [item.key, item]))
assert.equal(byKey['folder:web'].isFolder, true)
assert.equal(byKey['folder:web'].apps, undefined)
assert.deepEqual(byKey['folder:web'].folder, folders[0])
assert.deepEqual(byKey['folder:web'].windows.map(w => w.key), ['firefox', 'brave'])
assert.equal(byKey['firefox'], undefined, 'app moved into folder must not get a separate slot')
assert.equal(byKey['zed'], undefined, 'app moved into a pinned folder must not get a separate slot')
assert.deepEqual(byKey['folder:work'].windows.map(w => w.key), ['zed'])
assert.equal(byKey['folder:missing'], undefined, 'missing folder definition must not render')
assert.equal(byKey['spotify'].pinned, true)
assert.equal(byKey['calc'].pinned, false)
assert.equal(byKey['calc'].windows.length, 1)
assert.equal(m.dividedAt(items, items.findIndex(item => item.key === 'calc')), true)
assert.deepEqual(m.buildItems(['firefox'], windows.filter(w => w.key === 'spotify')).map(i => i.key), ['firefox', 'spotify'])
console.log('DockModel folder model validated')
JS

# Live Quickshell load + folder CRUD when a Wayland session and the final
# theme surface primitives (unit 231) are available.
if ! grep -Fq 'function texture(section)' "$FORK_OUT/shell/Commons/Border.qml" ||
   ! grep -Fq 'property var texture: null' "$FORK_OUT/shell/Ui/BorderSurface.qml"; then
  echo "Dock folder live QML load skipped (theme surface texture primitives not applied yet); static checks passed"
  exit 0
fi
if ! command -v quickshell >/dev/null 2>&1; then
  echo "Dock folder QML load skipped (quickshell not installed); static checks passed"
  exit 0
fi
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  echo "Dock folder QML load skipped (no WAYLAND_DISPLAY); static checks passed"
  exit 0
fi
RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
case "${WAYLAND_DISPLAY:-}" in
  /*) WSOCK="$WAYLAND_DISPLAY" ;;
  *)  WSOCK="$RUNTIME/$WAYLAND_DISPLAY" ;;
esac
if [ ! -e "$WSOCK" ]; then
  echo "Dock folder QML load skipped (Wayland socket missing: $WSOCK); static checks passed"
  exit 0
fi

TMP="$(mktemp -d)"
cleanup() {
  if [ -n "${QPID:-}" ]; then kill "$QPID" 2>/dev/null || true; wait "$QPID" 2>/dev/null || true; fi
  rm -rf "$TMP"
}
trap cleanup EXIT
mkdir -p "$TMP/config" "$TMP/home/.config/hexciri" "$TMP/state" "$TMP/bin"
ln -s "$FORK_OUT/shell/Commons" "$TMP/config/Commons"
ln -s "$FORK_OUT/shell/Ui" "$TMP/config/Ui"
ln -s "$FORK_OUT/shell/plugins" "$TMP/config/plugins"
cat > "$TMP/bin/hexciri-dock" <<'STUB'
#!/bin/sh
exit 0
STUB
cat > "$TMP/bin/hexciri-hyprland-workspace-layout-current" <<'STUB'
#!/bin/sh
echo dwindle
STUB
chmod +x "$TMP/bin/hexciri-dock" "$TMP/bin/hexciri-hyprland-workspace-layout-current"
cat > "$TMP/home/.config/hexciri/dock-folders.json" <<'JSON'
{"folders":[{"id":"browsers","name":"Browsers","apps":[]}]}
JSON
cat > "$TMP/config/shell.qml" <<'QML'
import QtQuick
import Quickshell
import qs.Commons
import "plugins/dock"

ShellRoot {
  id: root
  property bool passed: false
  property string detail: ""

  property var mockShell: QtObject {
    property var shellConfig: ({ dock: { position: "bottom", visibility: "off", background: "auto", pinned: ["folder:browsers"] } })
    property var defaultsConfig: ({ dock: { pinned: ["folder:browsers"] } })
    property var appLibrary: null
    function hide() {}
  }

  Dock {
    id: dock
    shell: root.mockShell
  }

  Timer {
    interval: 400
    repeat: false
    running: true
    onTriggered: {
      try {
        if (dock.folders.length !== 1 || dock.folders[0].id !== "browsers") throw new Error("folder config did not load")
        var folderKey = "folder:browsers"
        var folderItem = dock.itemFor(folderKey)
        if (!dock.isFolderItem(folderItem)) throw new Error("pinned folder slot missing")
        if (!dock.renameFolder(folderKey, "Web")) throw new Error("rename failed")
        if (dock.folders[0].name !== "Web") throw new Error("rename not saved")
        var entries = DesktopEntries.applications.values
        if (!entries || entries.length === 0) throw new Error("no desktop entries")
        var appId = String(entries[0].id)
        if (!dock.addAppToFolder(folderKey, appId)) throw new Error("add app failed")
        if (dock.folders[0].apps.indexOf(appId) < 0 && dock.folders[0].apps.indexOf(appId.replace(/\.desktop$/, "")) < 0) throw new Error("app not in folder")
        if (dock.installedAppsForFolder(dock.folders[0]).length < 1) throw new Error("installed folder app missing")
        if (!dock.removeAppFromFolder(folderKey, appId, true)) throw new Error("remove app failed")
        if (dock.folders[0].apps.length !== 0) throw new Error("app not removed")
        var key = dock.createFolder("Live Folder", [appId])
        if (key !== "folder:live-folder" || dock.folders.length !== 2) throw new Error("create folder failed")
        if (dock.pendingPins.indexOf(key) < 0) throw new Error("new folder not pinned")
        if (!dock.deleteFolder(key) || dock.folders.length !== 1) throw new Error("delete folder failed")
        if (!dock.ungroupFolder(folderKey) || dock.folders.length !== 0) throw new Error("ungroup failed")
        if (dock.pendingPins.indexOf(folderKey) >= 0) throw new Error("ungrouped folder stayed pinned")
        root.passed = true
      } catch (e) {
        root.passed = false
        root.detail = String(e)
      }
      console.log(root.passed ? "DOCK_FOLDERS_LIVE_OK" : "DOCK_FOLDERS_LIVE_FAIL " + root.detail)
    }
  }
}
QML
LOG="$TMP/quickshell.log"
PATH="$TMP/bin:$PATH" HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" quickshell -p "$TMP/config" >"$LOG" 2>&1 &
QPID=$!
for _ in $(seq 1 120); do
  if grep -q 'DOCK_FOLDERS_LIVE_' "$LOG" 2>/dev/null; then break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then break; fi
  sleep 0.1
done
# Let the final atomic FileView write land before stopping the test shell.
sleep 0.2
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
QPID=""
if grep -Eq 'Failed to load configuration|Type .* unavailable|ReferenceError|is not a type|Cannot assign|Unable to assign|Cannot read property|is not defined' "$LOG"; then
  cat "$LOG" >&2
  fail "Quickshell failed to load the dock folder QML"
fi
grep -Fq 'DOCK_FOLDERS_LIVE_OK' "$LOG" || { cat "$LOG" >&2; fail "dock folder live CRUD test failed"; }
grep -Fq '"folders": []' "$TMP/home/.config/hexciri/dock-folders.json" || fail "dock-folders.json did not persist final empty folder list"
echo "Dock folder live QML load and CRUD passed"
