import os
import sys

root = sys.argv[1]
gn = root + "/bin/hexciri-theme-set-gnome"
with open(gn) as f:
    _g = f.read()
_g_lines = ['#!/bin/bash', '', '# omarchy:summary=Apply the current theme to GNOME color mode and icon settings', '# omarchy:hidden=true', '# Hexciri (2026-11-24): also writes ~/.config/gtk-3.0/gtk-4.0/settings.ini.', '# Upstream only set gsettings and exited before doing anything with no DBus', '# session, so the GTK file picker (xdg-desktop-portal, GTK4) stayed light:', '# on Wayland GTK reads the theme from dconf, not settings.ini, and the', '# installer runs from tty3 with no bus, so dconf was never set. And the theme', '# name it set, Adwaita-dark, is not a theme name: Adwaita dark form is a', '# variant selected by prefer-dark-theme / color-scheme, naming Adwaita-dark', '# falls back to light Adwaita while prefer-dark flips the foreground light,', '# white-on-white. Theme name is Adwaita in both files and in dconf; dark', '# comes from prefer-dark.', 'THEME_DIR=$HOME/.local/state/hexciri/current/theme', 'COLORS_FILE="$THEME_DIR/colors.toml"', 'mode=$(hexciri-theme-color --file "$COLORS_FILE" mode)', 'if [[ $mode == "light" ]]; then', '  _dark=false; _scheme=prefer-light', 'else', '  _dark=true; _scheme=prefer-dark', 'fi', 'for _ver in 3.0 4.0; do', '  mkdir -p "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$_ver"', '  cat > "${XDG_CONFIG_HOME:-$HOME/.config}/gtk-$_ver/settings.ini" <<GTK_EOF', '[Settings]', 'gtk-theme-name=Adwaita', 'gtk-icon-theme-name=Adwaita', 'gtk-application-prefer-dark-theme=$_dark', 'gtk-font-name=Noto Sans 11', 'GTK_EOF', 'done', 'unset _ver', '# One dconf dump up front; gsettings writes only when the value differs', '# (#20131: a theme switch used to fork gsettings once per key, unconditionally).', '_current_dconf=""', 'if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then', '  _current_dconf=$(dconf dump /org/gnome/desktop/interface/ 2>/dev/null || true)', 'elif command -v dbus-run-session >/dev/null 2>&1; then', '  _current_dconf=$(dbus-run-session -- dconf dump /org/gnome/desktop/interface/ 2>/dev/null || true)', 'fi', '_set_if_changed() {', '  local key="$1" value="$2"', '  [[ $\'\\n\'$_current_dconf$\'\\n\' == *$\'\\n\'"$key=\'$value\'"$\'\\n\'* ]] && return 0', '  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then', '    gsettings set org.gnome.desktop.interface "$key" "$value"', '  elif command -v dbus-run-session >/dev/null 2>&1; then', '    dbus-run-session -- gsettings set org.gnome.desktop.interface "$key" "$value"', '  fi', '}', '_set_gtk() {', '  _set_if_changed color-scheme "$_scheme"', '  _set_if_changed gtk-theme "Adwaita"', '  _set_if_changed icon-theme "Adwaita"', '}', '_set_gtk']
_g_new = chr(10).join(_g_lines) + chr(10)
if _g != _g_new:
    with open(gn, "w") as f:
        f.write(_g_new)
    print("  fork patch: theme-set-gnome writes gtk-3.0/gtk-4.0 settings.ini + dconf (Adwaita, prefer-dark)")
else:
    print("theme-set-gnome already patched, skipping")
