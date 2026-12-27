import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"
path = root + "/" + rel
with open(path, encoding="utf-8") as f:
    s = f.read()

MARK = "# Hexciri (232): theme cursors follow the theme like upstream #8720"
if MARK in s:
    print("theme-set cursor refresh: already present, skipping")
    sys.exit(0)

HEADLESS_OLD = (
    "  hexciri-theme-set-icons || true\n"
    "  hexciri_theme_set_icons_sync\n"
    "elif [[ $HEXCIRI_THEME_SKIP_BACKGROUND == \"1\" ]]; then\n"
)
HEADLESS_NEW = (
    MARK + ".\n"
    "  hexciri-theme-set-icons || true\n"
    "  hexciri_theme_set_icons_sync\n"
    "  hexciri-theme-set-cursors || true\n"
    "elif [[ $HEXCIRI_THEME_SKIP_BACKGROUND == \"1\" ]]; then\n"
)
if s.count(HEADLESS_OLD) != 1:
    sys.exit("ERROR: theme-set headless cursor anchor occurs %d times, want 1" % s.count(HEADLESS_OLD))
s = s.replace(HEADLESS_OLD, HEADLESS_NEW, 1)

OTHER_OLD = (
    "other_theme_commands=(\n"
    "  hexciri-theme-set-layout\n"
)
OTHER_NEW = (
    "other_theme_commands=(\n"
    "  hexciri-theme-set-cursors\n"
    "  hexciri-theme-set-layout\n"
)
if s.count(OTHER_OLD) != 1:
    sys.exit("ERROR: theme-set other commands cursor anchor occurs %d times, want 1" % s.count(OTHER_OLD))
s = s.replace(OTHER_OLD, OTHER_NEW, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: theme-set runs hexciri-theme-set-cursors (headless + other commands)")
