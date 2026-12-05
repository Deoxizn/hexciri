#!/usr/bin/env bash

# Hexciri fork patch 151: battery bar + power panel (upstream #20799,
# #20820, #20881).
#
# What upstream does, commit by commit:
# - 3d347a7 (#20799): center the battery percentage on its icon and
#   tighten its spacing. BarIconButton gains labelExtent/iconInset/
#   paintedContentWidth; the label centers on the icon via figureMetrics;
#   the slot widens by what the label adds; the power panel's
#   open-panel mark spans label + icon and the doubled slotSize goes.
# - f64239c (#20820): match the gap before the battery percentage to the
#   other bar icons. labelInset joins the set; the label starts where a
#   full-size icon's ink would and the slot shrinks by the difference.
# - f3efe08 (#20881): show battery history in the power panel. The panel
#   charts the last 24 hours of battery level and time on external power
#   (hover an hour for its change), with screen-on time and battery used
#   beneath. The battery service tallies each hour on its battery check
#   and brightness-display reports screen off/on; the charge limit
#   becomes a Battery saver section and the charge-cycles row is gone.
#
# Fork evaluation:
# - PORTED whole, renamed omarchy- -> hexciri- (OMARCHY_DEBUG_BAR_ICONS
#   -> HEXCIRI_DEBUG_BAR_ICONS; state dir /omarchy/battery ->
#   /hexciri/battery; omarchy-shell -> hexciri-shell; the brightness
#   comment names hexciri-brightness-display). The 3d347a7 + f64239c
#   BarIconButton changes land combined in their f64239c-final form.
#   The Panel.qml charge-limit section is replaced verbatim from the
#   upstream post-image (sliced by gen_patch150.py, not retyped).
# - SKIPPED: manual/05-the-top-bar.md (not in FORK_OUT) and the test
#   files (no test/ dir in FORK_OUT).
# - NOTE: hexciri-shell is a generic IPC forwarder, so
#   `hexciri-shell -q battery screen off|on` needs no whitelist entry;
#   the battery service IPC screen(state) is added by this patch.
#
# Standalone: bash v2/patches/151-battery-history.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "151-battery-history.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "151-battery-history.sh: $1" >&2; exit 1; }
CHANGED=0

step "Porting battery bar + power panel (upstream #20799/#20820/#20881)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 151 python edit failed"; }
import json
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    ('shell/Ui/BarIconButton.qml',
     '  property bool debugOpticalBounds: Quickshell.env("HEXCIRI_DEBUG_BAR_ICONS") === "1"\n  // A label shifts the icon within the centered group.\n  readonly property real opticalCenterErrorX:\n    content.x + opticalCanvas.x + (glyph.visible ? glyph.paintedCenterX : customIcon.width / 2 + customIcon.centerErrorX) - root.width / 2\n      - (label.visible ? (label.implicitWidth + Style.space(4)) / 2 : 0)', '  property bool debugOpticalBounds: Quickshell.env("HEXCIRI_DEBUG_BAR_ICONS") === "1"\n  // The empty canvas either side of a full-size icon, and of a narrow one\n  // (the battery).\n  readonly property real labelInset: (canvasSize - visualIconSize) / 2\n  readonly property real iconInset: (canvasSize - (glyph.visible ? glyph.paintedWidth : customIcon.paintedWidth)) / 2\n  // The label starts where a full-size icon\'s ink would, so the gap to the\n  // neighbour is an icon\'s, and sits a fixed gap from this icon\'s ink however\n  // narrow it is. Whole pixels, so the slot\'s neighbours stay on the pixel grid.\n  readonly property real labelExtent: label.visible ? Math.round(label.implicitWidth + Style.space(6) + labelInset - iconInset) : 0\n  // From the label\'s left edge to the icon\'s right, for marks that span both.\n  readonly property real paintedContentWidth: content.width - labelInset - iconInset\n  // A label shifts the icon within the centered group.\n  readonly property real opticalCenterErrorX:\n    content.x + opticalCanvas.x + (glyph.visible ? glyph.paintedCenterX : customIcon.width / 2 + customIcon.centerErrorX) - root.width / 2\n      - labelExtent / 2',
     'BarIconButton: labelInset/iconInset/labelExtent/paintedContentWidth'),
    ('shell/Ui/BarIconButton.qml',
     '  fixedWidth: vertical ? -1 : slotSize', "  // A label widens the slot by what it adds, so the margins stay an icon's.\n  fixedWidth: vertical ? -1 : slotSize + labelExtent",
     'BarIconButton: slot widens by labelExtent'),
    ('shell/Ui/BarIconButton.qml',
     '    width: root.canvasSize + (label.visible ? label.implicitWidth + Style.space(4) : 0)', '    width: root.canvasSize + root.labelExtent',
     'BarIconButton: content width uses labelExtent'),
    ('shell/Ui/BarIconButton.qml',
     '      y: (parent.height - height) / 2\n        + (labelMetrics.descent - labelMetrics.ascent + labelMetrics.tightBoundingRect("0").height) / 2\n      renderType: Text.NativeRendering\n    }\n\n    FontMetrics {\n      id: labelMetrics\n      font: label.font\n    }', '      x: root.labelInset\n      // The figures center on the icon, measured as OpticalGlyph measures.\n      y: parent.height / 2 - (baselineOffset + (figureMetrics.tightBoundingRect.y + figureMetrics.tightBoundingRect.height / 2) / 100)\n      renderType: Text.NativeRendering\n    }\n\n    TextMetrics {\n      id: figureMetrics\n      font.family: label.font.family\n      font.pixelSize: label.font.pixelSize * 100\n      text: "0"\n    }',
     'BarIconButton: label centers on icon via figureMetrics'),
    ('shell/Ui/BarIconButton.qml',
     '      x: label.visible ? label.implicitWidth + Style.space(4) : 0', '      x: root.labelExtent',
     'BarIconButton: opticalCanvas x uses labelExtent'),
    ('shell/plugins/panels/power/Panel.qml',
     '  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.glyphPaintedWidth : 0', '  readonly property real openPanelIndicatorWidth: showPercentage && !button.vertical ? button.paintedContentWidth : 0',
     'Panel: open-panel mark spans label + icon'),
    ('shell/plugins/panels/power/Panel.qml',
     '  readonly property string chargeLimitHeaderText: Model.chargeLimitHeader(root.batteryInfo, Commons.I18n.t, Commons.I18n.formatNumber)', '  readonly property string chargeLimitLabel: Model.chargeLimitLabel(root.batteryInfo, Commons.I18n.t, Commons.I18n.formatNumber)',
     'Panel: chargeLimitHeaderText -> chargeLimitLabel'),
    ('shell/plugins/panels/power/Panel.qml',
     '    return modeLabel()\n  }\n\n  function profileName(profile) {', '    return modeLabel()\n  }\n\n  // The battery history chart, rebuilt from the battery service\'s tallies\n  // only while the panel is open.\n  property var usage: Model.usageChart(null, 0)\n\n  function usageDuration(seconds) {\n    var minutes = Math.round(seconds / 60)\n    var h = Commons.I18n.formatNumber(Math.floor(minutes / 60))\n    var m = Commons.I18n.formatNumber(minutes % 60)\n    if (minutes < 60) return Commons.I18n.t("power.durationMinutes").arg(m)\n    if (minutes % 60 === 0) return Commons.I18n.t("power.durationHours").arg(h)\n    return Commons.I18n.t("power.durationHoursMinutes").arg(h).arg(m)\n  }\n\n  function usageTime(seconds) {\n    return Qt.locale(Commons.I18n.formatLocale).toString(new Date(seconds * 1000), "HH:mm")\n  }\n\n  function profileName(profile) {',
     'Panel: usage property + duration/time helpers'),
    ('shell/plugins/panels/power/Panel.qml',
     '    refreshBatteryInfo()\n    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true', '    refreshBatteryInfo()\n    usage = Model.usageChart(batteryService ? batteryService.usage : null, Math.floor(Date.now() / 1000))\n    if (profiles.length === 0 && !profilesProc.running) profilesProc.running = true',
     'Panel: rebuild usage chart on refresh'),
    ('shell/plugins/panels/power/Panel.qml',
     '        // ---------- Stats (balanced 3×3 + optional shallow-sleep warning) ----------', '        // ---------- Stats (+ optional shallow-sleep warning) ----------',
     'Panel: stats comment (charge-cycles row gone)'),
    ('shell/plugins/panels/power/Panel.qml',
     '              InfoPair { label: Commons.I18n.t("power.chargeCycles"); value: root.reading(root.batteryInfo.cycles) || "—" }\n', '',
     'Panel: drop charge-cycles row'),
    ('shell/plugins/panels/power/Panel.qml',
     '    slotSize: Style.bar.iconSlot * (root.showPercentage && !vertical ? 2 : 1)\n', '',
     'Panel: drop doubled slotSize (BarIconButton widens the slot now)'),
    ('shell/plugins/panels/power/Panel.qml',
     '        // ---------- Charge limit toggle (+ contextual one-time top-up) ----------\n        PanelSeparator {\n          visible: root.chargeLimitSupported\n          foreground: root.bar.foreground\n        }\n\n        Column {\n          visible: root.chargeLimitSupported\n          width: parent.width\n          spacing: Style.space(10)\n\n          Item {\n            width: parent.width\n            implicitHeight: Math.max(limitHeader.implicitHeight, limitSwitch.implicitHeight)\n\n            PanelSectionHeader {\n              id: limitHeader\n              text: root.chargeLimitHeaderText\n              foreground: root.bar.foreground\n              fontFamily: root.bar.fontFamily\n              anchors.left: parent.left\n              anchors.right: limitSwitch.left\n              anchors.rightMargin: Style.space(8)\n              anchors.verticalCenter: parent.verticalCenter\n            }\n\n            // Sized off the header label and centered on its glyphs (same as\n            // the Wi-Fi band Automatic switch) so it reads as part of the header.\n            ToggleSwitch {\n              id: limitSwitch\n              checked: root.chargeLimitEnabled\n              busy: limitProc.running\n              trackHeight: Math.round(limitHeader.font.pixelSize * 1.2)\n              cursorPad: Style.space(3)\n              hasCursor: root.cursorActive && root.focusRow === "limit"\n              foreground: root.bar.foreground\n              anchors.right: parent.right\n              anchors.verticalCenter: limitHeader.verticalCenter\n              anchors.verticalCenterOffset: Math.round(limitHeader.topPadding / 2)\n              onHovered: function(h) {\n                if (h) {\n                  root.cursorActive = true\n                  root.focusRow = "limit"\n                }\n              }\n              onToggled: root.toggleChargeLimit()\n            }\n          }\n\n          // Collapsing container matching the Wi-Fi band pills so toggling the\n          // charge limit smoothly slides the section below instead of snapping.\n          // Mirrors the header switch row above so idle vs armed reads clearly\n          // as toggleable state with zero alignment shift.\n          Item {\n            id: topUpClip\n            width: parent.width\n            // Clip only while collapsing/expanding so topUpSwitch\'s outer cursor\n            // ring isn\'t trimmed along the right/vertical edges at rest.\n            clip: height < topUpRow.implicitHeight\n            visible: height > 0\n            height: root.showTopUpButton ? topUpRow.implicitHeight : 0\n            opacity: root.showTopUpButton ? 1 : 0\n\n            Behavior on height {\n              NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }\n            }\n            Behavior on opacity {\n              NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }\n            }\n\n            Item {\n              id: topUpRow\n              width: parent.width\n              implicitHeight: Math.max(topUpLabelRow.implicitHeight, topUpSwitch.implicitHeight)\n              readonly property color tone: root.toppingUpOnce\n                ? Style.selectedStateColor(root.bar.foreground, Commons.Color.accent)\n                : Qt.darker(root.bar.foreground, 1.25)\n\n              Row {\n                id: topUpLabelRow\n                anchors.left: parent.left\n                anchors.right: topUpSwitch.left\n                anchors.rightMargin: Style.space(8)\n                anchors.verticalCenter: parent.verticalCenter\n                spacing: Style.space(6)\n\n                Text {\n                  id: topUpIcon\n                  text: "\U000f0084"\n                  textFormat: Text.PlainText\n                  color: topUpRow.tone\n                  font.family: root.bar.fontFamily\n                  font.pixelSize: Math.round(Style.font.bodySmall * 1.2)\n                  anchors.verticalCenter: parent.verticalCenter\n\n                  Behavior on color { ColorAnimation { duration: Style.duration(120) } }\n                }\n\n                Text {\n                  text: !root.toppingUpOnce\n                    ? Commons.I18n.t("power.topUpOnce")\n                    : (root.discharging ? Commons.I18n.t("power.toppingUpNext") : Commons.I18n.t("power.toppingUpOnce"))\n                  textFormat: Text.PlainText\n                  color: topUpRow.tone\n                  font.family: root.bar.fontFamily\n                  font.pixelSize: Style.font.bodySmall\n                  font.bold: root.toppingUpOnce\n                  elide: Text.ElideRight\n                  width: parent.width - topUpIcon.implicitWidth - parent.spacing\n                  anchors.verticalCenter: parent.verticalCenter\n\n                  Behavior on color { ColorAnimation { duration: Style.duration(120) } }\n                }\n              }\n\n              ToggleSwitch {\n                id: topUpSwitch\n                checked: root.toppingUpOnce\n                busy: limitProc.running\n                interactive: false\n                cursorRing: true\n                trackHeight: Math.round(limitHeader.font.pixelSize * 1.2)\n                cursorPad: Style.space(3)\n                hasCursor: root.cursorActive && root.focusRow === "topup"\n                foreground: root.bar.foreground\n                anchors.right: parent.right\n                anchors.verticalCenter: parent.verticalCenter\n              }\n\n              MouseArea {\n                anchors.fill: parent\n                hoverEnabled: true\n                cursorShape: Qt.PointingHandCursor\n                onContainsMouseChanged: {\n                  if (containsMouse) {\n                    root.cursorActive = true\n                    root.focusRow = "topup"\n                  }\n                }\n                onClicked: root.toggleTopUpOnce()\n', '        // ---------- Last 24 hours: level, external power, screen-on time ----------\n        PanelSeparator {\n          foreground: root.bar.foreground\n        }\n\n        Column {\n          id: usageSection\n          width: parent.width\n          spacing: Style.space(10)\n\n          readonly property int hoveredIndex: chartMouse.containsMouse\n            ? Math.max(0, Math.min(23, Math.floor(chartMouse.mouseX / usageChart.slot))) : -1\n          readonly property var hovered: hoveredIndex >= 0 ? root.usage.columns[hoveredIndex] : null\n\n          PanelSectionHeader {\n            text: Commons.I18n.t("power.batteryHistory")\n            foreground: root.bar.foreground\n            fontFamily: root.bar.fontFamily\n          }\n\n          // One column per hour, oldest first in every language: the level as\n          // a bar (dimmed where it is only the line between two readings) over\n          // a strip for the part of the hour on external power.\n          Item {\n            id: usageChart\n            width: parent.width\n            implicitHeight: levelHeight + Style.space(3) + stripHeight\n\n            readonly property real slot: width / 24\n            readonly property int levelHeight: Style.space(36)\n            readonly property int stripHeight: Style.space(3)\n\n            Repeater {\n              model: root.usage.columns\n\n              Item {\n                id: hourColumn\n                required property var modelData\n                required property int index\n\n                x: Math.round(index * usageChart.slot)\n                width: Math.round((index + 1) * usageChart.slot) - x - 1\n                height: usageChart.implicitHeight\n\n                Rectangle {\n                  visible: usageSection.hoveredIndex === hourColumn.index\n                  x: -1\n                  y: -Style.space(2)\n                  width: parent.width + 2\n                  height: parent.height + Style.space(4)\n                  radius: Style.space(2)\n                  color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.14)\n                }\n\n                Rectangle {\n                  visible: hourColumn.modelData.level >= 0\n                  width: parent.width\n                  height: Math.max(1, Math.round(usageChart.levelHeight * hourColumn.modelData.level / 100))\n                  y: usageChart.levelHeight - height\n                  radius: 1\n                  color: root.bar.foreground\n                  opacity: hourColumn.modelData.measured ? 0.9 : 0.3\n                }\n\n                Rectangle {\n                  y: usageChart.implicitHeight - height\n                  width: parent.width\n                  height: usageChart.stripHeight\n                  color: Qt.rgba(root.bar.foreground.r, root.bar.foreground.g, root.bar.foreground.b, 0.12)\n\n                  Rectangle {\n                    width: Math.round(parent.width * hourColumn.modelData.plugged / 3600)\n                    height: parent.height\n                    color: Style.selectedStateColor(root.bar.foreground, Commons.Color.accent)\n                  }\n                }\n              }\n            }\n\n            MouseArea {\n              id: chartMouse\n              anchors.fill: parent\n              hoverEnabled: true\n            }\n\n            // Follows the hovered hour: its time and the level\'s change over it.\n            PanelToolTip {\n              visible: usageSection.hovered !== null\n              delay: 0\n              fontFamily: root.bar.fontFamily\n              x: Math.max(0, Math.min(usageChart.width - width, (usageSection.hoveredIndex + 0.5) * usageChart.slot - width / 2))\n              y: -height - Style.space(6)\n              text: {\n                var hour = usageSection.hovered\n                if (!hour) return ""\n                var from = root.usageTime(hour.start)\n                var to = root.usageTime(hour.start + 3600)\n                // A single-digit change keeps a decimal, unless that decimal is zero.\n                var change = Math.abs(hour.change) < 9.95 ? Math.round(hour.change * 10) / 10 : Math.round(hour.change)\n                if (hour.level < 0 || change === 0) return Commons.I18n.t("power.usageHourEmpty").arg(from).arg(to)\n                return (change > 0 ? Commons.I18n.t("power.usageHourGained") : Commons.I18n.t("power.usageHourUsed"))\n                  .arg(from).arg(to).arg(Commons.I18n.formatNumber(Math.abs(change), change % 1 === 0 ? 0 : 1) + "%")\n              }\n            }\n          }\n\n          Row {\n            width: parent.width\n            spacing: Style.space(20)\n\n            InfoPair {\n              width: (parent.width - parent.spacing) / 2\n              label: Commons.I18n.t("power.screenOn")\n              value: root.usageDuration(root.usage.screen)\n            }\n\n            InfoPair {\n              width: (parent.width - parent.spacing) / 2\n              label: Commons.I18n.t("power.batteryUsed")\n              value: Commons.I18n.formatNumber(Math.round(root.usage.used)) + "%"\n            }\n          }\n        }\n\n        // ---------- Battery saver: charge limit toggle (+ contextual one-time top-up) ----------\n        PanelSeparator {\n          visible: root.chargeLimitSupported\n          foreground: root.bar.foreground\n        }\n\n        Column {\n          visible: root.chargeLimitSupported\n          width: parent.width\n          spacing: Style.space(10)\n\n          PanelSectionHeader {\n            text: Commons.I18n.t("power.batterySaver")\n            foreground: root.bar.foreground\n            fontFamily: root.bar.fontFamily\n          }\n\n          // The two switches sit as close as the battery stats lines above.\n          Column {\n            width: parent.width\n            spacing: Style.spacing.labelGap\n\n            Item {\n              width: parent.width\n              implicitHeight: limitLabel.implicitHeight\n\n              InfoLabel {\n                id: limitLabel\n                text: root.chargeLimitLabel\n                elide: Text.ElideRight\n                anchors.left: parent.left\n                anchors.right: limitSwitch.left\n                anchors.rightMargin: Style.space(8)\n              }\n\n              ToggleSwitch {\n                id: limitSwitch\n                checked: root.chargeLimitEnabled\n                busy: limitProc.running\n                trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                cursorPad: Style.space(3)\n                hasCursor: root.cursorActive && root.focusRow === "limit"\n                foreground: root.bar.foreground\n                anchors.right: parent.right\n                anchors.verticalCenter: parent.verticalCenter\n                onHovered: function(h) {\n                  if (h) {\n                    root.cursorActive = true\n                    root.focusRow = "limit"\n                  }\n                }\n                onToggled: root.toggleChargeLimit()\n              }\n            }\n\n            // Collapsing container matching the Wi-Fi band pills so toggling the\n            // charge limit smoothly slides the section below instead of snapping.\n            Item {\n              id: topUpClip\n              width: parent.width\n              // Clip only while collapsing/expanding so topUpSwitch\'s outer cursor\n              // ring isn\'t trimmed along the right/vertical edges at rest.\n              clip: height < topUpRow.implicitHeight\n              visible: height > 0\n              height: root.showTopUpButton ? topUpRow.implicitHeight : 0\n              opacity: root.showTopUpButton ? 1 : 0\n\n              Behavior on height {\n                NumberAnimation { duration: Style.duration(140); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut }\n              }\n              Behavior on opacity {\n                NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic }\n              }\n\n              Item {\n                id: topUpRow\n                width: parent.width\n                implicitHeight: topUpLabel.implicitHeight\n\n                InfoLabel {\n                  id: topUpLabel\n                  text: Commons.I18n.t("power.topUpOnce")\n                  font.italic: true\n                  elide: Text.ElideRight\n                  anchors.left: parent.left\n                  anchors.right: topUpSwitch.left\n                  anchors.rightMargin: Style.space(8)\n                  anchors.verticalCenter: parent.verticalCenter\n                }\n\n                ToggleSwitch {\n                  id: topUpSwitch\n                  checked: root.toppingUpOnce\n                  busy: limitProc.running\n                  interactive: false\n                  cursorRing: true\n                  trackHeight: Math.round(limitLabel.font.pixelSize * 1.2)\n                  cursorPad: Style.space(3)\n                  hasCursor: root.cursorActive && root.focusRow === "topup"\n                  foreground: root.bar.foreground\n                  anchors.right: parent.right\n                  anchors.verticalCenter: parent.verticalCenter\n                }\n\n                MouseArea {\n                  anchors.fill: parent\n                  hoverEnabled: true\n                  cursorShape: Qt.PointingHandCursor\n                  onContainsMouseChanged: {\n                    if (containsMouse) {\n                      root.cursorActive = true\n                      root.focusRow = "topup"\n                    }\n                  }\n                  onClicked: root.toggleTopUpOnce()\n                }\n',
     'Panel: usage-history chart + battery-saver section replace charge-limit section'),
    ('shell/plugins/panels/power/Model.js',
     'function chargeLimitHeader(batteryInfo, tr, fmt) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var info = batteryInfo || {}\n  var title = t("power.chargeLimitSection", "CHARGE LIMIT")\n  if (info.limit_mode === "firmware" || !info.limit_end) return title\n  return title + " · " + localizeReading(info.limit_end + "%", fmt)\n}', 'function chargeLimitLabel(batteryInfo, tr, fmt) {\n  var t = typeof tr === "function" ? tr : function(key, english) { return english }\n  var info = batteryInfo || {}\n  if (info.limit_mode === "firmware" || !info.limit_end) return t("power.chargeLimit", "Charge limit")\n  return t("power.chargeLimitTo", "Charge to only %1").replace("%1", localizeReading(info.limit_end + "%", fmt))\n}',
     'Model.js: chargeLimitHeader -> chargeLimitLabel'),
    ('shell/plugins/panels/power/Model.js',
     '  return { focusRow: rows[rowIdx], profileIndex: pIdx }\n}\n\nif (typeof module !== "undefined") {', '  return { focusRow: rows[rowIdx], profileIndex: pIdx }\n}\n\n// The last 24 hours, oldest first, from the battery service\'s hourly\n// tallies. An hour with no level of its own (asleep or off) sits on the line\n// between its neighbours, marked unmeasured; `change` is the level against\n// the hour before, and `used` adds up the drops the service counted.\nfunction usageChart(hours, nowSeconds) {\n  var tallies = hours || {}\n  var current = nowSeconds - nowSeconds % 3600\n  var columns = []\n  for (var i = 23; i >= 0; i--) {\n    var start = current - i * 3600\n    var hour = tallies[start] || {}\n    columns.push({\n      start: start,\n      level: typeof hour.level === "number" ? hour.level : -1,\n      measured: typeof hour.level === "number",\n      screen: Math.min(3600, hour.screen || 0),\n      plugged: Math.min(3600, hour.plugged || 0),\n      change: 0\n    })\n  }\n\n  var before = -1\n  for (var c = 0; c < columns.length; c++) {\n    if (!columns[c].measured) continue\n    if (before >= 0) {\n      for (var gap = before + 1; gap < c; gap++)\n        columns[gap].level = columns[before].level + (columns[c].level - columns[before].level) * (gap - before) / (c - before)\n    }\n    before = c\n  }\n\n  var screen = 0\n  var used = 0\n  for (var n = 0; n < columns.length; n++) {\n    screen += columns[n].screen\n    used += (tallies[columns[n].start] || {}).used || 0\n    if (n > 0 && columns[n - 1].level >= 0 && columns[n].level >= 0)\n      columns[n].change = columns[n].level - columns[n - 1].level\n  }\n  return { columns: columns, screen: screen, used: used }\n}\n\nif (typeof module !== "undefined") {',
     'Model.js: usageChart'),
    ('shell/plugins/panels/power/Model.js',
     '    chargeLimitHeader: chargeLimitHeader,', '    chargeLimitLabel: chargeLimitLabel,',
     'Model.js: export chargeLimitLabel'),
    ('shell/plugins/panels/power/Model.js',
     '    moveFocus: moveFocus\n  }\n}', '    moveFocus: moveFocus,\n    usageChart: usageChart\n  }\n}',
     'Model.js: export usageChart'),
    ('shell/plugins/services/battery/BatteryModel.js',
     '  return device.state === fullyChargedState || batteryPercentage(device) >= 100\n}\n\nif (typeof module !== "undefined") {', '  return device.state === fullyChargedState || batteryPercentage(device) >= 100\n}\n\n// Usage history for the power panel: one tally per hour the shell saw, keyed\n// by the hour\'s start in epoch seconds (hours of UTC, so a zone offset by half\n// an hour sees them run 14:30 to 15:30), holding the seconds the screen was\n// on, the seconds on external power, the battery used (every drop between\n// records, so a dip that is charged back within the hour still counts), and\n// the last battery level.\nfunction parseUsage(text) {\n  try {\n    var parsed = JSON.parse(text)\n    return parsed && typeof parsed === "object" && !Array.isArray(parsed) ? parsed : {}\n  } catch (e) {\n    return {}\n  }\n}\n\n// `held` is what has been true since the last record and `now` what is true at\n// this one: { at, plugged, screenOn, level }, at in epoch seconds.\n// Records further apart than maxGap span a suspend: the screen was off for\n// it, and it was on external power only if it was at both ends.\nfunction recordUsage(hours, held, now, maxGap) {\n  var current = now.at - now.at % 3600\n  var oldest = current - 23 * 3600\n  var next = {}\n  for (var key in hours) if (Number(key) >= oldest && Number(key) <= current) next[key] = hours[key]\n\n  var slept = held && now.at - held.at > maxGap\n  var plugged = held && held.plugged && (!slept || now.plugged)\n  var screenOn = held && held.screenOn && !slept\n  if (plugged || screenOn) {\n    var end\n    for (var t = Math.max(held.at, oldest); t < now.at; t = end) {\n      var start = t - t % 3600\n      end = Math.min(start + 3600, now.at)\n      var hour = next[start] || { screen: 0, plugged: 0 }\n      next[start] = {\n        screen: hour.screen + (screenOn ? end - t : 0),\n        plugged: hour.plugged + (plugged ? end - t : 0),\n        used: hour.used,\n        level: hour.level\n      }\n    }\n  }\n\n  var last = next[current] || { screen: 0, plugged: 0 }\n  next[current] = {\n    screen: last.screen,\n    plugged: last.plugged,\n    // A drop since a record older than the window is mostly older drain.\n    used: (last.used || 0) + (held && held.at >= oldest ? Math.max(0, held.level - now.level) : 0),\n    level: now.level\n  }\n  return next\n}\n\nif (typeof module !== "undefined") {',
     'BatteryModel.js: parseUsage + recordUsage'),
    ('shell/plugins/services/battery/BatteryModel.js',
     '    shouldRearmChargeLimit: shouldRearmChargeLimit,', '    shouldRearmChargeLimit: shouldRearmChargeLimit,\n    parseUsage: parseUsage,\n    recordUsage: recordUsage,',
     'BatteryModel.js: export parseUsage + recordUsage'),
    ('shell/plugins/services/battery/Service.qml',
     '  readonly property string topUpOncePath: {\n    var stateHome = Quickshell.env("XDG_STATE_HOME")\n    if (!stateHome) stateHome = Quickshell.env("HOME") + "/.local/state"\n    return stateHome + "/hexciri/battery/top-up-once"\n  }', '  readonly property string stateDir: {\n    var stateHome = Quickshell.env("XDG_STATE_HOME")\n    if (!stateHome) stateHome = Quickshell.env("HOME") + "/.local/state"\n    return stateHome + "/hexciri/battery"\n  }\n  readonly property string topUpOncePath: stateDir + "/top-up-once"',
     'Service.qml: stateDir + topUpOncePath'),
    ('shell/plugins/services/battery/Service.qml',
     '  WatchedFile {\n    id: topUpOnceFile\n    path: root.topUpOncePath\n  }', '  WatchedFile {\n    id: topUpOnceFile\n    path: root.topUpOncePath\n  }\n\n  // Hourly screen-on, plugged-in and battery level tallies for the power\n  // panel\'s last 24 hours (BatteryModel.recordUsage). Tallied in memory on the\n  // battery check below and saved when the hour, the power source or the\n  // screen changes, so the disk is written a few times an hour at most.\n  // hexciri-brightness-display reports the screen turning off and on.\n  property var usage: ({})\n  property var usageHeld: null\n  property bool screenOn: true\n\n  FileView {\n    id: usageFile\n    path: root.stateDir + "/usage.json"\n    blockLoading: true\n    atomicWrites: true\n    printErrors: false\n  }\n\n  function recordUsage(save) {\n    if (batteryPercentage() < 0) return\n    var level = Math.round(UPower.displayDevice.percentage * 1000) / 10\n    if (!usageHeld) usage = BatteryModel.parseUsage(usageFile.text())\n\n    var now = { at: Math.floor(Date.now() / 1000), plugged: !UPower.onBattery, screenOn: screenOn, level: level }\n    var newHour = !usageHeld || Math.floor(now.at / 3600) !== Math.floor(usageHeld.at / 3600)\n    usage = BatteryModel.recordUsage(usage, usageHeld, now, 90)\n    usageHeld = now\n    if (save || newHour) usageFile.setText(JSON.stringify(usage) + "\\n")\n  }\n\n  function setScreenOn(on) {\n    if (screenOn === on) return\n    screenOn = on\n    recordUsage(true)\n  }',
     'Service.qml: usage tallies + recordUsage + setScreenOn'),
    ('shell/plugins/services/battery/Service.qml',
     '    function refreshPowerProfile(): void { root.refreshPowerProfile() }\n    function refreshChargeLimit(): void { root.refreshChargeLimit() }', '    function refreshPowerProfile(): void { root.refreshPowerProfile() }\n    function refreshChargeLimit(): void { root.refreshChargeLimit() }\n    function screen(state: string): void { root.setScreenOn(state !== "off") }',
     'Service.qml: battery screen IPC'),
    ('shell/plugins/services/battery/Service.qml',
     '    onTriggered: root.checkBattery()', '    onTriggered: {\n      root.checkBattery()\n      root.recordUsage(false)\n    }',
     'Service.qml: tally usage on battery check'),
    ('shell/plugins/services/battery/Service.qml',
     '      var wasOnBattery = root.lastOnBattery\n      root.lastOnBattery = UPower.onBattery\n      root.checkBattery()', '      var wasOnBattery = root.lastOnBattery\n      root.lastOnBattery = UPower.onBattery\n      root.recordUsage(true)\n      root.checkBattery()',
     'Service.qml: tally usage on power-source change'),
    ('shell/plugins/services/battery/Service.qml',
     '    function onPercentageChanged() { root.checkTopUpOnceRearm() }', '    function onPercentageChanged() {\n      root.checkTopUpOnceRearm()\n      root.recordUsage(false)\n    }',
     'Service.qml: tally usage on percentage change'),
    ('shell/plugins/services/battery/Service.qml',
     '  Component.onCompleted: {\n    root.refreshPowerProfile()\n    root.checkTopUpOnceRearm()\n  }\n}', '  Component.onCompleted: {\n    root.refreshPowerProfile()\n    root.checkTopUpOnceRearm()\n  }\n\n  Component.onDestruction: root.recordUsage(true)\n}',
     'Service.qml: save usage on shutdown'),
    ('bin/hexciri-brightness-display',
     'step="$1"\n\nif [[ $step == "off" ]]; then\n  hyprctl dispatch \'hl.dsp.dpms({ action = "disable" })\' >/dev/null 2>&1', 'step="$1"\n\n# The battery service counts screen-on time for the power panel\'s usage history.\nif [[ $step == "off" ]]; then\n  hexciri-shell -q battery screen off >/dev/null 2>&1 &\n  hyprctl dispatch \'hl.dsp.dpms({ action = "disable" })\' >/dev/null 2>&1',
     'brightness-display: report screen off to battery service'),
    ('bin/hexciri-brightness-display',
     'elif [[ $step == "on" ]]; then\n  # Skip the dispatch when every active display is already lit: a redundant', 'elif [[ $step == "on" ]]; then\n  hexciri-shell -q battery screen on >/dev/null 2>&1 &\n  # Skip the dispatch when every active display is already lit: a redundant',
     'brightness-display: report screen on to battery service'),
    ('default/i18n/en/shell.json',
     '  "power.batteryHealth": "Battery health",', '  "power.batteryHealth": "Battery health",\n  "power.batteryHistory": "BATTERY HISTORY",\n  "power.batterySaver": "BATTERY SAVER",',
     'i18n: batteryHistory + batterySaver keys'),
    ('default/i18n/en/shell.json',
     '  "power.chargeCycles": "Charge cycles",', '  "power.batteryUsed": "Used (24h)",',
     'i18n: chargeCycles -> batteryUsed'),
    ('default/i18n/en/shell.json',
     '  "power.chargeLimitSection": "CHARGE LIMIT",', '  "power.chargeLimitTo": "Charge to only %1",',
     'i18n: chargeLimitSection -> chargeLimitTo'),
    ('default/i18n/en/shell.json',
     '  "power.dischargingPhrase9": "Munching reserves",', '  "power.dischargingPhrase9": "Munching reserves",\n  "power.durationHours": "%1h",\n  "power.durationHoursMinutes": "%1h %2m",\n  "power.durationMinutes": "%1m",',
     'i18n: duration keys'),
    ('default/i18n/en/shell.json',
     '  "power.profilePowerSaver": "Power-saver",', '  "power.profilePowerSaver": "Power-saver",\n  "power.screenOn": "Screen on (24h)",',
     'i18n: screenOn key'),
    ('default/i18n/en/shell.json',
     '  "power.topUpOnce": "Top up to 100% once",\n  "power.toppingUpNext": "Next charge goes to 100%",\n  "power.toppingUpOnce": "Charging to 100% once",', '  "power.topUpOnce": "Top up to 100% once",\n  "power.usageHourEmpty": "%1 – %2",\n  "power.usageHourGained": "%1 – %2 gained %3",\n  "power.usageHourUsed": "%1 – %2 used %3",',
     'i18n: toppingUp keys -> usageHour keys'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

# The i18n file must still parse as plain JSON after the key edits.
try:
    json.load(open(root + "/default/i18n/en/shell.json"))
except Exception as e:
    print("ERROR: shell.json does not parse after the i18n edit: %s" % e, file=sys.stderr)
    sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("battery history patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"


# --- validation ---
grep -q 'paintedContentWidth' "$FORK_OUT/shell/Ui/BarIconButton.qml" || die "BarIconButton lost paintedContentWidth"
grep -q 'labelInset' "$FORK_OUT/shell/Ui/BarIconButton.qml" || die "BarIconButton lost labelInset"
if grep -q 'labelMetrics' "$FORK_OUT/shell/Ui/BarIconButton.qml"; then
  die "BarIconButton still references labelMetrics"
fi
grep -q 'usageChart' "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js lost usageChart"
grep -q 'chargeLimitLabel' "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js lost chargeLimitLabel"
if grep -q 'chargeLimitHeader' "$FORK_OUT/shell/plugins/panels/power/Model.js" "$FORK_OUT/shell/plugins/panels/power/Panel.qml"; then
  die "chargeLimitHeader survived the rename to chargeLimitLabel"
fi
grep -q 'recordUsage' "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js lost recordUsage"
grep -q 'function screen(state' "$FORK_OUT/shell/plugins/services/battery/Service.qml" || die "battery Service.qml lost the screen IPC"
grep -q 'hexciri-shell -q battery screen off' "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display lost the screen-off report"
grep -q 'hexciri-shell -q battery screen on' "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display lost the screen-on report"
grep -q 'power.batteryHistory' "$FORK_OUT/default/i18n/en/shell.json" || die "shell.json lost power.batteryHistory"
if grep -q 'power.chargeCycles\|power.toppingUpNext\|power.toppingUpOnce\|power.chargeLimitSection' "$FORK_OUT/default/i18n/en/shell.json"; then
  die "removed power i18n keys survived"
fi
grep -q 'power.batteryHistory' "$FORK_OUT/shell/plugins/panels/power/Panel.qml" || die "Panel.qml lost the usage-history section"
node --check "$FORK_OUT/shell/plugins/panels/power/Model.js" || die "Model.js fails node --check"
node --check "$FORK_OUT/shell/plugins/services/battery/BatteryModel.js" || die "BatteryModel.js fails node --check"
bash -n "$FORK_OUT/bin/hexciri-brightness-display" || die "brightness-display fails bash -n"
printf 'battery history patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 151: battery bar + power panel history (24h chart, screen-on tally, battery saver; manual/tests skipped)"
