import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


path = root + "/" + rel
try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot merge the theme.toml flow" % rel)

MARK = "# Hexciri (8720): a theme.toml is the whole theme"
if MARK in s:
    print("theme-set theme.toml flow: already present, skipping")
    sys.exit(0)

# 1. Keep the current background across a light/dark mode switch (theme-mode
#    sets HEXCIRI_THEME_KEEP_BACKGROUND=1). Matches upstream #8720's placement
#    before the background cycling index; Hexciri env name, not the upstream
#    unrenamed OMARCHY_THEME_KEEP_BACKGROUND.
OLD_KEEP = (
    "    index=-1\n"
    "    for i in \"${!backgrounds[@]}\"; do\n"
    "      if [[ ${backgrounds[$i]} == $current_background ]]; then\n"
    "        index=$i\n"
    "        break\n"
    "      fi\n"
    "    done\n"
    "\n"
    "    if (( index != -1 )); then\n"
    "      if [[ ${OMARCHY_THEME_KEEP_BACKGROUND:-} == \"1\" ]]; then\n"
    "        CHOSEN_THEME_BACKGROUND=\"${backgrounds[$index]}\"\n"
    "      else\n"
    "        next_index=$(((index + 1) % ${#backgrounds[@]}))\n"
    "        CHOSEN_THEME_BACKGROUND=\"${backgrounds[$next_index]}\"\n"
    "      fi\n"
    "    else\n"
    "      CHOSEN_THEME_BACKGROUND=\"${backgrounds[0]}\"\n"
    "    fi\n"
)
NEW_KEEP = (
    "    # Setting the same theme moves on to its next wallpaper. A switch between\n"
    "    # light and dark keeps the one on screen, if the other mode has it.\n"
    "    if [[ ${HEXCIRI_THEME_KEEP_BACKGROUND:-} == 1 && -f $current_background ]]; then\n"
    "      CHOSEN_THEME_BACKGROUND=\"$current_background\"\n"
    "      return\n"
    "    fi\n"
    "\n"
    "    index=-1\n"
    "    for i in \"${!backgrounds[@]}\"; do\n"
    "      if [[ ${backgrounds[$i]} == $current_background ]]; then\n"
    "        index=$i\n"
    "        break\n"
    "      fi\n"
    "    done\n"
    "\n"
    "    if (( index != -1 )); then\n"
    "      next_index=$(((index + 1) % ${#backgrounds[@]}))\n"
    "      CHOSEN_THEME_BACKGROUND=\"${backgrounds[$next_index]}\"\n"
    "    else\n"
    "      CHOSEN_THEME_BACKGROUND=\"${backgrounds[0]}\"\n"
    "    fi\n"
)
if s.count(OLD_KEEP) != 1:
    _die("theme-set keep-background anchor occurs %d times, want 1" % s.count(OLD_KEEP))
s = s.replace(OLD_KEEP, NEW_KEEP, 1)

# 2. Ignored-file message now points git-installed themes at theme.toml.
OLD_MSG = (
    "  echo \"A theme installed from a git repo cannot supply Lua, a terminal config, or vscode.json.\" >&2\n"
)
NEW_MSG = (
    "  echo \"A theme installed from a git repo cannot supply Lua, a terminal config, or vscode.json. It can set those looks in theme.toml.\" >&2\n"
)
if s.count(OLD_MSG) != 1:
    _die("theme-set ignored-message anchor occurs %d times, want 1" % s.count(OLD_MSG))
s = s.replace(OLD_MSG, NEW_MSG, 1)

# 3. Merge upstream #8720's theme.toml flow: unpack the staged theme.toml
#    (trusted/untrusted per theme_came_from_a_repo -> Hexciri link function)
#    before colors fallback, templates (already called below), and layout.
OLD_STAGE = (
    "else\n"
    "  cp -r \"$USER_THEMES_PATH/$THEME_NAME/\"* \"$NEXT_THEME_PATH/\" 2>/dev/null\n"
    "fi\n"
    "\n"
    "# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n"
)
NEW_STAGE = (
    "else\n"
    "  cp -r \"$USER_THEMES_PATH/$THEME_NAME/\"* \"$NEXT_THEME_PATH/\" 2>/dev/null\n"
    "fi\n"
    "\n"
    + MARK + ", so it takes the place of the files it covers.\n"
    + "# What it unpacks has been checked, so a theme can't bring that folder itself.\n"
    "rm -rf \"$NEXT_THEME_PATH/unpacked\"\n"
    "if [[ -f $NEXT_THEME_PATH/theme.toml ]]; then\n"
    "  unpack_options=()\n"
    "  theme_came_from_a_repo \"$USER_THEMES_PATH/$THEME_NAME\" && unpack_options=(--untrusted)\n"
    "  if ! hexciri-theme-unpack \"${unpack_options[@]}\"; then\n"
    "    rm -rf \"$NEXT_THEME_PATH\"\n"
    "    exit 1\n"
    "  fi\n"
    "fi\n"
    "\n"
    "# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n"
)
if s.count(OLD_STAGE) != 1:
    _die("theme-set stage/unpack anchor occurs %d times, want 1" % s.count(OLD_STAGE))
s = s.replace(OLD_STAGE, NEW_STAGE, 1)

# 4. Layout follows the theme's [hyprland] layout (upstream #8720 adds it to
#    other_theme_commands; same place in Hexciri's list).
OLD_OTHER = (
    "other_theme_commands=(\n"
    "  hexciri-theme-set-gnome\n"
)
NEW_OTHER = (
    "other_theme_commands=(\n"
    "  hexciri-theme-set-layout\n"
    "  hexciri-theme-set-gnome\n"
)
if s.count(OLD_OTHER) != 1:
    _die("theme-set other-theme-commands anchor occurs %d times, want 1" % s.count(OLD_OTHER))
s = s.replace(OLD_OTHER, NEW_OTHER, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(s)

print("patched: theme-set #8720 theme.toml flow merged (unpack, layout, keep-background)")
