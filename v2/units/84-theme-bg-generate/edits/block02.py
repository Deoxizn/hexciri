import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-update"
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


edit('\n# omarchy:summary=Update user-installed git themes\n\nmapfile -t themes < <(hexciri-theme-extras)\n\nfor theme in "${themes[@]}"; do\n  echo "Updating: $(basename "$theme")"\n  git -C "$theme" pull\ndone\n',
     '\n# omarchy:summary=Update user-installed git themes\n\nCURRENT_THEME_NAME_PATH="$HOME/.local/state/hexciri/current/theme.name"\ncurrent_theme=""\nif [[ -f $CURRENT_THEME_NAME_PATH ]]; then\n  current_theme=$(<"$CURRENT_THEME_NAME_PATH")\nfi\n\nmapfile -t themes < <(hexciri-theme-extras)\nreapply_current=false\n\nfor theme in "${themes[@]}"; do\n  theme_name=$(basename "$theme")\n  echo "Updating: $theme_name"\n  if [[ -n $current_theme && $theme_name == "$current_theme" ]]; then\n    before=$(git -C "$theme" rev-parse HEAD 2>/dev/null || true)\n    git -C "$theme" pull\n    after=$(git -C "$theme" rev-parse HEAD 2>/dev/null || true)\n    if [[ -n $after && $before != "$after" ]]; then\n      reapply_current=true\n    fi\n  else\n    git -C "$theme" pull\n  fi\ndone\n\nif [[ $reapply_current == "true" ]]; then\n  echo "Reapplying active theme: $current_theme"\n  hexciri-theme-set "$current_theme"\nfi\n',
     'theme-update hunk 1')

print("active theme reapplied: %d edits applied" % changed)
