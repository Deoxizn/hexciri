import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Port of upstream PR #24576: icons and proper names in removal notifications.
edit("bin/hexciri-theme-remove",
     'hexciri-notification-send "$(hexciri-i18n theme.removed)" "$THEME_NAME" || true',
     'DISPLAY_NAME=$(sed -E \'s/(^|-)([a-z])/\\1\\u\\2/g; s/-/ /g\' <<<"$THEME_NAME")\nhexciri-notification-send -u low -g 󰸌 "$(hexciri-i18n theme.removed)" "$DISPLAY_NAME" || true',
     "theme-remove notification icon + display name")

edit("bin/hexciri-icons-remove",
     'hexciri-notification-send "$(hexciri-i18n icons.removed)" "$SET_NAME" || true',
     'DISPLAY_NAME=$(sed -E \'s/(^|-)([a-z])/\\1\\u\\2/g; s/-/ /g\' <<<"$SET_NAME")\nhexciri-notification-send -u low -g 󰠱 "$(hexciri-i18n icons.removed)" "$DISPLAY_NAME" || true',
     "icons-remove notification icon + display name")

edit("bin/hexciri-games-vibes-remove",
     '''rm -rf "${VIBES:?}/$GAME_NAME"
hexciri-notification-send "$(hexciri-i18n games.vibesRemoved)" "$GAME_NAME" || true''',
     '''# The name Game Vibes shows, read before the page is gone.
TITLE=$(grep -Pzoi '<title>\\s*\\K[^<]*[^<\\s](?=\\s*</title>)' "$VIBES/$GAME_NAME/index.html" 2>/dev/null | head -zn1 | tr -d '\\0')

rm -rf "${VIBES:?}/$GAME_NAME"
hexciri-notification-send -u low -g 󰊴 "$(hexciri-i18n games.vibesRemoved)" "${TITLE:-$GAME_NAME}" || true''',
     "games-vibes-remove notification icon + title")

print("removal-notifications: %d edits applied" % changed)
