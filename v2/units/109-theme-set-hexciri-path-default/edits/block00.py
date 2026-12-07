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
    _die("%s not in fork output, cannot default HEXCIRI_PATH" % rel)

# Anchor on the USER_THEMES_PATH / HEXCIRI_THEMES_PATH pair at the top of
# the script. No other file in the fork sets HEXCIRI_THEMES_PATH, and the
# pair is unique inside theme-set.
ANCHOR = ('USER_THEMES_PATH="$HOME/.config/hexciri/themes"\n'
          'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"\n')
NEW = ('USER_THEMES_PATH="$HOME/.config/hexciri/themes"\n'
       '# HEXCIRI_PATH is set by install.sh but never exported, so a theme-set\n'
       '# run from the installer (fresh install, update) sees it unset and\n'
       '# resolves themes from "/themes" instead of /usr/share/hexciri/themes:\n'
       '# the default theme apply fails with "Theme \'<name>\' does not exist"\n'
       '# and the install finishes with no theme staged and no background link.\n'
       '# Default it here, and export it so the theme-set-* helpers see the\n'
       '# same path. A caller that already sets HEXCIRI_PATH is untouched.\n'
       'HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"\n'
       'export HEXCIRI_PATH\n'
       'HEXCIRI_THEMES_PATH="$HEXCIRI_PATH/themes"\n')

if NEW in s:
    print("theme-set HEXCIRI_PATH default already present, skipping")
else:
    if s.count(ANCHOR) != 1:
        _die('theme-set HEXCIRI_PATH anchor occurs %d times, want exactly 1' % s.count(ANCHOR))
    s = s.replace(ANCHOR, NEW, 1)
    if s.count('HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"') != 1:
        _die('theme-set HEXCIRI_PATH default occurs %d times after the edit, want exactly 1' % s.count('HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"'))
    if s.count('export HEXCIRI_PATH') != 1:
        _die('theme-set HEXCIRI_PATH export occurs %d times after the edit, want exactly 1' % s.count('export HEXCIRI_PATH'))
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: HEXCIRI_PATH default + export added to %s" % rel)
