import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-remove"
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


edit('  exit 1\nfi\n\n# Now remove the theme directory for THEME_NAME\nrm -rf "$THEME_PATH"\nhexciri-notification-send "$(hexciri-i18n theme.removed)" "$THEME_NAME" || true\n',
     '  exit 1\nfi\n\n# Removing the theme in use would leave the desktop on a half-applied theme.\nCURRENT_THEME="$(cat "$HOME/.local/state/hexciri/current/theme.name" 2>/dev/null || true)"\nif [[ -n $CURRENT_THEME && $CURRENT_THEME == "$THEME_NAME" ]]; then\n  echo "Error: Theme \'$THEME_NAME\' is in use. Switch to another theme first." >&2\n  exit 1\nfi\n\n# Now remove the theme directory for THEME_NAME\nrm -rf "$THEME_PATH"\nhexciri-notification-send "$(hexciri-i18n theme.removed)" "$THEME_NAME" || true\n',
     'theme remove hunk 1')

print("theme remove guard: %d edits applied" % changed)
