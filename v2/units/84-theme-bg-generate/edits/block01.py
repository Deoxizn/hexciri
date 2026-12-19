import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set"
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


edit('    done\n\n    if (( index != -1 )); then\n      next_index=$(((index + 1) % ${#backgrounds[@]}))\n      CHOSEN_THEME_BACKGROUND="${backgrounds[$next_index]}"\n    else\n      CHOSEN_THEME_BACKGROUND="${backgrounds[0]}"\n    fi\n',
     '    done\n\n    if (( index != -1 )); then\n      if [[ ${OMARCHY_THEME_KEEP_BACKGROUND:-} == "1" ]]; then\n        CHOSEN_THEME_BACKGROUND="${backgrounds[$index]}"\n      else\n        next_index=$(((index + 1) % ${#backgrounds[@]}))\n        CHOSEN_THEME_BACKGROUND="${backgrounds[$next_index]}"\n      fi\n    else\n      CHOSEN_THEME_BACKGROUND="${backgrounds[0]}"\n    fi\n',
     'theme-set hunk 1')

print("extra theme reapplied: %d edits applied" % changed)
