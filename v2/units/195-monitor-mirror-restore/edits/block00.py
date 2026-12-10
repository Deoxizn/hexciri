import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #21937: restore saved monitor settings after leaving Mirror.
# Anchors are written against the forked text after all 194 units: no
# earlier unit touches monitor-settings.lua, and the fork-and-rename only
# changes the hexciri-hyprland-monitor-persist name and the
# /hexciri/monitors/settings state path, neither of which is in the edited
# lines, so the PR's anchors land verbatim. The PR's test hunk is not
# ported: the fork carries no test/ dir.
REPLACEMENTS = [
    # The header comment now describes the recheck.
    ("default/hypr/monitor-settings.lua",
     "-- go. Applied again when a monitor arrives, skipping one that already runs as\n"
     "-- saved, so plugging it back in doesn't reconfigure it for nothing.\n",
     "-- go. Recheck after a reload or a monitor arrival, skipping monitors already\n"
     "-- running as saved.\n",
     "monitor-settings.lua: header comment describes the recheck",
     None),
    # Recheck the saved settings after Hyprland applies the monitor rules,
    # so an output leaving Mirror regains its saved layout. M.apply's own
    # guards leave active mirrors and already-correct displays alone.
    ("default/hypr/monitor-settings.lua",
     "M.apply(true)\n"
     "\n"
     "hl.on(\"hyprland.start\", function()\n",
     "M.apply(true)\n"
     "\n"
     "-- During config load an output leaving Mirror still reports itself as mirrored.\n"
     "hl.on(\"config.reloaded\", function()\n"
     "  M.apply(false)\n"
     "end)\n"
     "\n"
     "hl.on(\"hyprland.start\", function()\n",
     "monitor-settings.lua: config.reloaded rechecks saved settings",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("monitor-mirror-restore patch: %d file edits applied" % len(changed))
