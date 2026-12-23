import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('bin/hexciri-brightness-display-ddc',
     '(( raw_target = (target * maximum + 50) / 100 ))\n(( target > 0 && raw_target == 0 )) && raw_target=1\n\nif ! ddcutil --bus "$bus" --skip-ddc-checks --noverify setvcp 10 "$raw_target" >/dev/null 2>&1; then\n  rm -f "$cache_file"\n  exit 1\n',
     '(( raw_target = (target * maximum + 50) / 100 ))\n(( target > 0 && raw_target == 0 )) && raw_target=1\n\n# A small step can round back to the same DDC level. Move one level\n# when possible, without dimming to zero or raising a display at zero.\n(( raw_target < 1 )) && raw_target=1\nif [[ -n $percent ]] && (( amount == 0 )); then\n  raw_target=$current\nelif [[ $step == +* ]] && (( raw_target == current && current < maximum )); then\n  raw_target=$((current + 1))\nelif [[ $step == *- ]] && (( raw_target >= current )); then\n  raw_target=$current\n  (( current > 1 && percent > 1 )) && raw_target=$((current - 1))\nfi\n(( target = (raw_target * 100 + maximum / 2) / maximum ))\n\nif ! ddcutil --bus "$bus" --skip-ddc-checks --noverify setvcp 10 "$raw_target" >/dev/null 2>&1; then\n  rm -f "$cache_file"\n  exit 1\n',
     'bin/hexciri-brightness-display-ddc hunk 1')

print("Group C 151-battery-history: %d edits applied" % changed)
