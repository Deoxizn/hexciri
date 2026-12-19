import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-qt"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


edit('\n[[ -f $CONFIG ]] || exit 0\n\n# The same icons hexciri-theme-set-gnome gives GTK: Adwaita, for every theme.\nicon_theme="Adwaita"\n\nif [[ $(jq -r \'.theme.iconTheme // empty\' "$CONFIG") == "$icon_theme" ]]; then\n  exit 0\n',
     '\n[[ -f $CONFIG ]] || exit 0\n\nCOLORS_FILE="$HOME/.local/state/hexciri/current/theme/colors.toml"\n\nensure_dark_icon_theme() {\n  local icon_dir="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hexciri-dark"\n  local index_file="$icon_dir/index.theme"\n  local desired tmp\n\n  IFS= read -r -d \'\' desired <<\'EOF\' || true\n[Icon Theme]\nName=Hexciri Dark\nComment=Adwaita icons with dark Breeze fallback for Qt apps\nInherits=Adwaita,breeze-dark,hicolor\nDirectories=16x16/actions\n\n[16x16/actions]\nSize=16\nContext=Actions\nType=Fixed\nEOF\n\n  mkdir -p "$icon_dir/16x16/actions"\n\n  if [[ -f $index_file ]] && cmp -s "$index_file" <(printf \'%s\' "$desired"); then\n    return 0\n  fi\n\n  tmp=$(mktemp "$icon_dir/.index.theme.XXXXXX")\n  if ! printf \'%s\' "$desired" >"$tmp" || ! chmod 644 "$tmp"; then\n    rm -f "$tmp"\n    return 1\n  fi\n  mv "$tmp" "$index_file"\n}\n\n# hexciri-theme-color resolves mode from colors.toml (`mode = "light"`), a\n# legacy light.mode marker beside it, or background luminance for user themes.\nmode=$(hexciri-theme-color --file "$COLORS_FILE" mode)\n\n# Keep Adwaita icons in common with GTK, but on dark themes inherit breeze-dark\n# before Qt\'s light breeze fallback so icons Adwaita lacks stay light on dark.\nif [[ $mode == "light" ]]; then\n  icon_theme="Adwaita"\nelse\n  ensure_dark_icon_theme\n  icon_theme="hexciri-dark"\nfi\n\nif [[ $(jq -r \'.theme.iconTheme // empty\' "$CONFIG") == "$icon_theme" ]]; then\n  exit 0\n',
     'theme-set-qt hunk 1')

print("dark Breeze fallback: %d edits applied" % changed)
