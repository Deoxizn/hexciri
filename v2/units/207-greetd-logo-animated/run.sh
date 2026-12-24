#!/usr/bin/env bash
# Unit 207-greetd-logo-animated: animated Hexciri wordmark in the greetd
# greeter QML (TTFx print reveal, theme colors, static fallback).
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-207}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"

_LOGO="$FORK_OUT/default/splash/ui/Logo.qml"
[ -f "$_LOGO" ] || unit_die "$UNIT_ID" "default/splash/ui/Logo.qml missing, unit 179 must run first"

# Restore executable bits not applicable; validate QML brace balance.
_open=$(tr -cd '{' < "$_LOGO" | wc -c)
_close=$(tr -cd '}' < "$_LOGO" | wc -c)
[ "$_open" = "$_close" ] || unit_die "$UNIT_ID" "unbalanced braces in $_LOGO ($_open open, $_close close)"

# Key markers.
grep -q 'property real reveal' "$_LOGO" || unit_die "$UNIT_ID" "Logo.qml missing reveal property"
grep -q 'NumberAnimation' "$_LOGO" || unit_die "$UNIT_ID" "Logo.qml missing NumberAnimation"
grep -q 'staticMode' "$_LOGO" || unit_die "$UNIT_ID" "Logo.qml missing staticMode fallback"
grep -q 'reveal: staticMode ? 1 : 0' "$_LOGO" || unit_die "$UNIT_ID" "Logo.qml static fallback not wired"

# Fingerprint hint must remain intact in greeter.qml (unit 180); this unit
# does not touch greeter.qml, so just assert it still has the hint.
_GREETER="$FORK_OUT/default/splash/ui/greeter.qml"
[ -f "$_GREETER" ] || unit_die "$UNIT_ID" "greeter.qml missing"
grep -q 'Press Enter on an empty password to use the fingerprint reader' "$_GREETER" || unit_die "$UNIT_ID" "fingerprint hint missing from greeter.qml"

# No omarchy paths.
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy' "$_LOGO" 2>/dev/null | grep -q .; then
  unit_die "$UNIT_ID" "omarchy path survived in Logo.qml"
fi

info "  greetd-logo-animated: animated Hexciri wordmark staged (TTFx print reveal, static fallback, fingerprint hint intact)"
