#!/usr/bin/env bash
# Appearance > Cursor menu provider: curated rows plus current/custom cursor,
# set through hexciri-cursors, with live Quickshell menu loading when Wayland
# is available.
# Usage: theme-cursor-menu-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: theme-cursor-menu-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"

fail() { echo "FAIL: $*" >&2; exit 1; }

node - "$FORK_OUT" <<'JS' || fail "Appearance > Cursor menu provider check failed"
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const root = process.argv[2]
const model = require(path.join(root, 'shell/plugins/menu/MenuModel.js'))
const raw = fs.readFileSync(path.join(root, 'default/hexciri/hexciri-menu.jsonc'), 'utf8')
const rows = model.parseMenuJsonc(raw)
const entry = rows.find(row => row.id === 'appearance.cursor')
assert(entry && entry.kind === 'menu' && entry.label === 'Cursor', 'appearance.cursor submenu missing')
assert(entry.providerSpec, 'appearance.cursor provider missing')
assert.equal(entry.providerSpec.command, 'hexciri-cursors menu')
assert.equal(entry.providerSpec.action, 'hexciri-cursors set')
assert.equal(entry.providerSpec.volatile, true)
const i18n = JSON.parse(fs.readFileSync(path.join(root, 'default/i18n/en/menu.json'), 'utf8'))
assert.equal(i18n['appearance.cursor'].label, 'Cursor')
JS

if ! command -v quickshell >/dev/null 2>&1; then
  echo "Cursor menu live test skipped (quickshell not installed); static checks passed"
  exit 0
fi
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  echo "Cursor menu live test skipped (no WAYLAND_DISPLAY); static checks passed"
  exit 0
fi
RUNTIME="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
case "${WAYLAND_DISPLAY:-}" in
  /*) WSOCK="$WAYLAND_DISPLAY" ;;
  *)  WSOCK="$RUNTIME/$WAYLAND_DISPLAY" ;;
esac
if [ ! -e "$WSOCK" ]; then
  echo "Cursor menu live test skipped (Wayland socket missing: $WSOCK); static checks passed"
  exit 0
fi

TMP="$(mktemp -d)"
cleanup() {
  if [ -n "${QPID:-}" ]; then kill "$QPID" 2>/dev/null || true; wait "$QPID" 2>/dev/null || true; fi
  rm -rf "$TMP"
}
trap cleanup EXIT
mkdir -p "$TMP/config" "$TMP/home/.local/state/hexciri/current/theme" \
  "$TMP/home/.local/bin" "$TMP/home/.icons/Future-dark-cursors/cursors" \
  "$TMP/home/.config/hexciri" "$TMP/state"
cp -a "$FORK_OUT/shell/plugins/menu" "$TMP/config/menu"
ln -s "$FORK_OUT/shell/Commons" "$TMP/config/Commons"
ln -s "$FORK_OUT/shell/Ui" "$TMP/config/Ui"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$TMP/home/.local/state/hexciri/current/theme/colors.toml"
printf 'Future-dark-cursors\n' > "$TMP/home/.local/state/hexciri/current/cursors.name"
printf '[Icon Theme]\nName=Future-dark Cursors\n' > "$TMP/home/.icons/Future-dark-cursors/index.theme"
printf 'Xcur' > "$TMP/home/.icons/Future-dark-cursors/cursors/default"
cat > "$TMP/home/.local/bin/hexciri-cursors" <<EOF
#!/bin/sh
HEXCIRI_PATH="$FORK_OUT" exec "$FORK_OUT/bin/hexciri-cursors" "\$@"
EOF
chmod +x "$TMP/home/.local/bin/hexciri-cursors"

cat > "$TMP/config/shell.qml" <<QML
import QtQuick
import Quickshell
import Quickshell.Io
import "menu"

ShellRoot {
  id: root
  property bool started: false
  property bool rowsVerified: false
  property bool actionSent: false

  Menu {
    id: menu
    omarchyPath: "$FORK_OUT"
  }

  Process {
    id: choiceReader
    command: ["cat", "$TMP/home/.local/state/hexciri/current/cursors.name"]
    stdout: StdioCollector {
      onStreamFinished: {
        if (root.actionSent && text.trim() === "tint") {
          console.log("CURSOR_MENU_LIVE_OK")
          root.actionSent = false
          checkTimer.stop()
        }
      }
    }
  }

  Timer {
    interval: 150
    repeat: true
    running: root.actionSent
    onTriggered: if (!choiceReader.running) choiceReader.running = true
  }

  Timer {
    id: checkTimer
    interval: 100
    repeat: true
    running: true
    onTriggered: {
      if (!root.started && menu.item("appearance.cursor")) {
        root.started = true
        menu.open(JSON.stringify({ menu: "appearance.cursor" }))
        menu.opened = false
        return
      }
      if (root.started && !root.rowsVerified && menu.item("appearance.cursor.kite")) {
        var rows = []
        for (var i = 0; i < menu.itemOrder.length; i++) {
          var entry = menu.item(menu.itemOrder[i])
          if (entry && entry.parent === "appearance.cursor") rows.push(entry)
        }
        var labels = rows.map(function(row) { return row.label })
        var expected = ["Kite", "Tint", "Tint Arc", "Tint Tail", "Current: Future Dark Cursors"]
        var actions = [
          "hexciri-cursors set 'kite'",
          "hexciri-cursors set 'tint'",
          "hexciri-cursors set 'tint-arc'",
          "hexciri-cursors set 'tint-tail'",
          "hexciri-cursors set 'Future-dark-cursors'"
        ]
        var ok = JSON.stringify(labels) === JSON.stringify(expected)
        for (var j = 0; ok && j < rows.length; j++) ok = rows[j].action === actions[j]
        ok = ok && rows[4].icon === "✓"
        if (!ok) {
          console.log("CURSOR_MENU_LIVE_FAIL rows=" + JSON.stringify(rows.map(function(row) {
            return row.label + "|" + row.action + "|" + row.icon
          })))
          checkTimer.stop()
          return
        }
        root.rowsVerified = true
        root.actionSent = true
        menu.runAction(rows[1].action)
      }
    }
  }

  Timer {
    interval: 15000
    repeat: false
    running: true
    onTriggered: {
      if (!root.rowsVerified || root.actionSent)
        console.log("CURSOR_MENU_LIVE_FAIL timeout")
    }
  }
}
QML

LOG="$TMP/quickshell.log"
env HOME="$TMP/home" XDG_STATE_HOME="$TMP/state" HEXCIRI_PATH="$FORK_OUT" \
  HEXCIRI_THEME_HEADLESS=1 PATH="$FORK_OUT/bin:$PATH" \
  quickshell -p "$TMP/config" >"$LOG" 2>&1 &
QPID=$!
for _ in $(seq 1 200); do
  if grep -q 'CURSOR_MENU_LIVE_' "$LOG" 2>/dev/null; then break; fi
  if ! kill -0 "$QPID" 2>/dev/null; then break; fi
  sleep 0.1
done
kill "$QPID" 2>/dev/null || true
wait "$QPID" 2>/dev/null || true
QPID=""
if grep -Eq 'ReferenceError|is not defined|Cannot assign|Unable to assign|Failed to load configuration' "$LOG"; then
  cat "$LOG" >&2
  fail "Quickshell failed to load the menu fixture"
fi
grep -Fq 'CURSOR_MENU_LIVE_OK' "$LOG" || { cat "$LOG" >&2; fail "Appearance > Cursor live menu test failed"; }
[ "$(cat "$TMP/home/.local/state/hexciri/current/cursors.name")" = "tint" ] || fail "live menu action did not select Tint"
[ -f "$TMP/home/.icons/Future-dark-cursors/index.theme" ] || fail "live menu action removed the custom cursor"
echo "Cursor menu live QML provider/action passed"
