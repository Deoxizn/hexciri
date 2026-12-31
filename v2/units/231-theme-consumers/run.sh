#!/usr/bin/env bash
# Unit 231-theme-consumers: session 3 of #8720 (consumers on the primitive kit).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-231}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

CHANGED=0
step "Porting #8720 theme consumers (unit 231)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  case "$(cat "$_PY_OUT")" in
    *patched:*) CHANGED=1 ;;
  esac
  rm -f "$_PY_OUT"
done
unset _b

for _f in \
  shell/Commons/BorderGeometry.js \
  shell/Commons/Color.qml \
  shell/Commons/Style.qml \
  shell/Commons/qmldir \
  shell/Ui/CornerRectangle.qml \
  shell/Ui/SurfaceShadow.qml \
  shell/Ui/BorderSurface.qml \
  shell/Ui/BorderOverlay.qml \
  shell/Ui/qmldir \
  shell/plugins/bar/Bar.qml \
  shell/plugins/background/Background.qml \
  shell/plugins/clipboard/Clipboard.qml \
  shell/plugins/bar/widgets/Tray.qml \
  shell/plugins/agents/Panel.qml; do
  [ -f "$FORK_OUT/$_f" ] || unit_die "$UNIT_ID" "missing consumer output: $_f"
done
unset _f

# No omarchy-named references in the new primitive/Ui files.
if grep -rn 'omarchy\|Omarchy' \
  "$FORK_OUT/shell/Commons/BorderGeometry.js" \
  "$FORK_OUT/shell/Ui/CornerRectangle.qml" \
  "$FORK_OUT/shell/Ui/SurfaceShadow.qml" \
  "$FORK_OUT/shell/Ui/BorderSurface.qml" 2>/dev/null | grep -q .; then
  unit_die "$UNIT_ID" "omarchy reference leaked into new primitive/Ui files"
fi

# Brace balance on every modified QML file (cheap load-shape guard).
for _q in \
  "$FORK_OUT/shell/Commons/Color.qml" \
  "$FORK_OUT/shell/Commons/Style.qml" \
  "$FORK_OUT/shell/Ui/CornerRectangle.qml" \
  "$FORK_OUT/shell/Ui/SurfaceShadow.qml" \
  "$FORK_OUT/shell/Ui/BorderSurface.qml" \
  "$FORK_OUT/shell/Ui/BorderOverlay.qml" \
  "$FORK_OUT/shell/plugins/bar/Bar.qml" \
  "$FORK_OUT/shell/plugins/clipboard/Clipboard.qml" \
  "$FORK_OUT/shell/plugins/bar/widgets/Tray.qml" \
  "$FORK_OUT/shell/plugins/agents/Panel.qml"; do
  _open=$(tr -cd '{' < "$_q" | wc -c)
  _close=$(tr -cd '}' < "$_q" | wc -c)
  [ "$_open" = "$_close" ] || unit_die "$UNIT_ID" "unbalanced braces in $_q ($_open open, $_close close)"
done
unset _q _open _close

_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-consumers-qml-test.sh"
[ -f "$_TEST" ] || unit_die "$UNIT_ID" "consumer QML test missing: $_TEST"
bash "$_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "consumer QML load test failed"
unset _TEST

_WIDGET_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-widgets-test.sh"
[ -f "$_WIDGET_TEST" ] || unit_die "$UNIT_ID" "widget QML test missing: $_WIDGET_TEST"
bash "$_WIDGET_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "widget helpers test failed"
unset _WIDGET_TEST

_LAYOUT_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-layout-test.sh"
[ -f "$_LAYOUT_TEST" ] || unit_die "$UNIT_ID" "theme layout test missing: $_LAYOUT_TEST"
bash "$_LAYOUT_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "theme layout test failed"
unset _LAYOUT_TEST

_SURFACE_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-surface-test.sh"
[ -f "$_SURFACE_TEST" ] || unit_die "$UNIT_ID" "theme surface test missing: $_SURFACE_TEST"
bash "$_SURFACE_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "theme surface test failed"
unset _SURFACE_TEST

_SCREEN_TEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-screensaver-test.sh"
[ -f "$_SCREEN_TEST" ] || unit_die "$UNIT_ID" "theme screensaver test missing: $_SCREEN_TEST"
bash "$_SCREEN_TEST" "$FORK_OUT" || unit_die "$UNIT_ID" "theme screensaver test failed"
unset _SCREEN_TEST

if [ "${HEXCIRI_VISUAL_TEST:-0}" = "1" ]; then
  _VTEST="$HEXCIRI_REPO_ROOT/v2/tests/theme-consumers-visual-test.sh"
  if [ -f "$_VTEST" ]; then
    bash "$_VTEST" "$FORK_OUT" || unit_die "$UNIT_ID" "consumer live visual test failed"
  fi
  unset _VTEST
fi

if [ "$CHANGED" = "1" ]; then
  info "  theme-consumers: primitives + Ui scaffolding + Bar/Clipboard/Tray/agents Panel patched (legacy defaults kept)"
else
  info "  theme-consumers: already patched, skipping"
fi
