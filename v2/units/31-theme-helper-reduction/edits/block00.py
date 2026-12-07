import sys

root = sys.argv[1]
changed = []

COLOR = "bin/hexciri-theme-color"
GLASS = "bin/hexciri-theme-set-glass"
GNOME = "bin/hexciri-theme-set-gnome"

OLD_MIX = r'''# Mix two hex colors. Amount may be a fraction (0.30) or percentage (30%).
mix_color() {
  local start="${1#\#}"
  local end="${2#\#}"
  local amount="$3"

  awk -v start="$start" -v end="$end" -v amount="$amount" '
    function hex_value(char) {
      return index("0123456789abcdef", tolower(char)) - 1
    }

    function hex_pair_to_int(hex, idx) {
      return hex_value(substr(hex, idx, 1)) * 16 + hex_value(substr(hex, idx + 1, 1))
    }

    BEGIN {
      if (amount ~ /%$/) {
        sub(/%$/, "", amount)
        amount = amount / 100
      } else {
        amount += 0
        if (amount > 1) amount = amount / 100
      }

      if (amount < 0) amount = 0
      if (amount > 1) amount = 1

      start_r = hex_pair_to_int(start, 1)
      start_g = hex_pair_to_int(start, 3)
      start_b = hex_pair_to_int(start, 5)
      end_r = hex_pair_to_int(end, 1)
      end_g = hex_pair_to_int(end, 3)
      end_b = hex_pair_to_int(end, 5)

      red = int(start_r * (1 - amount) + end_r * amount + 0.5)
      green = int(start_g * (1 - amount) + end_g * amount + 0.5)
      blue = int(start_b * (1 - amount) + end_b * amount + 0.5)

      printf "#%02x%02x%02x\n", red, green, blue
    }
  '
}'''

NEW_MIX = r'''# Mix two hex colors into REPLY. Amount may be a fraction (0.30) or percentage (30%).
mix_color() {
  local start="${1#\#}"
  local end="${2#\#}"
  local amount="${3%%%}"
  local scaled=0 int_part frac_part start_r start_g start_b end_r end_g end_b red green blue

  [[ $start =~ ^[0-9A-Fa-f]{6}$ ]] || start="000000"
  [[ $end =~ ^[0-9A-Fa-f]{6}$ ]] || end="000000"

  if [[ $3 == *% ]]; then
    if [[ $amount == *.* ]]; then
      int_part=${amount%%.*}
      frac_part="${amount#*.}00"
      scaled=$(( 10#${int_part:-0} * 100 + 10#${frac_part:0:2} ))
    else
      scaled=$(( 10#${amount:-0} * 100 ))
    fi
  elif [[ $amount == *.* ]]; then
    int_part=${amount%%.*}
    frac_part="${amount#*.}0000"
    scaled=$(( 10#${int_part:-0} * 10000 + 10#${frac_part:0:4} ))
    if (( scaled > 10000 )); then
      scaled=$(( scaled / 100 ))
    fi
  else
    scaled=$(( 10#${amount:-0} * 100 ))
    if (( scaled == 100 )); then
      scaled=10000
    fi
  fi

  (( scaled < 0 )) && scaled=0
  (( scaled > 10000 )) && scaled=10000

  start_r=$(( 16#${start:0:2} ))
  start_g=$(( 16#${start:2:2} ))
  start_b=$(( 16#${start:4:2} ))
  end_r=$(( 16#${end:0:2} ))
  end_g=$(( 16#${end:2:2} ))
  end_b=$(( 16#${end:4:2} ))

  red=$(( (start_r * (10000 - scaled) + end_r * scaled + 5000) / 10000 ))
  green=$(( (start_g * (10000 - scaled) + end_g * scaled + 5000) / 10000 ))
  blue=$(( (start_b * (10000 - scaled) + end_b * scaled + 5000) / 10000 ))

  printf -v REPLY '#%02x%02x%02x' "$red" "$green" "$blue"
}'''

OLD_GNOME_SET_GTK = r'''_set_gtk() {
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    gsettings set org.gnome.desktop.interface color-scheme "$_scheme"
    gsettings set org.gnome.desktop.interface gtk-theme "Adwaita"
    gsettings set org.gnome.desktop.interface icon-theme "Adwaita"
  elif command -v dbus-run-session >/dev/null 2>&1; then
    dbus-run-session -- gsettings set org.gnome.desktop.interface color-scheme "$_scheme"
    dbus-run-session -- gsettings set org.gnome.desktop.interface gtk-theme "Adwaita"
    dbus-run-session -- gsettings set org.gnome.desktop.interface icon-theme "Adwaita"
  fi
}'''

NEW_GNOME_SET_GTK = r'''# One dconf dump up front; gsettings writes only when the value differs
# (#20131: a theme switch used to fork gsettings once per key, unconditionally).
_current_dconf=""
if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
  _current_dconf=$(dconf dump /org/gnome/desktop/interface/ 2>/dev/null || true)
elif command -v dbus-run-session >/dev/null 2>&1; then
  _current_dconf=$(dbus-run-session -- dconf dump /org/gnome/desktop/interface/ 2>/dev/null || true)
fi
_set_if_changed() {
  local key="$1" value="$2"
  [[ $'\n'$_current_dconf$'\n' == *$'\n'"$key='$value'"$'\n'* ]] && return 0
  if [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]]; then
    gsettings set org.gnome.desktop.interface "$key" "$value"
  elif command -v dbus-run-session >/dev/null 2>&1; then
    dbus-run-session -- gsettings set org.gnome.desktop.interface "$key" "$value"
  fi
}
_set_gtk() {
  _set_if_changed color-scheme "$_scheme"
  _set_if_changed gtk-theme "Adwaita"
  _set_if_changed icon-theme "Adwaita"
}'''

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    (COLOR,
     'COLORS_DIR=$(dirname "$COLORS_FILE")',
     'if [[ $COLORS_FILE == */* ]]; then\n  COLORS_DIR=${COLORS_FILE%/*}\n  [[ -n $COLORS_DIR ]] || COLORS_DIR="/"\nelse\n  COLORS_DIR="."\nfi',
     "theme-color: dirname fork replaced by parameter expansion"),
    (COLOR,
     OLD_MIX,
     NEW_MIX,
     "theme-color: mix_color awk rewritten as bash integer math"),
    (COLOR,
     '    lum=$(( $(printf "%d" "0x${bg_hex:0:2}") + $(printf "%d" "0x${bg_hex:2:2}") + $(printf "%d" "0x${bg_hex:4:2}") ))',
     '    lum=$(( 16#${bg_hex:0:2} + 16#${bg_hex:2:2} + 16#${bg_hex:4:2} ))',
     "theme-color: luminance sum via 16# arithmetic"),
    (COLOR,
     '  [[ ${THEME_COLORS[brown]} ]]      || THEME_COLORS[brown]=$(mix_color "${THEME_COLORS[orange]}" "#000000" 50%)',
     '  if [[ -z ${THEME_COLORS[brown]} ]]; then mix_color "${THEME_COLORS[orange]}" "#000000" 50%; THEME_COLORS[brown]="$REPLY"; fi',
     "theme-color: brown uses REPLY, no command substitution"),
    (COLOR,
     '  [[ ${THEME_COLORS[dark_background]} ]]   || THEME_COLORS[dark_background]=$(mix_color "${THEME_COLORS[background]}" "#000000" 25%)',
     '  if [[ -z ${THEME_COLORS[dark_background]} ]]; then mix_color "${THEME_COLORS[background]}" "#000000" 25%; THEME_COLORS[dark_background]="$REPLY"; fi',
     "theme-color: dark_background uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[darker_background]} ]] || THEME_COLORS[darker_background]=$(mix_color "${THEME_COLORS[background]}" "#000000" 50%)',
     '  if [[ -z ${THEME_COLORS[darker_background]} ]]; then mix_color "${THEME_COLORS[background]}" "#000000" 50%; THEME_COLORS[darker_background]="$REPLY"; fi',
     "theme-color: darker_background uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_red]} ]]    || THEME_COLORS[bright_red]=$(mix_color "${THEME_COLORS[red]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_red]} ]]; then mix_color "${THEME_COLORS[red]}" "#ffffff" 20%; THEME_COLORS[bright_red]="$REPLY"; fi',
     "theme-color: bright_red uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_yellow]} ]] || THEME_COLORS[bright_yellow]=$(mix_color "${THEME_COLORS[yellow]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_yellow]} ]]; then mix_color "${THEME_COLORS[yellow]}" "#ffffff" 20%; THEME_COLORS[bright_yellow]="$REPLY"; fi',
     "theme-color: bright_yellow uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_green]} ]]  || THEME_COLORS[bright_green]=$(mix_color "${THEME_COLORS[green]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_green]} ]]; then mix_color "${THEME_COLORS[green]}" "#ffffff" 20%; THEME_COLORS[bright_green]="$REPLY"; fi',
     "theme-color: bright_green uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_cyan]} ]]   || THEME_COLORS[bright_cyan]=$(mix_color "${THEME_COLORS[cyan]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_cyan]} ]]; then mix_color "${THEME_COLORS[cyan]}" "#ffffff" 20%; THEME_COLORS[bright_cyan]="$REPLY"; fi',
     "theme-color: bright_cyan uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_blue]} ]]   || THEME_COLORS[bright_blue]=$(mix_color "${THEME_COLORS[blue]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_blue]} ]]; then mix_color "${THEME_COLORS[blue]}" "#ffffff" 20%; THEME_COLORS[bright_blue]="$REPLY"; fi',
     "theme-color: bright_blue uses REPLY"),
    (COLOR,
     '  [[ ${THEME_COLORS[bright_magenta]} ]] || THEME_COLORS[bright_magenta]=$(mix_color "${THEME_COLORS[magenta]}" "#ffffff" 20%)',
     '  if [[ -z ${THEME_COLORS[bright_magenta]} ]]; then mix_color "${THEME_COLORS[magenta]}" "#ffffff" 20%; THEME_COLORS[bright_magenta]="$REPLY"; fi',
     "theme-color: bright_magenta uses REPLY"),
    (GLASS,
     r'''glass foot.ini '[colors-dark]' \
  '^[[:space:]]*blur[[:space:]]*=' 'blur=yes' || status=1
# GTK only asks Hyprland for blur under a CSS backdrop-filter, which Ghostty
# takes as custom CSS and reloads live; its background-blur speaks only KDE's
# blur protocol.
glass ghostty.conf '' \
  '' "gtk-custom-css = $HEXCIRI_PATH/default/gtk/glass.css" || status=1

# Glassy used to give these a see-through background of their own as well,
# which doubled up with the window fade. Glassing them with no settings takes
# out a block an earlier glassy left in the current theme.
for file in alacritty.toml kitty.conf btop.theme; do
  glass "$file" '' || status=1
done''',
     r'''if [[ $GLASSY == "true" ]]; then
  glass foot.ini '[colors-dark]' \
    '^[[:space:]]*blur[[:space:]]*=' 'blur=yes' || status=1
  # GTK only asks Hyprland for blur under a CSS backdrop-filter, which Ghostty
  # takes as custom CSS and reloads live; its background-blur speaks only KDE's
  # blur protocol.
  glass ghostty.conf '' \
    '' "gtk-custom-css = $HEXCIRI_PATH/default/gtk/glass.css" || status=1

  # Glassy used to give these a see-through background of their own as well,
  # which doubled up with the window fade. Glassing them with no settings takes
  # out a block an earlier glassy left in the current theme.
  for file in alacritty.toml kitty.conf btop.theme; do
    glass "$file" '' || status=1
  done
else
  # When glassy is off, scan all theme files in a single grep rather than
  # forking once per file on every theme switch.
  candidates=()
  for file in foot.ini ghostty.conf alacritty.toml kitty.conf btop.theme; do
    [[ -f $THEME_DIR/$file ]] && candidates+=("$THEME_DIR/$file")
  done
  if (( ${#candidates[@]} > 0 )); then
    while IFS= read -r matched; do
      remove_block "$matched" "#" "" || status=1
    done < <(grep -lF "# hexciri-glass begin" "${candidates[@]}" 2>/dev/null || true)
  fi
fi''',
     "glass: glassy-off scans once with grep -lF instead of a fork per file"),
    (GNOME,
     OLD_GNOME_SET_GTK,
     NEW_GNOME_SET_GTK,
     "gnome: one dconf dump, gsettings only when changed (fork _set_gtk adaptation)"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("theme-helper-reduction patch: %d file edits applied" % len(changed))
