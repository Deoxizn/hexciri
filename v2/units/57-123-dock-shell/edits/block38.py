import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-shell-config"

with open(fp, encoding="utf-8") as f:
    s = f.read()

changed = 0


def edit(old, new, label):
    global s, changed
    if old in s:
        if s.count(old) != 1:
            sys.exit("ERROR: %s anchor occurs %d times, want 1" % (label, s.count(old)))
        s = s.replace(old, new, 1)
        changed += 1
        print("patched: %s" % label)
    elif new in s:
        print("%s: already present, skipping" % label)
    else:
        sys.exit("ERROR: %s anchor not found" % label)


edit(
    'CONFIG_FILE="$HOME/.config/hexciri/shell.json"\n'
    'DEFAULTS_FILE="$HEXCIRI_PATH/config/hexciri/shell.json"\n',
    'CONFIG_FILE="$HOME/.config/hexciri/shell.json"\n'
    'DEFAULTS_FILE="$HEXCIRI_PATH/config/shell.json"\n'
    'THEME_LAYOUT="$HOME/.local/state/hexciri/current/theme/unpacked/shell.json"\n',
    "shell-config THEME_LAYOUT",
)

edit(
    'source_file() {\n'
    '  if [[ -s $CONFIG_FILE ]]; then\n'
    '    printf \'%s\\n\' "$CONFIG_FILE"\n'
    '  else\n'
    '    printf \'%s\\n\' "$DEFAULTS_FILE"\n'
    '  fi\n'
    '}\n',
    'source_file() {\n'
    '  if [[ -s $CONFIG_FILE ]]; then\n'
    '    printf \'%s\\n\' "$CONFIG_FILE"\n'
    '  else\n'
    '    printf \'%s\\n\' "$DEFAULTS_FILE"\n'
    '  fi\n'
    '}\n'
    '\n'
    '# What the shell shows when the theme in use sets some of it.\n'
    'themed_config() {\n'
    '  [[ -f $THEME_LAYOUT ]] && hexciri-shell shell listShellConfig 2>/dev/null\n'
    '}\n'
    '\n'
    '# With no shell running it is the file alone, for reading and for changing.\n'
    'shown_config() {\n'
    '  themed_config || cat "$(source_file)"\n'
    '}\n',
    "shell-config themed_config/shown_config",
)

edit(
    '  _SHELL_CONFIG_TMP=""\n'
    '  refresh_shell_config\n'
    '}\n',
    '  _SHELL_CONFIG_TMP=""\n'
    '  refresh_shell_config\n'
    '}\n'
    '\n'
    '# Drops the changes made over the theme\'s: a whole section, or one key of it.\n'
    'drop_theme_edits() {\n'
    '  local state="$HOME/.local/state/hexciri" edits\n'
    '  [[ -f $state/theme-layout-edits.json && -f $state/current/theme.name ]] || return 0\n'
    '  if edits=$(jq -c --rawfile theme "$state/current/theme.name" \\\n'
    '    \'delpaths([[$theme | rtrimstr("\\n")] + $ARGS.positional])\' "$state/theme-layout-edits.json" --args "$@" 2>/dev/null); then\n'
    '    printf \'%s\\n\' "$edits" >"$state/theme-layout-edits.json"\n'
    '  fi\n'
    '}\n'
    '\n'
    '# Resets the lock screen setup: the user\'s own, and the changes they made to the theme\'s.\n'
    'commit_defaults() {\n'
    '  local section="$1"\n'
    '  drop_theme_edits "$section"\n'
    '  shift\n'
    '  THEME_LAYOUT="" commit "$@"\n'
    '}\n',
    "shell-config drop_theme_edits/commit_defaults",
)

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("shell-config lock/theme layout helpers: %d edits applied" % changed)
