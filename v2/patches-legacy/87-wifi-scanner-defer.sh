#!/bin/bash
# Hexciri fork patch 87: defer the Wi-Fi scanner release until the network
# panel's close fade finishes, and skip redundant scannerEnabled writes
# (upstream PR #20399).
#
# What it does (upstream, verbatim except the rename noted below):
#   * shell/plugins/panels/network/Panel.qml only: setScannerEnabled()
#     skips the write when the device already has the requested value
#     (each write is a synchronous ~80-100 ms D-Bus call to
#     NetworkManager); otherPanelOpen() + releaseScanner() make the
#     release peer-aware across monitors (a closing panel on one monitor
#     no longer stops a scan another monitor's panel is still using);
#     onOpenedChanged defers the disable until the close fade finishes
#     (panel.onVisibleChanged) instead of disabling synchronously in the
#     close handler, and only releases at once when the panel is already
#     hidden; onOpenedChanged's open branch only scans when the scanner
#     is not already enabled; Component.onDestruction releases only when
#     no peer panel is open.
#
# This is a perf/correctness fix to the existing panel, NOT a new
# scanner: the panel, its WifiDevice and its scanner already ship.
#
# Adaptation notes (vs upstream verbatim):
#   * The upstream test hardcodes moduleName 'omarchy.network'; the
#     fork's installed moduleName is "hexciri.network" (verified
#     against the live fork at build time), and the patch itself does
#     not touch moduleName, so no rename was needed in the shipped
#     hunks. The sim harness below uses the fork value.
#   * The fork's onOpenedChanged close branch carries extra lines the
#     upstream hunk does not (scanRestart.stop() + the throughput-reset
#     block, from the #6605 deferral restore); the patch replaces only
#     the trailing setScannerEnabled(false) line, leaving those intact.
#   * No test-file edits: test/shell.d/network-test.sh is NOT in
#     FORK_OUT (test/ is not an extracted subset), and no existing patch
#     touches tests. The upstream assertions were re-run by hand against
#     the patched file in sim (node harness); see the README section.
#
# Standalone: bash v2/patches/87-wifi-scanner-defer.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the edited file is QML, not bash, so the
# end-of-patch check is qmllint when present (warning-only: it cannot
# resolve the qs.* imports outside the running shell). bash -n would
# fail on it by construction and is deliberately not used here.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "87-wifi-scanner-defer.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "87-wifi-scanner-defer.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. Panel.qml: skip redundant writes, peer-aware release, deferred disable ---
step "Deferring Wi-Fi scanner release in network Panel.qml"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 87 network Panel.qml edit failed"; }
import sys

fork = sys.argv[1]
panel = fork + "/shell/plugins/panels/network/Panel.qml"

SET_OLD = ("    if (scannerDevice)\n"
           "      scannerDevice.scannerEnabled = enabled\n"
           "  }\n")
SET_NEW = ("    if (scannerDevice && scannerDevice.scannerEnabled !== enabled)\n"
           "      scannerDevice.scannerEnabled = enabled\n"
           "  }\n"
           "\n"
           "  function otherPanelOpen() {\n"
           "    if (!bar || typeof bar.moduleWidgets !== \"function\") return false\n"
           "    var peers = bar.moduleWidgets(moduleName)\n"
           "    for (var i = 0; i < peers.length; i++)\n"
           "      if (peers[i] && peers[i] !== root && peers[i].opened === true) return true\n"
           "    return false\n"
           "  }\n"
           "\n"
           "  function releaseScanner() {\n"
           "    if (!scannerDevice) return\n"
           "    if (otherPanelOpen()) scannerDevice = null\n"
           "    else setScannerEnabled(false)\n"
           "  }\n")

DESTROY_OLD = ("  Component.onDestruction: {\n"
               "    if (scannerDevice) scannerDevice.scannerEnabled = false\n"
               "  }\n")
DESTROY_NEW = ("  Component.onDestruction: {\n"
               "    if (scannerDevice && !otherPanelOpen()) scannerDevice.scannerEnabled = false\n"
               "  }\n")

OPEN_OLD = "      refresh(true)\n"
OPEN_NEW = "      refresh(!(wifiDevice && wifiDevice.scannerEnabled))\n"

CLOSE_OLD = ("      internetPingPacketLoss = 0\n"
             "      setScannerEnabled(false)\n"
             "    }\n"
             "  }\n")
CLOSE_NEW = ("      internetPingPacketLoss = 0\n"
             "      // Quickshell's WifiDevice.scannerEnabled write is synchronous on D-Bus\n"
             "      // (~80-100ms), so wait for KeyboardPanel's close fade to finish\n"
             "      // (panel.onVisibleChanged) before releasing it; release now only if the\n"
             "      // panel is already hidden.\n"
             "      if (!panel.visible) releaseScanner()\n"
             "    }\n"
             "  }\n")

LOADER_OLD = ("    open: root.opened\n"
              "    focusTarget: panel.loadedContent\n")
LOADER_NEW = ("    open: root.opened\n"
              "    onVisibleChanged: if (!visible && !root.opened) root.releaseScanner()\n"
              "    focusTarget: panel.loadedContent\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(panel) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: shell/plugins/panels/network/Panel.qml not in fork output, scanner defer skipped")
    sys.exit(0)

if "function releaseScanner()" in raw:
    print("network Panel.qml scanner defer already present, skipping")
else:
    for name, anchor in (("setScannerEnabled body", SET_OLD),
                         ("Component.onDestruction", DESTROY_OLD),
                         ("onOpenedChanged open refresh", OPEN_OLD),
                         ("onOpenedChanged close branch", CLOSE_OLD),
                         ("KeyboardPanel open", LOADER_OLD)):
        if raw.count(anchor) != 1:
            _die('network Panel.qml anchor %s occurs %d times, want exactly 1' % (name, raw.count(anchor)))
    if 'moduleName: "hexciri.network"' not in raw:
        _die('network Panel.qml moduleName is not "hexciri.network", refusing to patch against an unexpected rename state')
    raw = raw.replace(SET_OLD, SET_NEW, 1)
    raw = raw.replace(DESTROY_OLD, DESTROY_NEW, 1)
    raw = raw.replace(OPEN_OLD, OPEN_NEW, 1)
    raw = raw.replace(CLOSE_OLD, CLOSE_NEW, 1)
    raw = raw.replace(LOADER_OLD, LOADER_NEW, 1)
    with open(panel, "w") as f:
        f.write(raw)
    print("patched: network Panel.qml scanner defer added")

with open(panel) as f:
    raw = f.read()
for needle in ("scannerDevice.scannerEnabled !== enabled",
               "function otherPanelOpen()",
               "function releaseScanner()",
               "if (scannerDevice && !otherPanelOpen()) scannerDevice.scannerEnabled = false",
               "refresh(!(wifiDevice && wifiDevice.scannerEnabled))",
               "if (!panel.visible) releaseScanner()",
               "onVisibleChanged: if (!visible && !root.opened) root.releaseScanner()"):
    if raw.count(needle) != 1:
        _die('patched network Panel.qml lacks %r exactly once (%d)' % (needle, raw.count(needle)))
if 'moduleName: "hexciri.network"' not in raw:
    _die('patched network Panel.qml lost moduleName "hexciri.network"')
print("network Panel.qml edit verified (redundant-write skip + peer-aware release + deferred disable)")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. The edited file must still parse ---
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$FORK_OUT/shell/plugins/panels/network/Panel.qml" || warn "qmllint reported issues on patched network Panel.qml (missing Quickshell imports also trip it; see output above)"
else
  warn "qmllint not found, skipping QML parse check"
fi

printf 'wifi scanner defer patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 87: Wi-Fi scanner release deferred past the close fade, redundant scannerEnabled writes skipped (PR #20399)"
