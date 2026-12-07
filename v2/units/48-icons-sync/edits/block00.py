import os
import sys

root = sys.argv[1]
changed = []

THEME_SET_REL = "bin/hexciri-theme-set"
ICONS_SET_REL = "bin/hexciri-icons-set"


def edit(rel, replacements):
    try:
        with open(root + "/" + rel) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping" % rel)
        return
    for label, old, new in replacements:
        if new in s:
            print("%s: already present, skipping" % label)
            continue
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        s = s.replace(old, new, 1)
        changed.append(label)
    with open(root + "/" + rel, "w") as f:
        f.write(s)


# hexciri-theme-set: run the sync after the visible icon draw (normal path)
# and in the headless branch. Sequential, never failing the switch: the
# sync reads the drawn icon dir only through the renderer it calls itself,
# and a failure there must not abort a theme change.
edit(THEME_SET_REL, [
    ("theme-set: run icons-sync after the visible icon draw",
     '  run_parallel "${visible_theme_commands[@]}"\n',
     '  run_parallel "${visible_theme_commands[@]}"\n'
     '  # Generate themed icons for apps with no hand-made template (patch 48).\n'
     '  hexciri-icons-sync || true\n'),
    ("theme-set: run icons-sync in the headless branch",
     '  hexciri-theme-set-icons || true\n',
     '  hexciri-theme-set-icons || true\n'
     '  hexciri-icons-sync || true\n'),
])

# hexciri-icons-set: re-theme generated icons after a set change (the new
# set's user overlay may lack generated files the old set had, and raster
# PNGs are set-independent so they survive, but a set change is the natural
# re-check point).
edit(ICONS_SET_REL, [
    ("icons-set: run icons-sync after a set change",
     '# The theme in use supplies the colors the set is drawn in.\nhexciri-theme-set-icons\n',
     '# The theme in use supplies the colors the set is drawn in.\nhexciri-theme-set-icons\n'
     '# Re-theme generated icons for the new set (patch 48).\n'
     'hexciri-icons-sync || true\n'),
])

with open(os.environ["PY_COUNT_FILE"], "w") as f:
    f.write(str(len(changed)))
for label in changed:
    print("patched: %s" % label)
print("icons-sync python edits: %d" % len(changed))
