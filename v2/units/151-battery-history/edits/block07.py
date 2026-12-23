import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-brightness-display"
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


edit('  hexciri-shell -q battery screen on >/dev/null 2>&1 &\n  # Skip the dispatch when every active display is already lit: a redundant\n  # DPMS enable right after system resume forces another modeset, which blanks\n  # the panel for a beat (visible flash at the unlock screen).\n  hyprctl monitors -j 2>/dev/null | jq -e \'[.[] | select(.disabled == false)] | length > 0 and all(.dpmsStatus)\' >/dev/null 2>&1 && exit 0\n  hyprctl dispatch \'hl.dsp.dpms({ action = "enable" })\' >/dev/null 2>&1\n  exit 0\nfi\n',
     '  hexciri-shell -q battery screen on >/dev/null 2>&1 &\n  # Skip the dispatch when every active display is already lit: a redundant\n  # DPMS enable right after system resume forces another modeset, which blanks\n  # the panel for a beat (visible flash at the unlock screen). Pass --force to\n  # bypass this guard when dpmsStatus may be stale after a rejected resume commit.\n  if [[ ${2:-} != "--force" ]]; then\n    hyprctl monitors -j 2>/dev/null | jq -e \'[.[] | select(.disabled == false)] | length > 0 and all(.dpmsStatus)\' >/dev/null 2>&1 && exit 0\n  fi\n  hyprctl dispatch \'hl.dsp.dpms({ action = "enable" })\' >/dev/null 2>&1\n  exit 0\nfi\n',
     'brightness hunk 1')

print("brightness 24257: %d edits applied" % changed)
