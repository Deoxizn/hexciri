import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/power/Panel.qml"

# Upstream PR #22209 (0b21a490f): the sleep row moves out of Stats into
# the 24h history as Deep sleep (with the Stand-by estimate beside it)
# and the shallow-sleep warning moves with it; InfoPair stops being a
# Row so its label/value stay aligned across the two history columns.

OLD_0 = r"""  readonly property string sleepTooltip: Model.formatSleepTooltip(root.batteryInfo, Commons.I18n.formatNumber)
  readonly property bool sleepLowS0ix: Model.isLowS0ix(root.batteryInfo)"""

NEW_0 = r"""  readonly property string sleepTooltip: Model.formatSleepTooltip(root.batteryInfo, Commons.I18n.formatNumber)
  readonly property string standbyRemaining: Model.formatStandbyRemaining(root.batteryInfo, Commons.I18n.t, Commons.I18n.formatNumber)
  readonly property bool sleepLowS0ix: Model.isLowS0ix(root.batteryInfo)"""

OLD_1 = r"""        // ---------- Stats (+ optional shallow-sleep warning) ----------
        // Visibility is intentionally only gated by "we've ever loaded data" so
        // the section never collapses mid-transition. fullyCharged is *not* part
        // of the condition: UPower briefly reports FullyCharged on plug-in when
        // the battery sits above the charge-control start threshold, and we
        // refuse to flicker the whole panel for that ~1s window.
        Column {
          visible: root.batteryInfo.percentage !== undefined
          width: parent.width
          spacing: Style.space(8)

          Row {
            width: parent.width
            spacing: Style.space(20)

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap
              InfoPair { label: Commons.I18n.t("power.batterySize"); value: root.reading(root.batteryInfo.size) }
              InfoPair {
                visible: !!root.batteryInfo.health
                label: Commons.I18n.t("power.batteryHealth")
                value: root.reading(root.batteryInfo.health)
              }
            }

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap
              InfoPair {
                label: root.chargeThresholdActive ? Commons.I18n.t("power.chargeLimit") : (root.discharging ? Commons.I18n.t("power.timeLeft") : Commons.I18n.t("power.timeToFull"))
                value: root.chargeThresholdActive ? (root.reading(root.batteryInfo.threshold) || "-") : (root.batteryFlowIdle ? "-" : (root.batteryInfo.time || "—"))
              }
              InfoPair {
                label: root.chargeThresholdActive ? Commons.I18n.t("power.batteryState") : (root.discharging ? Commons.I18n.t("power.discharging") : Commons.I18n.t("power.charging"))
                value: root.chargeThresholdActive ? Commons.I18n.t("power.holding") : (root.batteryFull ? "-" : root.reading(root.batteryInfo.rate))
              }
              Item {
                visible: root.sleepShort !== ""
                width: parent.width
                implicitHeight: sleepPair.implicitHeight

                InfoPair {
                  id: sleepPair
                  label: Commons.I18n.t("power.lastSleep")
                  value: root.sleepShort
                  valueColor: root.sleepLowS0ix ? Commons.Color.warning : root.bar.foreground
                }

                MouseArea {
                  id: sleepMouse
                  anchors.fill: parent
                  hoverEnabled: true
                }

                PanelToolTip {
                  visible: root.sleepTooltip !== "" && sleepMouse.containsMouse
                  text: root.sleepTooltip
                  fontFamily: root.bar.fontFamily
                }
              }
            }
          }

          Row {
            visible: root.sleepLowS0ix
            width: parent.width
            spacing: Style.space(6)

            Text {
              id: s0ixWarnIcon
              text: "󰀦"
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              text: Commons.I18n.t("power.shallowSleep").arg(root.reading(root.batteryInfo.sleep_s0ix))
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width - s0ixWarnIcon.implicitWidth - parent.spacing
              anchors.verticalCenter: parent.verticalCenter
            }
          }
        }
"""

NEW_1 = r"""        // ---------- Stats ----------
        // Visibility is intentionally only gated by "we've ever loaded data" so
        // the section never collapses mid-transition. fullyCharged is *not* part
        // of the condition: UPower briefly reports FullyCharged on plug-in when
        // the battery sits above the charge-control start threshold, and we
        // refuse to flicker the whole panel for that ~1s window.
        Row {
          visible: root.batteryInfo.percentage !== undefined
          width: parent.width
          spacing: Style.space(20)

          Column {
            width: (parent.width - parent.spacing) / 2
            spacing: Style.spacing.labelGap
            InfoPair { label: Commons.I18n.t("power.batterySize"); value: root.reading(root.batteryInfo.size) }
            InfoPair {
              visible: !!root.batteryInfo.health
              label: Commons.I18n.t("power.batteryHealth")
              value: root.reading(root.batteryInfo.health)
            }
          }

          Column {
            width: (parent.width - parent.spacing) / 2
            spacing: Style.spacing.labelGap
            InfoPair {
              label: root.chargeThresholdActive ? Commons.I18n.t("power.chargeLimit") : (root.discharging ? Commons.I18n.t("power.timeLeft") : Commons.I18n.t("power.timeToFull"))
              value: root.chargeThresholdActive ? (root.reading(root.batteryInfo.threshold) || "-") : (root.batteryFlowIdle ? "-" : (root.batteryInfo.time || "—"))
            }
            InfoPair {
              label: root.chargeThresholdActive ? Commons.I18n.t("power.batteryState") : (root.discharging ? Commons.I18n.t("power.discharging") : Commons.I18n.t("power.charging"))
              value: root.chargeThresholdActive ? Commons.I18n.t("power.holding") : (root.batteryFull ? "-" : root.reading(root.batteryInfo.rate))
            }
          }
        }
"""

OLD_2 = r"""          Row {
            width: parent.width
            spacing: Style.space(20)

            InfoPair {
              width: (parent.width - parent.spacing) / 2
              label: Commons.I18n.t("power.screenOn")
              value: root.usageDuration(root.usage.screen)
            }

            InfoPair {
              width: (parent.width - parent.spacing) / 2
              label: Commons.I18n.t("power.batteryUsed")
              value: Commons.I18n.formatNumber(Math.round(root.usage.used)) + "%"
            }
          }
"""

NEW_2 = r"""          Row {
            width: parent.width
            spacing: Style.space(20)

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap

              InfoPair {
                label: Commons.I18n.t("power.screenOn")
                value: root.usageDuration(root.usage.screen)
              }

              Item {
                width: parent.width
                implicitHeight: sleepPair.implicitHeight

                InfoPair {
                  id: sleepPair
                  label: Commons.I18n.t("power.deepSleep")
                  value: root.sleepShort || "—"
                  valueColor: root.sleepLowS0ix ? Commons.Color.warning : root.bar.foreground
                }

                MouseArea {
                  id: sleepMouse
                  anchors.fill: parent
                  hoverEnabled: true
                }

                PanelToolTip {
                  visible: root.sleepTooltip !== "" && sleepMouse.containsMouse
                  text: root.sleepTooltip
                  fontFamily: root.bar.fontFamily
                }
              }
            }

            Column {
              width: (parent.width - parent.spacing) / 2
              spacing: Style.spacing.labelGap

              InfoPair {
                label: Commons.I18n.t("power.batteryUsed")
                value: Commons.I18n.formatNumber(Math.round(root.usage.used)) + "%"
              }

              InfoPair {
                label: Commons.I18n.t("power.standby")
                value: root.standbyRemaining || "—"
              }
            }
          }

          Row {
            visible: root.sleepLowS0ix
            width: parent.width
            spacing: Style.space(6)

            Text {
              id: s0ixWarnIcon
              text: "󰀦"
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              anchors.verticalCenter: parent.verticalCenter
            }

            Text {
              text: Commons.I18n.t("power.shallowSleep").arg(root.reading(root.batteryInfo.sleep_s0ix))
              textFormat: Text.PlainText
              color: Commons.Color.warning
              font.family: root.bar.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              width: parent.width - s0ixWarnIcon.implicitWidth - parent.spacing
              anchors.verticalCenter: parent.verticalCenter
            }
          }
"""

OLD_3 = r"""  component InfoPair: Row {
    property string label: ""
    property string value: ""
    property color valueColor: root.bar.foreground

    width: parent.width
    spacing: Style.space(8)

    InfoLabel { text: label }
    Item { width: Math.max(0, parent.width - parent.children[0].implicitWidth - parent.children[2].implicitWidth - parent.spacing * 2); height: 1 }
    InfoValue { text: value; color: valueColor }
  }
"""

NEW_3 = r"""  component InfoPair: Item {
    property string label: ""
    property string value: ""
    property color valueColor: root.bar.foreground

    width: parent.width
    implicitHeight: Math.max(pairLabel.implicitHeight, pairValue.implicitHeight)

    InfoLabel {
      id: pairLabel
      text: parent.label
      elide: Text.ElideRight
      anchors.left: parent.left
      anchors.right: pairValue.left
      anchors.rightMargin: Style.space(8)
      anchors.verticalCenter: parent.verticalCenter
    }

    InfoValue {
      id: pairValue
      text: parent.value
      color: parent.valueColor
      anchors.right: parent.right
      anchors.verticalCenter: parent.verticalCenter
    }
  }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".battery-history.186.", suffix=".tmp")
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

# (old, new, label); file order top-to-bottom, applied bottom-to-top so no
# replacement disturbs a later anchor. A new=="" pair is a deletion: done
# when the old text is already gone.
pairs = [
    (OLD_0, NEW_0, 'standbyRemaining property'),
    (OLD_1, NEW_1, 'Stats flattens to one Row (sleep row moves to history)'),
    (OLD_2, NEW_2, 'history gains Deep sleep + Stand-by columns, shallow-sleep warning moves here'),
    (OLD_3, NEW_3, 'InfoPair becomes an anchored Item so pairs align across columns'),

]
applied = 0
out = raw
for old, new, label in reversed(pairs):
    if new == "":
        if old not in out:
            print("%s %s: already present, skipping" % (target, label))
            continue
    elif new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (target, out.count(new), label))
        print("%s %s: already present, skipping" % (target, label))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (target, out.count(old), label))
    out = out.replace(old, new, 1)
    applied += 1
    print("patched: %s %s" % (target, label))

if applied:
    _atomic_write(target, out)
    for _m, _want in (
        ('readonly property string standbyRemaining:', 1),
        ('Commons.I18n.t("power.deepSleep")', 1),
        ('Commons.I18n.t("power.standby")', 1),
        ('Commons.I18n.t("power.lastSleep")', 0),
        ('component InfoPair: Item {', 1),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))

