#!/usr/bin/env bash
# Focused test for theme icon-theme selection (unit 07-31-theme-set-gnome).
#
# Usage: theme-icons-test.sh <FORK_OUT>
#
# Drives the real hexciri-theme-set-gnome and hexciri-theme-set-qt in an
# isolated HOME with stub gsettings/dconf, verifying:
#   - a theme's icons.theme is applied to GTK settings.ini + gsettings and Qt
#     when that icon theme is installed under ~/.local/share/icons
#   - a missing named icon theme falls back to Yaru-blue when installed,
#     else Adwaita
#   - a theme without icons.theme uses Yaru-blue when installed, else Adwaita
#   - Qt on plain dark Adwaita keeps the existing hexciri-dark fallback
set -euo pipefail

FORK_OUT="${1:?usage: theme-icons-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
for _f in bin/hexciri-theme-set-gnome bin/hexciri-theme-set-qt bin/hexciri-theme-color; do
  [ -x "$FORK_OUT/$_f" ] || { echo "test: missing executable $FORK_OUT/$_f" >&2; exit 1; }
done
command -v jq >/dev/null 2>&1 || { echo "test: jq required" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP" 2>/dev/null || true' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}

HOME_T="$TMP/home"
STUB="$TMP/bin"
LOG="$TMP/gsettings.log"
mkdir -p "$STUB" "$HOME_T/.local/state/hexciri/current/theme" \
  "$HOME_T/.config/qtengine" "$TMP/cache" "$TMP/state" "$TMP/datadirs"
: > "$LOG"
printf 'mode = "dark"\nbackground = "#101010"\nforeground = "#f0f0f0"\naccent = "#4488cc"\n' \
  >"$HOME_T/.local/state/hexciri/current/theme/colors.toml"
printf '{"theme":{}}\n' >"$HOME_T/.config/qtengine/config.json"

cat > "$STUB/gsettings" <<'EOF'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$GSETTINGS_LOG"
EOF
cat > "$STUB/dconf" <<'EOF'
#!/usr/bin/env bash
if [[ ${1:-} == dump ]]; then
  exit 0
fi
exit 0
EOF
chmod +x "$STUB/gsettings" "$STUB/dconf"

run_env() {
  env HOME="$HOME_T" \
    XDG_CONFIG_HOME="$HOME_T/.config" \
    XDG_DATA_HOME="$HOME_T/.local/share" \
    XDG_STATE_HOME="$TMP/state" \
    XDG_CACHE_HOME="$TMP/cache" \
    XDG_DATA_DIRS="$TMP/datadirs" \
    DBUS_SESSION_BUS_ADDRESS="unix:path=$TMP/fake-bus" \
    GSETTINGS_LOG="$LOG" \
    PATH="$STUB:$FORK_OUT/bin:/usr/bin:/bin" \
    "$@"
}

install_icon_theme() {
  local name="$1"
  mkdir -p "$HOME_T/.local/share/icons/$name"
  printf '[Icon Theme]\nName=%s\n' "$name" >"$HOME_T/.local/share/icons/$name/index.theme"
}
remove_icon_themes() {
  rm -rf "$HOME_T/.local/share/icons"
}

check_gtk() {
  local want="$1" label="$2"
  grep -qx "gtk-icon-theme-name=$want" "$HOME_T/.config/gtk-3.0/settings.ini" || fail "$label: gtk-3 settings.ini icon theme is not $want"
  grep -qx "gtk-icon-theme-name=$want" "$HOME_T/.config/gtk-4.0/settings.ini" || fail "$label: gtk-4 settings.ini icon theme is not $want"
  grep -q "icon-theme $want$" "$LOG" || fail "$label: gsettings icon-theme not set to $want"
}

check_qt() {
  local want="$1" label="$2"
  local got
  got="$(jq -r '.theme.iconTheme // empty' "$HOME_T/.config/qtengine/config.json")"
  [[ "$got" == "$want" ]] || fail "$label: qt iconTheme is '$got', want '$want'"
}

# 1. Theme declares an installed icon theme: both GTK and Qt follow it.
install_icon_theme "Yaru-sage-dark"
install_icon_theme "Yaru-blue"
printf 'Yaru-sage-dark\n' >"$HOME_T/.local/state/hexciri/current/theme/icons.theme"
: > "$LOG"
run_env hexciri-theme-set-gnome
check_gtk "Yaru-sage-dark" "declared installed"
run_env hexciri-theme-set-qt
check_qt "Yaru-sage-dark" "declared installed"
echo "ok: declared icons.theme applied to GTK + Qt"

# 2. Declared icon theme missing: Yaru-blue when installed.
printf 'Yaru-missing\n' >"$HOME_T/.local/state/hexciri/current/theme/icons.theme"
: > "$LOG"
run_env hexciri-theme-set-gnome
check_gtk "Yaru-blue" "missing declared falls back to Yaru-blue"
run_env hexciri-theme-set-qt
check_qt "Yaru-blue" "missing declared falls back to Yaru-blue (qt)"
echo "ok: missing declared icons.theme falls back to Yaru-blue"

# 3. No icons.theme: Yaru-blue when installed, matching old Omarchy default.
rm -f "$HOME_T/.local/state/hexciri/current/theme/icons.theme"
: > "$LOG"
run_env hexciri-theme-set-gnome
check_gtk "Yaru-blue" "no icons.theme falls back to Yaru-blue"
echo "ok: theme without icons.theme uses Yaru-blue when installed"

# 4. No Yaru at all: Adwaita for GTK, hexciri-dark for dark Qt.
remove_icon_themes
: > "$LOG"
run_env hexciri-theme-set-gnome
check_gtk "Adwaita" "no Yaru falls back to Adwaita"
run_env hexciri-theme-set-qt
check_qt "hexciri-dark" "no Yaru dark Qt keeps hexciri-dark"
[[ -f "$HOME_T/.local/share/icons/hexciri-dark/index.theme" ]] || fail "hexciri-dark index.theme missing"
echo "ok: no Yaru installed falls back to Adwaita and keeps hexciri-dark for dark Qt"

# 5. Declared missing with no Yaru-blue installed: Adwaita.
printf 'Yaru-sage-dark\n' >"$HOME_T/.local/state/hexciri/current/theme/icons.theme"
: > "$LOG"
run_env hexciri-theme-set-gnome
check_gtk "Adwaita" "missing declared without Yaru-blue falls back to Adwaita"
run_env hexciri-theme-set-qt
check_qt "hexciri-dark" "missing declared without Yaru-blue dark Qt falls back to hexciri-dark"
echo "ok: missing declared without Yaru-blue falls back to Adwaita"

echo "theme-icons test passed"
