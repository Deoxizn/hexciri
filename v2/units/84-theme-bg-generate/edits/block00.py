import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the theme-bg-generate fallback" % rel)

# Anchor on the colors.toml/alacritty block + the top-level
# CHOSEN_THEME_BACKGROUND assignment. (The other CHOSEN_THEME_BACKGROUND
# occurrence sits indented inside choose_theme_background(), so the
# unindented anchor below is already unique; the alacritty block pins
# the exact upstream insertion point.)
ANCHOR = ('# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n'
          'if [[ ! -f $NEXT_THEME_PATH/colors.toml && -f $NEXT_THEME_PATH/alacritty.toml ]]; then\n'
          '  hexciri-theme-colors-from-alacritty "$NEXT_THEME_PATH"\n'
          'fi\n'
          '\n'
          'CHOSEN_THEME_BACKGROUND=""\n')
NEW = ('# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n'
       'if [[ ! -f $NEXT_THEME_PATH/colors.toml && -f $NEXT_THEME_PATH/alacritty.toml ]]; then\n'
       '  hexciri-theme-colors-from-alacritty "$NEXT_THEME_PATH"\n'
       'fi\n'
       '\n'
       '# A theme with no backgrounds, its own or the user\'s, gets one drawn from its colors.\n'
       'if [[ -z $(find -L "$NEXT_THEME_PATH/backgrounds" "$HOME/.config/hexciri/backgrounds/$THEME_NAME" -maxdepth 1 -type f \\\n'
       "  \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.webp' \\\n"
       "     -o -iname '*.mp4' -o -iname '*.m4v' -o -iname '*.mov' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.avi' \\) \\\n"
       '  -print -quit 2>/dev/null) ]]; then\n'
       '  hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true\n'
       'fi\n'
       '\n'
       'CHOSEN_THEME_BACKGROUND=""\n')

if NEW in s:
    print("theme-set bg-generate fallback already present, skipping")
else:
    if s.count(ANCHOR) != 1:
        _die('theme-set fallback anchor occurs %d times, want exactly 1' % s.count(ANCHOR))
    s = s.replace(ANCHOR, NEW, 1)
    if s.count('hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true') != 1:
        _die('theme-set fallback call occurs %d times after the edit, want exactly 1' % s.count('hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true'))
    if 'packaged_backgrounds=' in s:
        _die('theme-set gained the packaged-backgrounds machinery, which patch 84 deliberately does not port')
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: theme-bg-generate fallback call added to %s (PR #20097 slice)" % rel)
