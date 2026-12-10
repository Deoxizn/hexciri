import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Revert of unit 195-monitor-mirror-restore (upstream PR #21937). The
# config.reloaded recheck broke mouse movement between monitors on Devi's
# desktop (DP-4 + Dell portrait via HDMI-to-DP converter), so both of unit
# 195's edits are reversed exactly, restoring monitor-settings.lua to its
# pre-195 fork text. Anchors are written against the forked text after all
# 195 units: no other unit touches monitor-settings.lua.
REPLACEMENTS = [
    # Restore the original header comment (unit 195 reworded it to describe
    # the recheck).
    ("default/hypr/monitor-settings.lua",
     "-- go. Recheck after a reload or a monitor arrival, skipping monitors already\n"
     "-- running as saved.\n",
     "-- go. Applied again when a monitor arrives, skipping one that already runs as\n"
     "-- saved, so plugging it back in doesn't reconfigure it for nothing.\n",
     "monitor-settings.lua: header comment restored to pre-195 wording",
     None),
    # Remove the config.reloaded recheck hook block entirely, restoring the
    # original M.apply(true) followed directly by the hyprland.start handler.
    ("default/hypr/monitor-settings.lua",
     "M.apply(true)\n"
     "\n"
     "-- During config load an output leaving Mirror still reports itself as mirrored.\n"
     "hl.on(\"config.reloaded\", function()\n"
     "  M.apply(false)\n"
     "end)\n"
     "\n"
     "hl.on(\"hyprland.start\", function()\n",
     "M.apply(true)\n"
     "\n"
     "hl.on(\"hyprland.start\", function()\n",
     "monitor-settings.lua: config.reloaded recheck hook removed",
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
print("revert-monitor-mirror-restore patch: %d file edits applied" % len(changed))
