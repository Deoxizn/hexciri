#!/usr/bin/env bash
# Hexciri fork patch 120: clear-bar cluster (upstream #20536, #20591,
# #20624, #20654, #20671, #20904, #21089, 2026-11-28..2026-12-01).
# Upstream (basecamp/omarchy, quattro branch, range 1da3ffd..8b52200e):
#   172e4706c #20536 Start a clear bar clear
#   b1f3bafd0 #20591 Lift a clear bar's text until it reads over the wallpaper
#   95a1c3475 #20671 Add soft mist behind clear bar on low-contrast wallpapers
#   360230899 #20654 Default missing bar.background to none instead of opaque
#   d306dcd27 #20624 Default new installs to a transparent menu bar
#   505ba4ad3 #20904 Fill the bar in behind the Quake console
#   5d790126a #21089 Mist a clear bar for speckle behind its widgets, and
#                     hold it through switches (EdgeMist)
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries.
#
# What the seven commits do, in order:
#   #20536: a bar set to no background goes clear at once at startup, in
#     the theme's text color until its own arrives, instead of flashing
#     solid for a second (new `starting` property + 3s timer).
#   #20591: a clear bar's text is lifted toward white or black until it
#     reaches 7:1 over the wallpaper (legible() in omarchy-bar-text-color).
#     SUPERSEDED in this same cluster by #20671, which replaces the lift
#     with a pick-one-theme-color-or-mist contract: the lift code is not
#     in the final file, and this patch ports the final state only.
#   #20671: soft mist behind a clear bar when neither theme color holds
#     readable contrast over the strip (prime-grid point sampling instead
#     of a 1x1 mean, "mist" answer, BarMistPanel gradient on the bottom
#     layer, glassy cleared when mist is on).
#   #20654: a shell.json that omits bar.background falls back to "none"
#     (clear) instead of "opaque"; explicit legacy bar.transparent:
#     false still reads as opaque (bin/omarchy-bar + Bar.qml look).
#   #20624: new installs default to a transparent menu bar: shipped
#     shell.json, shell.qml fallback and Bar.qml fallbackBarConfig all
#     say background "none", plus the bar README example.
#   #20904: while the Quake console is down, every screen's bar fills
#     with the theme background on the console's slide timing and its
#     text goes back to the theme color (consoleBlend, noteSpecial on
#     activespecial events, fill Rectangle in the bar strip).
#   #21089: the mist also covers speckle right behind widgets (the bar
#     reports its widget spans to omarchy-bar-text-color, --spans), the
#     mist and text color hold through background/theme switches (sample
#     key + settle), the mist becomes a shared EdgeMist component (also
#     drawn by the switch cover in BackgroundIntro.qml), and the bar
#     fades its colors once (Util.mix, WidgetButton activeBlend, media
#     dim) instead of every label fading on top.
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * Pin predates the cluster: the fork pin 94a8c3c (2026-11-23) is
#     before all seven commits, so none of this is in the fork yet.
#     The sim proves the patched files differ from the pin only by
#     this cluster's hunks (plus the prior fork patches listed below).
#   * #20904 activespecial branch, adapted: upstream's hunk lands in a
#     handler reshaped by #19897 (not in this cluster, not ported),
#     which the pin does not have. The pin's handler only refreshes on
#     "fullscreen"; this patch adds the "activespecial" branch to that
#     handler with upstream's exact noteSpecial lines, keeping the
#     fullscreen behaviour byte-identical.
#   * #21089 BackgroundIntro wrap, adapted: the pin's outgoingFrame has
#     no `cache: false` line (that is #20610, not in this cluster, not
#     ported) and carries opacity + layer.* on the Image itself. The
#     wrap moves those to the new `outgoing` Item exactly as upstream
#     does; the Image keeps the rest of the pin's lines verbatim.
#   * #21089 Util.mix lands before the alpha() comment: the pin has no
#     wheelScroll() above it (that is #20560, not in this cluster).
#   * #20671/#21089 bar-text-color: the final file is the pin file with
#     the three commits applied in order, so it matches the upstream
#     post-cluster file byte for byte (only cluster commits touched it
#     between the pin and 8b52200e). The "# omarchy:" marker lines stay:
#     the rename map has no omarchy: rule (patch 118 precedent).
#   * The dock's mist (#21098) is NOT in this cluster: it reworks the
#     dock, not the bar, and is not ported here.
#   * NOT ported (no FORK_OUT home): the docs/omarchy-shell.md and
#     manual/05-the-top-bar.md background lines and the #21089
#     debugBarWidgetSpans docs row (docs/ and manual/ are not in
#     FORK_OUT, patch 117/118 precedent); test/shell.d/* changes in
#     #20591, #20654, #20671, #20624, #21089 (test/ is not in FORK_OUT,
#     patch 61 precedent). bin/omarchy-bar keeps its other two
#     in-range changes out: the echo removals (#21552) and the
#     omarchy-runs-* rename (#20985) are not in this cluster.
#   * No install.sh placement step is needed: every file edited here is
#     under shell/, bin/ (allowed list: bar, bar-text-color) or
#     config/shell.json, which the installer copies wholesale (patch 61
#     precedent). The new shell/Ui/EdgeMist.qml lands with shell/.
#
# REWORK vs earlier fork patches (checked 2026-12-04 across all live
# patch files):
#   * Patch 04 (WidgetButton pressed forwards click modifiers) and patch
#     61 (bar indicator tooltips: per-item hover reporting, onDestruction
#     release) both touch shell/Ui/WidgetButton.qml, in regions disjoint
#     from this patch's label-fade hunk (activeBlend). This patch does
#     not touch their lines, and the sim applies 04 + 61 first (61 needs
#     20 then 23 first for its indicator-id validation), then this
#     patch, and validates their markers survive.
#   * Patch 57 (shell jemalloc follow-up) touches shell/Commons/Util.qml
#     (MALLOC_CONF scrub in execDetached/execArgv), disjoint from the
#     Util.mix insert. The sim applies 57 first and validates the scrub
#     survives.
#   * Patch 03 (dock pinned list) rewrote config/shell.json once via
#     json.dump; this patch edits the same file with json.load/dump, so
#     its format is whatever 03 left, and the dock pins are validated
#     intact after the edit.
#   * Patch 83 (qml defer-unplaced) touches shell/shell.qml around
#     lines 192/413 at the pin; this patch's shell.qml hunks are the
#     default-bar background (line 51) and debugBarWidgetSpans (after
#     debugBarGeometry, near EOF). Disjoint; no live patch file
#     contains either anchor text (checked 2026-12-04), so the sim
#     does not need the 58/83 chain (83 itself needs 58 first, and 58
#     needs 24's cleanup block). The same anchor grep covers patches
#     02/24/58/59.
#   * No other live patch touches Bar.qml, hexciri-bar,
#     hexciri-bar-text-color, BackgroundIntro.qml, media/BarWidget.qml,
#     qmldir, EdgeMist.qml or the bar README.
#
# This patch edits FORK_OUT/config/shell.json (bar.background "none"),
# FORK_OUT/shell/plugins/bar/Bar.qml (clear-bar defaults, starting,
# mist, Quake fill, widget spans, settle), FORK_OUT/shell/shell.qml
# (default background "none", debugBarWidgetSpans),
# FORK_OUT/shell/Commons/Util.qml (Util.mix),
# FORK_OUT/shell/Ui/WidgetButton.qml (activeBlend fade),
# FORK_OUT/shell/Ui/qmldir + FORK_OUT/shell/Ui/EdgeMist.qml (new),
# FORK_OUT/shell/plugins/services/media/BarWidget.qml (dim fade),
# FORK_OUT/shell/services/BackgroundIntro.qml (cover mist),
# FORK_OUT/bin/hexciri-bar (missing-background default),
# FORK_OUT/bin/hexciri-bar-text-color (mist + spans sampling),
# FORK_OUT/shell/plugins/bar/README.md (example background "none").
# Hunks are applied bottom-to-top per file, so no replacement disturbs
# a later anchor. Edits are written atomically (temp file in the same
# directory + rename, mode preserved; new files created with their final
# mode), like patch 112 does for install.sh and patch 118 does for its
# files. On a tree that already matches the upstream post-commit lines
# it is a no-op. A present file whose anchors drifted dies loud, so a
# real upstream drift fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/120-clear-bar.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-120/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream files (with the fork rename
# map applied, then patches 03/04/20/23/57/61 applied first, as MANIFEST
# order requires), and checks the changed lines match the upstream
# post-commit (8b52200e) content for this cluster's hunks, a second run
# is a no-op, and a drifted tree dies nonzero. Patches 02/24/58/59/83
# also touch shell.qml, but in disjoint regions (their anchors are the
# execArgv call, service loading, lazy widgets, services-first handler
# and the deferral block at pin lines 192/413; this patch's shell.qml
# hunks are the default-bar background at line 51 and
# debugBarWidgetSpans after debugBarGeometry near EOF): no live patch
# file contains either anchor text (checked 2026-12-04). No QML
# toolchain on the VM, so byte-identity with the upstream post-commit
# lines is the check (same as patches 115/116/117/118).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "120-clear-bar.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "120-clear-bar.sh: $1" >&2; exit 1; }
CHANGED=0


# --- config/shell.json: default the bar background to "none" (#20624) ---
# JSON edit, not a text anchor: patch 03 already rewrote this file
# once via json.dump, so its exact formatting is whatever 03 left.
step "Defaulting the shipped bar background to none (upstream #20624)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 config/shell.json edit failed"; }
import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/config/shell.json"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        cfg = json.load(f)
except FileNotFoundError:
    _die("%s not found in fork output" % target)
except ValueError as e:
    _die("%s does not parse: %s" % (target, e))

bar = cfg.get("bar")
if not isinstance(bar, dict):
    _die("config/shell.json has no bar object, live file drifted")
if bar.get("background") == "none":
    print("config/shell.json already present, skipping")
    sys.exit(0)
if "background" not in bar:
    _die("config/shell.json bar has no background key, live file drifted")
bar["background"] = "none"
_atomic_write(target, json.dumps(cfg, indent=2) + "\n")
with open(target, encoding="utf-8") as f:
    after = json.load(f)
if after.get("bar", {}).get("background") != "none":
    _die("config/shell.json background is not none after edit")
# Patch 03 dock pins must survive the rewrite.
pins = ['io.github.lgse.Strata', 'spotify', 'brave-origin', 'dev.zed.Zed', 'kitty']
if after.get("dock", {}).get("pinned") != pins:
    _die("config/shell.json dock pins lost in the rewrite")
print("patched: config/shell.json bar background is none")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/bar/Bar.qml ---
step "Clear-bar behaviour in Bar.qml (upstream #20536, #20591, #20624, #20654, #20671, #20904, #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/plugins/bar/Bar.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/bar/Bar.qml"

# hunk 1 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property string omarchyConfigDir: home + "/.config/hexciri"
OLD_0 = r"""  property string omarchyConfigDir: home + "/.config/hexciri"
  property var fallbackBarConfig: ({
    position: "top",
    background: "opaque",
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
"""

NEW_0 = r"""  property string omarchyConfigDir: home + "/.config/hexciri"
  property var fallbackBarConfig: ({
    position: "top",
    background: "none",
    layout: { left: [], centerBegin: [], center: [], centerEnd: [], right: [] }
  })
  property var layoutConfig: fallbackBarConfig.layout
"""

# hunk 2 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property bool requestedTransparent: false
OLD_1 = r"""  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // A see-through bar that Hyprland blurs behind (the bar-glassy toggle), so
  // its theme background stays faintly. A transparent bar wins over it.
  property bool glassy: false
"""

NEW_1 = r"""  property bool requestedTransparent: false
  property bool useTransparentForeground: false
  property bool transparent: false
  // A soft edge gradient behind a clear bar when the wallpaper strip cannot
  // hold readable contrast on its own, matching the dock's mist.
  property bool barMist: false
  // The shell has just started. A bar going clear at runtime keeps its
  // background until its text color is known, but at startup there is no bar
  // on screen to keep: holding the background there shows a solid bar for the
  // second the color takes, then drops it. So a starting bar goes clear at
  // once, in the theme's text color until its own arrives.
  property bool starting: true
  // A see-through bar that Hyprland blurs behind (the bar-glassy toggle), so
  // its theme background stays faintly. A transparent bar wins over it.
  property bool glassy: false
"""

# hunk 3 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): property color themeContrastForeground: Commons.Color.background
OLD_2 = r"""  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  property color barForeground: useTransparentForeground ? transparentForeground : themeForeground
  property bool foregroundAnimationEnabled: true
  property color background: Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(background.r, background.g, background.b, Math.min(background.a, 0.35))
  property color urgent: Commons.Color.bar.active
"""

NEW_2 = r"""  property color themeContrastForeground: Commons.Color.background
  property color transparentForeground: Commons.Color.bar.text
  property color foreground: themeForeground
  // While the Quake console is down, a clear or glassy bar fills in with the
  // theme background so it reads as the top of the console panel rather than a
  // strip of dimmed wallpaper, and its text goes back to the theme color. Every
  // screen's bar fills: the text color is one for the whole bar, like the
  // wallpaper-contrast color it replaces, so a screen left clear would show
  // theme text over its wallpaper.
  //
  // The monitor the console is open on, from Hyprland's activespecial events,
  // which land the moment it starts to slide. Moving it between screens can
  // report the open before the close, so a close only counts for its monitor.
  property string consoleMonitor: ""
  readonly property bool consoleShown: consoleMonitor !== ""

  function noteSpecial(workspace, monitorName) {
    if (workspace === "special:qconsole") consoleMonitor = monitorName
    else if (monitorName === consoleMonitor) consoleMonitor = ""
  }

  // 0 with the console up, 1 with it down, on the console's own slide timing
  // (qconsole.lua: specialWorkspaceIn speed 3, Out speed 2, easeOutQuint, which
  // Style.easeOut matches). The fill and the text both follow it, with the
  // bar's and every label's own color fades held off meanwhile: stacked, those
  // chase each other and leave text trailing well behind the icons.
  property real consoleBlend: consoleShown ? 1 : 0
  Behavior on consoleBlend {
    NumberAnimation {
      id: consoleBlendAnimation
      duration: Style.duration(root.consoleShown ? 300 : 200)
      easing.type: Easing.Bezier
      easing.bezierCurve: Style.easeOut
    }
  }
  // A binding, so it is already true when the console flips, before any color
  // moves.
  readonly property bool consoleFading: consoleBlendAnimation.running || consoleBlend !== (consoleShown ? 1 : 0)

  // Alpha is mixed too, so translucent theme text stays translucent.
  property color barForeground: useTransparentForeground ? Util.mix(transparentForeground, themeForeground, consoleBlend) : themeForeground
  property bool foregroundAnimationWanted: true
  readonly property bool foregroundAnimationEnabled: foregroundAnimationWanted && !consoleFading
  property color background: Commons.Color.bar.background
  readonly property color glassBackground: Qt.rgba(background.r, background.g, background.b, Math.min(background.a, 0.35))
  property color urgent: Commons.Color.bar.active
"""

# hunk 4 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): // A theme change cross-fades the bar's colors. Cycling the background
OLD_3 = r"""
  // A theme change cross-fades the bar's colors. Cycling the background
  // between opaque, glassy and clear jumps, text color included.
  Behavior on barForeground { enabled: root.foregroundAnimationEnabled; ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  Behavior on background { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  Behavior on urgent { ColorAnimation { duration: Style.duration(250); easing.type: Easing.OutCubic } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
"""

NEW_3 = r"""
  // A theme change cross-fades the bar's colors. Cycling the background
  // between opaque, glassy and clear jumps, text color included.
  //
  // Everything on the bar that changes color with the theme or the wallpaper
  // moves on this one fade: text, icons, fill and mist. Widgets take
  // barForeground as it comes and add no fade of their own to it, which
  // would chase this one and trail behind.
  readonly property int colorFadeDuration: Style.duration(250)
  readonly property int colorFadeEasing: Easing.OutCubic
  Behavior on barForeground { enabled: root.foregroundAnimationEnabled; ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on background { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  Behavior on urgent { ColorAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  property var tooltipTarget: null
  property var pendingTooltipTarget: null
  property string tooltipText: ""
"""

# hunk 5 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): position = normalizePosition(config.position)
OLD_4 = r"""    position = normalizePosition(config.position)
    // opaque, glassy or none; a config from before background says
    // transparent instead.
    var look = config.background || (config.transparent === true ? "none" : "opaque")
    setRequestedTransparency(look === "none")
    // A bar going clear waits for its text color before dropping its
    // background, so a glassy one stays glassy until then rather than
"""

NEW_4 = r"""    position = normalizePosition(config.position)
    // opaque, glassy or none; a config from before background says
    // transparent instead.
    var look = config.background || (config.transparent === false ? "opaque" : "none")
    setRequestedTransparency(look === "none")
    // A bar going clear waits for its text color before dropping its
    // background, so a glassy one stays glassy until then rather than
"""

# hunk 6 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): var nextTransparent = value === true
OLD_5 = r"""    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationEnabled = false
      useTransparentForeground = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
"""

NEW_5 = r"""    var nextTransparent = value === true
    requestedTransparent = nextTransparent
    if (!nextTransparent) {
      foregroundAnimationWanted = false
      useTransparentForeground = false
      barMist = false
      transparent = false
      transparentForeground = themeForeground
      restoreForegroundAnimation()
"""

# hunk 7 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): restoreForegroundAnimation()
OLD_6 = r"""      restoreForegroundAnimation()
      return
    }
    scheduleTransparentForegroundRefresh()
  }
"""

NEW_6 = r"""      restoreForegroundAnimation()
      return
    }
    if (starting) transparent = true
    scheduleTransparentForegroundRefresh()
  }
"""

# hunk 8 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): function restoreForegroundAnimation() {
OLD_7 = r"""
  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationEnabled = true })
    })
  }
"""

NEW_7 = r"""
  function restoreForegroundAnimation() {
    Qt.callLater(function() {
      Qt.callLater(function() { root.foregroundAnimationWanted = true })
    })
  }
"""

# hunk 9 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): transparentForegroundTimer.restart()
OLD_8 = r"""    transparentForegroundTimer.restart()
  }

  function refreshTransparentForeground() {
    if (!requestedTransparent || transparentForegroundProc.running) return

    transparentForegroundProc.command = [
      "hexciri-bar-text-color",
      root.position,
"""

NEW_8 = r"""    transparentForegroundTimer.restart()
  }

  property bool transparentForegroundRefreshPending: false

  // A theme or background switch holds a still of the outgoing wallpaper over
  // the desktop while the new one loads underneath, then reveals it, on its
  // first intro frame where it has an intro. The bar's text color and mist
  // belong to what is on screen, so they keep to the old wallpaper until the
  // reveal and move to the new one's with it, in one motion. Two wallpapers
  // that both want the mist never see it leave.
  readonly property bool backgroundCovered: !!shell && !!shell.bootIntro && shell.bootIntro.themeToken !== ""
  onBackgroundCoveredChanged: settleTransparentForeground()

  // What an answer is for: the theme's colors, the bar's edge, and the
  // wallpaper, counted by its changes. An answer is used only while all of
  // it still stands (settleTransparentForeground). Widgets that shift while
  // it is worked out do not void it: it is used, and refined by asking again
  // (widgetSpansTimer), so a widget that never rests cannot hold the bar up.
  property int wallpaperSerial: 0
  function sampleKey() {
    return [colorHex(themeForeground), colorHex(themeContrastForeground), position, wallpaperSerial].join(" ")
  }
  // The key and widget stretches last asked with, and the answer once in.
  property string sampledKey: ""
  property string sampledSpans: ""
  property string sampledAnswer: ""

  // Uses the answer in hand once the wallpaper it is for is on screen, or
  // asks again where it has been overtaken. A background change keeps the
  // theme, so the answer worked out under the cover is ready the moment the
  // reveal starts. A theme change brings new colors at the reveal, and asks
  // then.
  function settleTransparentForeground() {
    if (backgroundCovered || !requestedTransparent) return
    if (sampledKey !== sampleKey()) refreshTransparentForeground()
    else if (sampledAnswer) applyTransparentForeground(sampledAnswer)
  }

  // The stretches of the bar that hold widgets, as "start-end" fractions of
  // its length, neighbours joined. hexciri-bar-text-color checks the wallpaper
  // behind each on its own, so a busy patch under the clock gets the mist
  // though the strip as a whole reads fine.
  function widgetSpans() {
    var spans = []
    // The wallpaper is sampled as one screen shows it, so the widgets are
    // read from one screen's bar: another's may be laid out differently.
    var screen = null
    for (var i = 0; i < moduleSlots.length; i++) {
      var slot = moduleSlots[i]
      if (!slot || !slot.visible || slot.widgetWidth <= 0 || slot.widgetHeight <= 0) continue
      // Widgets in the tray's drawer are covered by the tray's own slot
      // while it is open, and clipped away while it is shut.
      if (slot.region === "tray") continue
      var win = slotWindow(slot)
      // A bar turning between horizontal and vertical keeps its old surface
      // for a moment, and its length then is not the bar's.
      if (!win || win.surfaceVertical !== vertical) continue
      if (!screen) screen = win.screen
      else if (!sameScreen(win.screen, screen)) continue
      var length = vertical ? win.height : win.width
      if (length <= 0) continue
      var point = slot.mapToItem(null, 0, 0)
      var start = (vertical ? point.y : point.x) / length
      var end = start + (vertical ? slot.height : slot.width) / length
      if (end <= start || end <= 0 || start >= 1) continue
      spans.push([Math.max(0, start), Math.min(1, end)])
    }
    spans.sort(function(a, b) { return a[0] - b[0] })
    var joined = []
    for (var j = 0; j < spans.length; j++) {
      var last = joined[joined.length - 1]
      if (last && spans[j][0] - last[1] <= 0.02) last[1] = Math.max(last[1], spans[j][1])
      else joined.push(spans[j])
    }
    // To a hundredth of the bar: its windows are a tenth of it wide, and a
    // widget a few pixels wider is not worth asking again for. Rounded
    // outward, so a small widget on a wide bar keeps a stretch of its own.
    return joined.map(span => (Math.floor(span[0] * 100) / 100).toFixed(2) + "-" + (Math.ceil(span[1] * 100) / 100).toFixed(2)).join(",")
  }

  // Widgets load and settle after the color is first asked for, and come,
  // go and change size afterwards. Each such change (noteWidgetsMoved) waits
  // for the layout to come to rest, then asks anew if the stretches moved.
  function noteWidgetsMoved() {
    if (requestedTransparent) widgetSpansTimer.restart()
  }
  // A tray drawer slid open widens its section only until the pointer leaves,
  // and a mist that came and went with it would be a flicker. Shutting moves
  // the widgets again, back to where they were asked about.
  function trayDrawerOut() {
    return moduleSlots.some(slot => slot && slot.activeItem && slot.activeItem.revealExtent > 0)
  }
  onModuleSlotsChanged: noteWidgetsMoved()
  Timer {
    id: widgetSpansTimer
    interval: 300
    onTriggered: {
      if (root.requestedTransparent && !root.trayDrawerOut() && root.widgetSpans() !== root.sampledSpans) root.scheduleTransparentForegroundRefresh()
    }
  }

  function refreshTransparentForeground() {
    if (!requestedTransparent) return
    if (transparentForegroundProc.running) {
      transparentForegroundRefreshPending = true
      return
    }
    transparentForegroundRefreshPending = false
    transparentForegroundTimer.stop()

    sampledKey = sampleKey()
    sampledSpans = widgetSpans()
    sampledAnswer = ""
    transparentForegroundProc.command = [
      "hexciri-bar-text-color",
      root.position,
"""

# hunk 10 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): root.position,
OLD_9 = r"""      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground)
    ]
    transparentForegroundProc.running = true
  }
"""

NEW_9 = r"""      root.position,
      String(root.barSize),
      colorHex(root.themeForeground),
      colorHex(root.themeContrastForeground),
      "--spans",
      sampledSpans
    ]
    transparentForegroundProc.running = true
  }
"""

# hunk 11 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
OLD_10 = r"""  onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
  onThemeContrastForegroundChanged: scheduleTransparentForegroundRefresh()

  Timer {
    id: transparentForegroundTimer
    interval: 120
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }
"""

NEW_10 = r"""  onThemeForegroundChanged: scheduleTransparentForegroundRefresh()
  onThemeContrastForegroundChanged: scheduleTransparentForegroundRefresh()

  // The saved config lands a moment after the built-in one, and the text
  // color a second later; past that, the bar is one the user has seen.
  Timer {
    interval: 3000
    running: true
    onTriggered: root.starting = false
  }

  Timer {
    id: transparentForegroundTimer
    interval: 50
    repeat: false
    onTriggered: root.refreshTransparentForeground()
  }
"""

# hunk 12 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): stdout: SplitParser {
OLD_11 = r"""    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        if (!/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.foregroundAnimationEnabled = false
        root.transparentForeground = value
        if (root.requestedTransparent) {
          root.useTransparentForeground = true
          root.transparent = true
        }
        root.restoreForegroundAnimation()
      }
    }
  }

  // FileView also fires for any change in its path's parent directory, so watch
"""

NEW_11 = r"""    stdout: SplitParser {
      onRead: function(line) {
        var value = String(line || "").trim()
        var useMist = value === "mist"
        if (!useMist && !/^#[0-9A-Fa-f]{6}$/.test(value)) return

        root.sampledAnswer = value
        root.settleTransparentForeground()
      }
    }
    onExited: {
      if (root.transparentForegroundRefreshPending) {
        root.transparentForegroundRefreshPending = false
        root.scheduleTransparentForegroundRefresh()
      }
    }
  }

  function applyTransparentForeground(value) {
    var useMist = value === "mist"
    // Jump when entering clear mode from opaque/glassy or at startup, but
    // cross-fade when switching wallpapers on an already-clear bar so the
    // text color glides with the mist fade.
    var animateForeground = root.transparent && !root.starting
    root.starting = false
    if (!animateForeground) root.foregroundAnimationWanted = false
    root.transparentForeground = useMist ? root.themeForeground : value
    if (root.requestedTransparent) {
      root.glassy = false
      root.barMist = useMist
      root.useTransparentForeground = !useMist
      root.transparent = true
    }
    if (!animateForeground) root.restoreForegroundAnimation()
  }

  // FileView also fires for any change in its path's parent directory, so watch
"""

# hunk 13 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): path: root.stateHome + "/hexciri/current/theme"
OLD_12 = r"""    path: root.stateHome + "/hexciri/current/theme"
    watchChanges: true
    printErrors: false
    onFileChanged: root.scheduleTransparentForegroundRefresh()
  }

  function runProcess(process) {
"""

NEW_12 = r"""    path: root.stateHome + "/hexciri/current/theme"
    watchChanges: true
    printErrors: false
    onFileChanged: {
      root.wallpaperSerial += 1
      root.scheduleTransparentForegroundRefresh()
    }
  }

  function runProcess(process) {
"""

# hunk 14 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): target: Hyprland
OLD_13 = r"""    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "fullscreen") Hyprland.refreshToplevels()
    }
  }
"""

NEW_13 = r"""    target: Hyprland
    function onRawEvent(event) {
      if (event && String(event.name) === "fullscreen") Hyprland.refreshToplevels()
      else if (event && String(event.name) === "activespecial") {
        var data = String(event.data || "")
        var comma = data.lastIndexOf(",")
        root.noteSpecial(data.slice(0, comma), data.slice(comma + 1))
        Hyprland.refreshMonitors()
      }
    }
  }
"""

# hunk 15 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): delegate: Component {
OLD_14 = r"""
    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
"""

NEW_14 = r"""
    delegate: Component {
      BarPanel {
        required property var modelData

        screen: modelData
      }
    }
  }

  Variants {
    model: Quickshell.screens

    delegate: Component {
      BarMistPanel {
        required property var modelData

        screen: modelData
"""

# hunk 16 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): }
OLD_15 = r"""    }
  }

  component BarPanel: PanelWindow {
    id: barWindow

    // Hiding parks the bar just past its screen edge instead of unmapping it.
    // Unmapping frees the layer surface and the whole scene graph, so every
"""

NEW_15 = r"""    }
  }

  // Soft background-tinted mist behind a clear bar when the wallpaper strip
  // cannot hold readable contrast on its own. Lives on the bottom layer so it
  // softens only the wallpaper and never clouds tiled or floating windows.
  // Stays mapped (empty) while in clear mode so fading in never loses its
  // opening frames to a ~150ms Wayland layer-surface remap.
  // How much of the mist is up, 0 to 1, moving with the text it sits behind
  // on the bar's one color fade. It is tinted with the bar's fill color. A
  // background switch's cover sits above the mist windows and draws the mist
  // itself from these (BackgroundIntro).
  property real mistLevel: barMist && !barHidden ? 1 : 0
  Behavior on mistLevel { NumberAnimation { duration: root.colorFadeDuration; easing.type: root.colorFadeEasing } }
  function mistDepthFor(screen) {
    return Math.round(thicknessFor(screen) * 1.5)
  }

  component BarMistPanel: PanelWindow {
    id: mistWindow

    readonly property int depth: root.mistDepthFor(screen)

    visible: root.requestedTransparent && !root.barHidden
    color: "transparent"
    surfaceFormat.opaque: false
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "hexciri-bar-mist"
    WlrLayershell.layer: WlrLayer.Bottom
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    anchors {
      top: root.position === "top" || root.vertical
      bottom: root.position === "bottom" || root.vertical
      left: root.position === "left" || !root.vertical
      right: root.position === "right" || !root.vertical
    }

    implicitWidth: root.vertical ? depth : 0
    implicitHeight: root.vertical ? 0 : depth

    EdgeMist {
      visible: root.mistLevel > 0
      anchors.fill: parent
      opacity: root.mistLevel
      tint: root.background
      edge: root.position
    }
  }

  component BarPanel: PanelWindow {
    id: barWindow

    onWidthChanged: root.noteWidgetsMoved()
    onHeightChanged: root.noteWidgetsMoved()

    // Hiding parks the bar just past its screen edge instead of unmapping it.
    // Unmapping frees the layer surface and the whole scene graph, so every
"""

# hunk 17 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): Rectangle {
OLD_16 = r"""      Rectangle {
        anchors.fill: parent
        color: root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)
      }

      Loader {
"""

NEW_16 = r"""      Rectangle {
        anchors.fill: parent
        color: root.transparent ? "transparent" : (root.glassy ? root.glassBackground : root.background)
      }

      // Fills a clear or glassy bar with the theme background while the Quake
      // console is down, along the same blend as the text (consoleBlend), so
      // the bar settles as the panel lands and clears as it retracts.
      Rectangle {
        anchors.fill: parent
        color: root.background
        visible: opacity > 0 && (root.transparent || root.glassy)
        opacity: root.consoleBlend
      }

      Loader {
"""

# hunk 18 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): parent: owner ? owner.widgetHolder : pool
OLD_17 = r"""    parent: owner ? owner.widgetHolder : pool
    width: widgetWidth
    height: widgetHeight

    Component.onCompleted: {
      if (pool) pool.addHost(host)
"""

NEW_17 = r"""    parent: owner ? owner.widgetHolder : pool
    width: widgetWidth
    height: widgetHeight
    onWidgetWidthChanged: root.noteWidgetsMoved()
    onWidgetHeightChanged: root.noteWidgetsMoved()

    Component.onCompleted: {
      if (pool) pool.addHost(host)
"""

# hunk 19 (172e4706c, d306dcd27, 360230899, 95a1c3475, 505ba4ad3, 5d790126a): // Waiting in the pool, it keeps the edge it had, so a widget handed from
OLD_18 = r"""    // Waiting in the pool, it keeps the edge it had, so a widget handed from
    // one section to another hears only of the edge it lands with.
    onOwnerChanged: {
      if (!owner) {
        unplaced.restart()
        return
"""

NEW_18 = r"""    // Waiting in the pool, it keeps the edge it had, so a widget handed from
    // one section to another hears only of the edge it lands with.
    onOwnerChanged: {
      root.noteWidgetsMoved()
      if (!owner) {
        unplaced.restart()
        return
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10), (OLD_11, NEW_11), (OLD_12, NEW_12), (OLD_13, NEW_13), (OLD_14, NEW_14), (OLD_15, NEW_15), (OLD_16, NEW_16), (OLD_17, NEW_17), (OLD_18, NEW_18)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '  property bool barMist: false'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property string consoleMonitor: ""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  function widgetSpans() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property real mistLevel: barMist && !barHidden ? 1 : 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  function settleTransparentForeground() {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  property string sampledKey: ""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: Bar.qml clear-bar cluster (defaults, mist, Quake fill, widget spans)")
else:
    print("shell/plugins/bar/Bar.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/shell.qml ---
step "Clear-bar defaults in shell.qml (upstream #20624, #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/shell.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/shell.qml"

# hunk 1 (d306dcd27, 5d790126a): },
OLD_0 = r"""    },
    bar: {
      position: "top",
      background: "opaque",
      layout: {
        left: [{ id: "hexciri.menu" }, { id: "hexciri.workspaces" }],
        centerBegin: [],
"""

NEW_0 = r"""    },
    bar: {
      position: "top",
      background: "none",
      layout: {
        left: [{ id: "hexciri.menu" }, { id: "hexciri.workspaces" }],
        centerBegin: [],
"""

# hunk 2 (d306dcd27, 5d790126a): return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
OLD_1 = r"""      return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
    }

    function summon(id: string, payloadJson: string): string {
      return shell.summon(id, payloadJson) ? "ok" : "unknown"
    }
"""

NEW_1 = r"""      return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
    }

    // The stretches of the bar that hold widgets, as the clear bar's text
    // color check is handed them (Bar.widgetSpans).
    function debugBarWidgetSpans(): string {
      return shell.bar && shell.bar.widgetSpans ? shell.bar.widgetSpans() : ""
    }

    function summon(id: string, payloadJson: string): string {
      return shell.summon(id, payloadJson) ? "ok" : "unknown"
    }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '      background: "none",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    function debugBarWidgetSpans(): string {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.qml clear-bar defaults + widget-span debug call")
else:
    print("shell/shell.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/Commons/Util.qml ---
step "Shared color mix in Util.qml (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/Commons/Util.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Commons/Util.qml"

# hunk 1 (5d790126a): var total = accumulator + delta
OLD_0 = r"""    var total = accumulator + delta
    var steps = total < 0 ? Math.ceil(total / 120) : Math.floor(total / 120)
    return { steps: steps, remainder: total - steps * 120 }
  }

  // Compose a base color with an opacity. Accepts a color object or a hex
"""

NEW_0 = r"""    var total = accumulator + delta
    var steps = total < 0 ? Math.ceil(total / 120) : Math.floor(total / 120)
    return { steps: steps, remainder: total - steps * 120 }
  }

  // The color a share t of the way from a to b, alpha included.
  function mix(a, b, t) {
    return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, a.a + (b.a - a.a) * t)
  }

  // Compose a base color with an opacity. Accepts a color object or a hex
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '  function mix(a, b, t) {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: Util.qml Util.mix")
else:
    print("shell/Commons/Util.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/Ui/WidgetButton.qml ---
step "One bar color fade in WidgetButton.qml (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/Ui/WidgetButton.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/WidgetButton.qml"

# hunk 1 (5d790126a): ? 0
OLD_0 = r"""      ? 0
      : (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2
    text: root.text
    color: root.active && root.useActiveColor ? root.activeColor : root.foreground
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    renderType: Text.NativeRendering
"""

NEW_0 = r"""      ? 0
      : (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2
    text: root.text
    // Only the label's own turn to and from its active color is faded here.
    // The bar fades its foreground itself, and a second fade on top of that
    // one chases it, leaving the clock and workspace numbers trailing behind
    // the icons, which take the bar's color as it comes.
    property real activeBlend: root.active && root.useActiveColor ? 1 : 0
    color: Util.mix(root.foreground, root.activeColor, activeBlend)
    font.family: root.fontFamily
    font.pixelSize: root.fontSize
    renderType: Text.NativeRendering
"""

# hunk 2 (5d790126a): horizontalAlignment: Text.AlignHCenter
OLD_1 = r"""    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on color {
      enabled: !root.bar || root.bar.foregroundAnimationEnabled
      ColorAnimation { duration: Style.duration(160) }
    }
  }
"""

NEW_1 = r"""    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter

    Behavior on activeBlend {
      enabled: !root.bar || root.bar.foregroundAnimationEnabled
      NumberAnimation { duration: Style.duration(160) }
    }
  }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '    property real activeBlend: root.active && root.useActiveColor ? 1 : 0'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: WidgetButton.qml activeBlend fade")
else:
    print("shell/Ui/WidgetButton.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/Ui/qmldir ---
step "EdgeMist registration in qmldir (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/Ui/qmldir edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/qmldir"

# hunk 1 (5d790126a): EdgeMist 1.0 EdgeMist.qml
OLD_0 = r"""HeroButton 1.0 HeroButton.qml
CursorSurface 1.0 CursorSurface.qml
Dropdown 1.0 Dropdown.qml
FilterInput 1.0 FilterInput.qml
IconContentBounds 1.0 IconContentBounds.qml
KeyboardPanel 1.0 KeyboardPanel.qml
"""

NEW_0 = r"""HeroButton 1.0 HeroButton.qml
CursorSurface 1.0 CursorSurface.qml
Dropdown 1.0 Dropdown.qml
EdgeMist 1.0 EdgeMist.qml
FilterInput 1.0 FilterInput.qml
IconContentBounds 1.0 IconContentBounds.qml
KeyboardPanel 1.0 KeyboardPanel.qml
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = 'EdgeMist 1.0 EdgeMist.qml'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: qmldir EdgeMist entry")
else:
    print("shell/Ui/qmldir already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/services/media/BarWidget.qml ---
step "One bar color fade in the media widget (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/plugins/services/media/BarWidget.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/services/media/BarWidget.qml"

# hunk 1 (5d790126a): textFormat: Text.PlainText
OLD_0 = r"""      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: root.playIcon
      color: activePlayer && activePlayer.isPlaying ? root.bar.barForeground : Qt.darker(root.bar.barForeground, 1.5)
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.body
      Behavior on color {
        enabled: !root.bar || root.bar.foregroundAnimationEnabled
        ColorAnimation { duration: Style.duration(160) }
      }
    }
"""

NEW_0 = r"""      textFormat: Text.PlainText
      anchors.verticalCenter: parent.verticalCenter
      text: root.playIcon
      // Only the dimming of a paused player is faded here: the bar fades
      // its foreground itself, and a second fade on top would trail it.
      property real dim: activePlayer && activePlayer.isPlaying ? 1 : 1.5
      color: Qt.darker(root.bar.barForeground, dim)
      font.family: root.bar.fontFamily
      font.pixelSize: Style.font.body
      Behavior on dim {
        enabled: !root.bar || root.bar.foregroundAnimationEnabled
        NumberAnimation { duration: Style.duration(160) }
      }
    }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '      property real dim: activePlayer && activePlayer.isPlaying ? 1 : 1.5'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: media BarWidget.qml dim fade")
else:
    print("shell/plugins/services/media/BarWidget.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/services/BackgroundIntro.qml ---
step "Mist under the switch cover in BackgroundIntro.qml (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/services/BackgroundIntro.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/services/BackgroundIntro.qml"

# hunk 1 (5d790126a): import qs.Ui
OLD_0 = r"""import Quickshell.Io
import qs.Commons
import qs.Commons as Commons

// Keep startup and theme covers alive across background service handoffs.
Item {
"""

NEW_0 = r"""import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Keep startup and theme covers alive across background service handoffs.
Item {
"""

# hunk 2 (5d790126a): color: Commons.Color.background
OLD_1 = r"""        color: Commons.Color.background
      }

      Image {
        id: outgoingFrame
        anchors.fill: parent
        source: root.themeBackground ? Util.fileUrl(root.themeBackground) : ""
        sourceSize: {
          var w = Math.ceil((parent.width || modelData.width) * modelData.devicePixelRatio)
          var h = Math.ceil((parent.height || modelData.height) * modelData.devicePixelRatio)
          var native = root.themeNativeSize
          return native && (native.width < w || native.height < h) ? Qt.size(native.width, native.height) : Qt.size(w, h)
        }
        fillMode: Image.PreserveAspectCrop
        opacity: root.themeOpacity
        // Start decoding while the remaining theme configs render.
        asynchronous: true
        onStatusChanged: panel.coverFrames = 0
        layer.enabled: root.themeCut && root.themeCutProgress > 0
        layer.smooth: true
        layer.effect: MultiEffect {
          maskEnabled: true
          maskInverted: true
          maskSource: cutMask
          maskThresholdMin: 0.5
          maskSpreadAtMin: 0.02
        }
      }
"""

NEW_1 = r"""        color: Commons.Color.background
      }

      // The outgoing wallpaper as it stood: with the bar's mist over it where
      // the bar had one. This window sits above the bar's own mist, so a mist
      // left to that one would drop out for as long as the cover is up.
      Item {
        id: outgoing
        anchors.fill: parent
        opacity: root.themeOpacity
        // Fading, the still and its mist go as one picture: faded each on
        // its own, the mist over them would thin halfway through and thicken
        // again.
        layer.enabled: (root.themeCut && root.themeCutProgress > 0) || (coverMist.visible && root.themeOpacity < 1)
        layer.smooth: true
        layer.effect: root.themeCut ? cutEffect : null

        Component {
          id: cutEffect
          MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: cutMask
            maskThresholdMin: 0.5
            maskSpreadAtMin: 0.02
          }
        }

        Image {
          id: outgoingFrame
          anchors.fill: parent
          source: root.themeBackground ? Util.fileUrl(root.themeBackground) : ""
          sourceSize: {
            var w = Math.ceil((parent.width || modelData.width) * modelData.devicePixelRatio)
            var h = Math.ceil((parent.height || modelData.height) * modelData.devicePixelRatio)
            var native = root.themeNativeSize
            return native && (native.width < w || native.height < h) ? Qt.size(native.width, native.height) : Qt.size(w, h)
          }
          fillMode: Image.PreserveAspectCrop
          // Start decoding while the remaining theme configs render.
          asynchronous: true
          onStatusChanged: panel.coverFrames = 0
        }

        EdgeMist {
          id: coverMist
          readonly property var bar: root.host && root.host.bar && typeof root.host.bar.mistDepthFor === "function" ? root.host.bar : null
          readonly property int depth: bar ? bar.mistDepthFor(panel.screen) : 0
          // Not over the startup cover, which the bar's own mist maps above.
          visible: !!bar && !root.cover && bar.requestedTransparent && !bar.barHidden && bar.mistLevel > 0 && outgoingFrame.status === Image.Ready
          opacity: bar ? bar.mistLevel : 0
          tint: bar ? bar.background : "black"
          edge: bar ? bar.position : "top"
          x: edge === "right" ? parent.width - width : 0
          y: edge === "bottom" ? parent.height - height : 0
          width: vertical ? depth : parent.width
          height: vertical ? parent.height : depth
        }
      }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '          id: coverMist'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = "      // The outgoing wallpaper as it stood: with the bar's mist over it where"
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: BackgroundIntro.qml cover mist")
else:
    print("shell/services/BackgroundIntro.qml already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-bar ---
step "Missing bar.background defaults to none in hexciri-bar (upstream #20654)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 bin/hexciri-bar edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-bar"

# hunk 1 (360230899): # had one says transparent instead, which is none when true and opaque when
OLD_0 = r"""}

# The bar background is opaque, glassy, or none. A shell.json from before it
# had one says transparent instead, which is none, and setting a background
# drops it.
current_background() {
  jq -r '.bar.background // (if .bar.transparent == true then "none" else "opaque" end)' "$(source_file)"
}

cmd_background() {
"""

NEW_0 = r"""}

# The bar background is opaque, glassy, or none. A shell.json from before it
# had one says transparent instead, which is none when true and opaque when
# false, and setting a background drops it.
current_background() {
  jq -r '.bar.background // (if .bar.transparent == false then "opaque" else "none" end)' "$(source_file)"
}

cmd_background() {
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '  jq -r \'.bar.background // (if .bar.transparent == false then "opaque" else "none" end)\' "$(source_file)"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-bar missing-background default")
else:
    print("bin/hexciri-bar already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- bin/hexciri-bar-text-color ---
step "Clear-bar text color, mist and widget spans in hexciri-bar-text-color (upstream #20591, #20671, #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 bin/hexciri-bar-text-color edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-bar-text-color"

# hunk 1 (b1f3bafd0, 95a1c3475, 5d790126a): widget_spans=""
OLD_0 = r"""background_color=${4:-}
background_path=""
screen_size=""

shift 4 2>/dev/null || true
while (($# > 0)); do
"""

NEW_0 = r"""background_color=${4:-}
background_path=""
screen_size=""
widget_spans=""

shift 4 2>/dev/null || true
while (($# > 0)); do
"""

# hunk 2 (b1f3bafd0, 95a1c3475, 5d790126a): ;;
OLD_1 = r"""    ;;
  --screen)
    screen_size=${2:-}
    shift 2
    ;;
  *)
"""

NEW_1 = r"""    ;;
  --screen)
    screen_size=${2:-}
    shift 2
    ;;
  --spans)
    widget_spans=${2:-}
    shift 2
    ;;
  *)
"""

# hunk 3 (b1f3bafd0, 95a1c3475, 5d790126a): exit 0
OLD_2 = r"""  exit 0
}

contrast() {
  local color="$1"
  local sample="$2"

  awk -v fg="$color" -v bg="$sample" '
    function channel(hex, start) {
      return strtonum("0x" substr(hex, start, 2)) / 255
    }
    function linear(c) {
      return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4
    }
    function luminance(hex, r, g, b) {
      r = linear(channel(hex, 2))
      g = linear(channel(hex, 4))
      b = linear(channel(hex, 6))
      return 0.2126 * r + 0.7152 * g + 0.0722 * b
    }
    BEGIN {
      l1 = luminance(fg)
      l2 = luminance(bg)
      if (l1 < l2) {
        t = l1
        l1 = l2
        l2 = t
      }
      printf "%.6f\n", (l1 + 0.05) / (l2 + 0.05)
    }
  '
}

valid_hex "$text_color" || fallback
valid_hex "$background_color" || fallback
[[ $position =~ ^(top|bottom|left|right)$ ]] || fallback
"""

NEW_2 = r"""  exit 0
}

valid_hex "$text_color" || fallback
valid_hex "$background_color" || fallback
[[ $position =~ ^(top|bottom|left|right)$ ]] || fallback
"""

# hunk 4 (b1f3bafd0, 95a1c3475, 5d790126a): if hexciri-cmd-present hyprctl && hexciri-cmd-present jq; then
OLD_3 = r"""
if [[ -z $screen_size ]]; then
  if hexciri-cmd-present hyprctl && hexciri-cmd-present jq; then
    screen_size=$(hyprctl monitors -j 2>/dev/null | jq -r '.[0] | "\(.width)x\(.height)"' 2>/dev/null || true)
  fi
fi
[[ $screen_size =~ ^([0-9]+)x([0-9]+)$ ]] || fallback
"""

NEW_3 = r"""
if [[ -z $screen_size ]]; then
  if hexciri-cmd-present hyprctl && hexciri-cmd-present jq; then
    screen_size=$(hyprctl monitors -j 2>/dev/null | jq -r '
      .[0]
      | (if ((.transform // 0) % 2) == 1 then [.height, .width] else [.width, .height] end) as $dims
      | (.scale // 1) as $scale
      | "\(($dims[0] / $scale) | round)x\(($dims[1] / $scale) | round)"
    ' 2>/dev/null || true)
  fi
fi
[[ $screen_size =~ ^([0-9]+)x([0-9]+)$ ]] || fallback
"""

# hunk 5 (b1f3bafd0, 95a1c3475, 5d790126a): # Sample on a canvas no wider than 1920 px; a 6K or 8K screen would otherwise
OLD_4 = r"""screen_height=${BASH_REMATCH[2]}
((screen_width > 0 && screen_height > 0 && bar_size > 0)) || fallback

# Only the bar strip's mean colour is needed, so sample on a canvas no wider than
# 1920 px; a 6K or 8K screen would otherwise add a full-size intermediate image.
if ((screen_width > 1920)); then
  screen_height=$(((screen_height * 1920 + screen_width - 1) / screen_width))
  bar_size=$(((bar_size * 1920 + screen_width - 1) / screen_width))
"""

NEW_4 = r"""screen_height=${BASH_REMATCH[2]}
((screen_width > 0 && screen_height > 0 && bar_size > 0)) || fallback

# Sample on a canvas no wider than 1920 px; a 6K or 8K screen would otherwise
# add a full-size intermediate image.
if ((screen_width > 1920)); then
  screen_height=$(((screen_height * 1920 + screen_width - 1) / screen_width))
  bar_size=$(((bar_size * 1920 + screen_width - 1) / screen_width))
"""

# hunk 6 (b1f3bafd0, 95a1c3475, 5d790126a): screen_width=1920
OLD_5 = r"""  screen_width=1920
fi

case "$position" in
top)
  crop="${screen_width}x${bar_size}+0+0"
"""

NEW_5 = r"""  screen_width=1920
fi

# Choose prime sample counts coprime to the strip dimensions so periodic fine
# stripes (such as 1px or 2px alternating columns/rows on 1920x1080) cannot
# alias onto a single stripe phase.
coprime_major() {
  local length=$1
  if ((length <= 239)); then
    echo "$length"
  elif ((length % 239 != 0)); then
    echo 239
  else
    echo 241
  fi
}

coprime_minor() {
  local length=$1
  if ((length <= 7)); then
    echo "$length"
  elif ((length % 7 != 0)); then
    echo 7
  elif ((length % 11 != 0)); then
    echo 11
  else
    echo 5
  fi
}

case "$position" in
top)
  crop="${screen_width}x${bar_size}+0+0"
"""

# hunk 7 (b1f3bafd0, 95a1c3475, 5d790126a): crop="${screen_width}x${bar_size}+0+0"
OLD_6 = r"""case "$position" in
top)
  crop="${screen_width}x${bar_size}+0+0"
  ;;
bottom)
  crop_y=$((screen_height - bar_size))
"""

NEW_6 = r"""case "$position" in
top)
  crop="${screen_width}x${bar_size}+0+0"
  sample_geometry="$(coprime_major "$screen_width")x$(coprime_minor "$bar_size")!"
  ;;
bottom)
  crop_y=$((screen_height - bar_size))
"""

# hunk 8 (b1f3bafd0, 95a1c3475, 5d790126a): crop_y=$((screen_height - bar_size))
OLD_7 = r"""  crop_y=$((screen_height - bar_size))
  ((crop_y >= 0)) || fallback
  crop="${screen_width}x${bar_size}+0+${crop_y}"
  ;;
left)
  crop="${bar_size}x${screen_height}+0+0"
"""

NEW_7 = r"""  crop_y=$((screen_height - bar_size))
  ((crop_y >= 0)) || fallback
  crop="${screen_width}x${bar_size}+0+${crop_y}"
  sample_geometry="$(coprime_major "$screen_width")x$(coprime_minor "$bar_size")!"
  ;;
left)
  crop="${bar_size}x${screen_height}+0+0"
"""

# hunk 9 (b1f3bafd0, 95a1c3475, 5d790126a): ;;
OLD_8 = r"""  ;;
left)
  crop="${bar_size}x${screen_height}+0+0"
  ;;
right)
  crop_x=$((screen_width - bar_size))
"""

NEW_8 = r"""  ;;
left)
  crop="${bar_size}x${screen_height}+0+0"
  sample_geometry="$(coprime_minor "$bar_size")x$(coprime_major "$screen_height")!"
  ;;
right)
  crop_x=$((screen_width - bar_size))
"""

# hunk 10 (b1f3bafd0, 95a1c3475, 5d790126a): crop_x=$((screen_width - bar_size))
OLD_9 = r"""  crop_x=$((screen_width - bar_size))
  ((crop_x >= 0)) || fallback
  crop="${bar_size}x${screen_height}+${crop_x}+0"
  ;;
esac
"""

NEW_9 = r"""  crop_x=$((screen_width - bar_size))
  ((crop_x >= 0)) || fallback
  crop="${bar_size}x${screen_height}+${crop_x}+0"
  sample_geometry="$(coprime_minor "$bar_size")x$(coprime_major "$screen_height")!"
  ;;
esac
"""

# hunk 11 (b1f3bafd0, 95a1c3475, 5d790126a): # second full-size resize buffer. Do not let an oversized image spill its pixel
OLD_10 = r"""# ImageMagick decode the whole file and emit one value per frame, and the match
# below then fails into the fallback colour. Let JPEG decode at about canvas size
# and box-scale to the canvas, so a 6K or 8K photo fits the limit without a
# second full-size resize buffer. Box scaling still averages every source pixel;
# point sampling would alias on fine stripes and pick the wrong text color. Do
# not let an oversized image spill its pixel cache into a memory map or /tmp (a
# tmpfs on Hexciri); fall back to the configured text color when the bounded
# sample cannot finish cheaply.
pixel=$(MAGICK_MEMORY_LIMIT=512MiB \
  MAGICK_MAP_LIMIT=0 \
  MAGICK_DISK_LIMIT=0 \
  MAGICK_TIME_LIMIT=5 \
"""

NEW_10 = r"""# ImageMagick decode the whole file and emit one value per frame, and the match
# below then fails into the fallback colour. Let JPEG decode at about canvas size
# and box-scale to the canvas, so a 6K or 8K photo fits the limit without a
# second full-size resize buffer. Do not let an oversized image spill its pixel
# cache into a memory map or /tmp (a tmpfs on Hexciri); fall back to the
# configured text color when the bounded sample cannot finish cheaply.
#
# Point-sample a prime grid coprime to the strip dimensions rather than averaging
# it into coarse tiles: averaging smears high-frequency stippling and crosshatching
# (dark ink beside bright paper) into a false mid-tone that looks readable on
# paper but buries glyphs in the live bar, while coprime dimensions keep fine
# stripes from aliasing onto one phase. Lay a soft mist behind the strip if
# neither theme colour can hold 2.2:1 across 90% of the strip (severe glare or
# stipple), or if the strip is broadly low-contrast (under 3.2:1 on the worst
# 10% and under WCAG AA 4.5:1 across half the bar).
#
# The strip as a whole can pass while a small busy patch sits right behind a
# widget (stars under the clock). With --spans (start-end fractions along the
# bar, comma separated) each stretch that holds widgets is checked on its own
# too, in windows about a clock wide, for speckle: samples where the chosen
# colour falls under 2.3:1 that have readable wallpaper both beside and above or
# below them. Stars and bright photo detail are ragged that way and break up
# glyphs; a flat block of colour or a smooth gradient is not, and text over
# one stays legible at a low contrast, so those stay clear. Mist once speckle
# makes up 3% of a window. A patch between the widgets counts for nothing.
samples=$(MAGICK_MEMORY_LIMIT=512MiB \
  MAGICK_MAP_LIMIT=0 \
  MAGICK_DISK_LIMIT=0 \
  MAGICK_TIME_LIMIT=5 \
"""

# hunk 12 (b1f3bafd0, 95a1c3475, 5d790126a): -scale "${screen_width}x${screen_height}^" \
OLD_11 = r"""  -scale "${screen_width}x${screen_height}^" \
  -gravity center -extent "${screen_width}x${screen_height}" \
  -gravity NorthWest -crop "$crop" +repage \
  -resize '1x1!' -format '%[fx:int(255*r)],%[fx:int(255*g)],%[fx:int(255*b)]' info:- 2>/dev/null || true)
[[ $pixel =~ ^([0-9]+),([0-9]+),([0-9]+)$ ]] || fallback

sample=$(printf '#%02x%02x%02x' "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}")
text_contrast=$(contrast "$text_color" "$sample")
background_contrast=$(contrast "$background_color" "$sample")

awk -v text="$text_contrast" -v background="$background_contrast" 'BEGIN { exit !(background > text) }' \
  && printf '%s\n' "$background_color" \
  || printf '%s\n' "$text_color"
"""

NEW_11 = r"""  -scale "${screen_width}x${screen_height}^" \
  -gravity center -extent "${screen_width}x${screen_height}" \
  -gravity NorthWest -crop "$crop" +repage \
  -alpha off -colorspace sRGB -sample "$sample_geometry" -depth 8 -compress none ppm:- 2>/dev/null || true)
[[ -n $samples ]] || fallback

[[ $widget_spans =~ ^[0-9.,-]*$ ]] || widget_spans=""
major_axis=x
[[ $position == left || $position == right ]] && major_axis=y

result=$(awk -v fg="$text_color" -v bg="$background_color" -v spans="$widget_spans" -v major="$major_axis" '
  function channel(hex, start) {
    return strtonum("0x" substr(hex, start, 2)) / 255
  }
  function linear(c) {
    return c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ^ 2.4
  }
  function hex_luminance(hex, r, g, b) {
    r = linear(channel(hex, 2))
    g = linear(channel(hex, 4))
    b = linear(channel(hex, 6))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b
  }
  function rgb_luminance(r, g, b) {
    return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
  }
  # Contrast of the chosen colour at a sample, by its place along and across the bar.
  function text_cr(along, across, i) {
    i = major == "y" ? along * w + across + 1 : across * w + along + 1
    return best_color == bg ? bg_cr[i] : fg_cr[i]
  }
  function ratio(l1, l2, t) {
    if (l1 < l2) {
      t = l1
      l1 = l2
      l2 = t
    }
    return (l1 + 0.05) / (l2 + 0.05)
  }
  {
    sub(/#.*/, "")
    for (i = 1; i <= NF; i++) {
      tokens[++tok_count] = $i
    }
  }
  END {
    if (tok_count < 7 || tokens[1] != "P3") exit 1
    w = tokens[2] + 0
    h = tokens[3] + 0
    maxval = tokens[4] + 0
    n = w * h
    if (n <= 0 || maxval <= 0 || tok_count < 4 + n * 3) exit 1

    fg_lum = hex_luminance(fg)
    bg_lum = hex_luminance(bg)
    fg_sum = 0
    bg_sum = 0

    for (i = 1; i <= n; i++) {
      idx = 4 + (i - 1) * 3
      l = rgb_luminance(tokens[idx + 1] / maxval, tokens[idx + 2] / maxval, tokens[idx + 3] / maxval)
      fg_cr[i] = ratio(fg_lum, l)
      bg_cr[i] = ratio(bg_lum, l)
      fg_sum += fg_cr[i]
      bg_sum += bg_cr[i]
    }

    asort(fg_cr, fg_sorted)
    asort(bg_cr, bg_sorted)

    p10 = int(n * 0.10) + 1
    p50 = int(n * 0.50) + 1
    fg_p10 = fg_sorted[p10]
    bg_p10 = bg_sorted[p10]

    if (bg_p10 > fg_p10 || (bg_p10 == fg_p10 && bg_sum > fg_sum)) {
      best_p10 = bg_p10
      best_p50 = bg_sorted[p50]
      best_color = bg
    } else {
      best_p10 = fg_p10
      best_p50 = fg_sorted[p50]
      best_color = fg
    }

    # Samples run in rows, so along a horizontal bar the major axis is x.
    len = major == "y" ? h : w
    cross = major == "y" ? w : h
    speck_share = 0.03
    speck_floor = 2.3
    window = int(len * 0.10 + 0.5)
    if (window < 1) window = 1
    local_mist = 0
    span_count = split(spans, span_list, ",")
    for (s = 1; s <= span_count && !local_mist; s++) {
      if (split(span_list[s], edge, "-") != 2 || edge[1] == "" || edge[2] + 0 <= edge[1] + 0) continue
      first = int(edge[1] * len)
      last = int(edge[2] * len + 0.999) - 1
      if (first < 0) first = 0
      if (last > len - 1) last = len - 1
      if (last < first) continue
      # A widget narrower than the window is judged with its surroundings.
      if (last - first + 1 < window) {
        first = int((first + last + 1 - window) / 2)
        if (first < 0) first = 0
        if (first + window > len) first = len - window
        last = first + window - 1
      }
      step = int(window / 4)
      if (step < 1) step = 1
      for (start = first; !local_mist; start += step) {
        if (start + window - 1 > last) start = last - window + 1
        count = 0
        specks = 0
        for (m = start; m < start + window; m++) {
          for (o = 0; o < cross; o++) {
            count++
            if (text_cr(m, o) >= speck_floor) continue
            beside = (m > 0 && text_cr(m - 1, o) >= speck_floor) || (m < len - 1 && text_cr(m + 1, o) >= speck_floor)
            above = (o > 0 && text_cr(m, o - 1) >= speck_floor) || (o < cross - 1 && text_cr(m, o + 1) >= speck_floor)
            if (beside && above) specks++
          }
        }
        if (specks / count >= speck_share) local_mist = 1
        if (start + window - 1 >= last) break
      }
    }

    if (local_mist || best_p10 < 2.2 || (best_p10 < 3.2 && best_p50 < 4.5)) {
      print "mist"
    } else {
      print best_color
    }
  }
' <<<"$samples" 2>/dev/null || true)

if [[ $result == "mist" ]] || valid_hex "$result"; then
  printf '%s\n' "$result"
else
  fallback
fi
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3), (OLD_4, NEW_4), (OLD_5, NEW_5), (OLD_6, NEW_6), (OLD_7, NEW_7), (OLD_8, NEW_8), (OLD_9, NEW_9), (OLD_10, NEW_10), (OLD_11, NEW_11)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '[[ $widget_spans =~ ^[0-9.,-]*$ ]] || widget_spans=""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  --spans)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    speck_share = 0.03'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '      print "mist"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-bar-text-color mist + spans")
else:
    print("bin/hexciri-bar-text-color already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/plugins/bar/README.md ---
step "Clear-bar default in the bar README example (upstream #20624)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 shell/plugins/bar/README.md edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/bar/README.md"

# hunk 1 (d306dcd27): "version": 1,
OLD_0 = r"""  "version": 1,
  "bar": {
    "position": "top",
    "background": "opaque",
    "layout": {
      "left": [
        { "id": "hexciri.menu" },
"""

NEW_0 = r"""  "version": 1,
  "bar": {
    "position": "top",
    "background": "none",
    "layout": {
      "left": [
        { "id": "hexciri.menu" },
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '    "background": "none",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: bar README default background")
else:
    print("shell/plugins/bar/README.md already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell/Ui/EdgeMist.qml: new file, #21089 as renamed ---
step "Adding the EdgeMist gradient component (upstream #21089)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 120 EdgeMist.qml edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/Ui/EdgeMist.qml"

EDGE_MIST = r"""import QtQuick
import qs.Commons

// A soft band of one color along a screen edge, dense at the edge and gone
// by its far side: the mist behind a clear bar. The bar's own mist window and
// a background switch's cover both draw it, so the mist stays put while the
// cover is up over the bar's.
Rectangle {
  id: root

  property color tint: "black"
  // The edge the band hugs: top, bottom, left or right.
  property string edge: "top"

  readonly property bool vertical: edge === "left" || edge === "right"
  readonly property bool near: edge === "top" || edge === "left"

  gradient: Gradient {
    orientation: root.vertical ? Gradient.Horizontal : Gradient.Vertical
    GradientStop { position: 0.00; color: Util.alpha(root.tint, root.near ? 0.62 : 0.00) }
    GradientStop { position: 0.14; color: Util.alpha(root.tint, root.near ? 0.61 : 0.02) }
    GradientStop { position: 0.28; color: Util.alpha(root.tint, root.near ? 0.54 : 0.10) }
    GradientStop { position: 0.42; color: Util.alpha(root.tint, root.near ? 0.40 : 0.24) }
    GradientStop { position: 0.58; color: Util.alpha(root.tint, root.near ? 0.24 : 0.40) }
    GradientStop { position: 0.72; color: Util.alpha(root.tint, root.near ? 0.10 : 0.54) }
    GradientStop { position: 0.86; color: Util.alpha(root.tint, root.near ? 0.02 : 0.61) }
    GradientStop { position: 1.00; color: Util.alpha(root.tint, root.near ? 0.00 : 0.62) }
  }
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".edgemist.120.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == EDGE_MIST:
        print("shell/Ui/EdgeMist.qml already present, skipping")
        sys.exit(0)
    _die("shell/Ui/EdgeMist.qml exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, EDGE_MIST, 0o644)
print("patched: shell/Ui/EdgeMist.qml created (%d lines)" % len(EDGE_MIST.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'clear-bar patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 120: clear-bar cluster (clear at startup, mist on low-contrast + speckle, Quake console fill, bar.background defaults none; upstream #20536, #20591, #20624, #20654, #20671, #20904, #21089)"
