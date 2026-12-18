import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-dir"

# Upstream #19485: resolve the display name the theme list shows back to its
# folder, keep an exact hand-made folder name, and reject unknown or unsafe
# names instead of echoing a path that does not exist.
OLD = """if [[ -z $theme ]]; then
  echo "Usage: hexciri-theme-dir <theme-name>" >&2
  exit 1
fi

if [[ -d $HOME/.config/hexciri/themes/$theme ]]; then
  echo "$HOME/.config/hexciri/themes/$theme"
else
  echo "$HEXCIRI_PATH/themes/$theme"
fi
"""
NEW = """if [[ -z $theme ]]; then
  echo "Usage: hexciri-theme-dir <theme-name>" >&2
  exit 1
fi

if [[ $theme == .* || $theme == */* ]]; then
  echo "Invalid theme name: $1" >&2
  exit 1
fi

# A folder of exactly the given name wins, so a hand-made "My Theme" or
# "Gruvbox" is reachable; otherwise the name the theme list shows (Tokyo Night)
# is turned back into its folder (tokyo-night).
if [[ ! -d $HOME/.config/hexciri/themes/$theme && ! -d $HEXCIRI_PATH/themes/$theme ]]; then
  theme=$(tr '[:upper:]' '[:lower:]' <<< "$theme" | tr ' ' '-')
fi

if [[ -d $HOME/.config/hexciri/themes/$theme ]]; then
  echo "$HOME/.config/hexciri/themes/$theme"
elif [[ -d $HEXCIRI_PATH/themes/$theme ]]; then
  echo "$HEXCIRI_PATH/themes/$theme"
else
  echo "Theme '$theme' does not exist" >&2
  exit 1
fi
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("theme-dir resolves display names: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): theme-dir" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: theme-dir resolves display names and rejects unknown themes")
print("theme-dir: done")
