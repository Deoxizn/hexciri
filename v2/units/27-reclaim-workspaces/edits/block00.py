import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # reclaim(): a monitorless workspace is no longer an early return;
    # only a workspace already on the target monitor is.
    ("default/hypr/monitor-workspaces.lua",
     "  if not workspace or not workspace.monitor or workspace.monitor.name == monitor.name then\n"
     "    return\n"
     "  end",
     "  if not workspace or (workspace.monitor and workspace.monitor.name == monitor.name) then\n"
     "    return\n"
     "  end",
     "monitor-workspaces.lua reclaim(): reclaim a monitorless workspace"),
    # reclaim(): only settle the old monitor when there was one.
    ("default/hypr/monitor-workspaces.lua",
     "  local monitors = connected()\n"
     "  settle(away, monitors, assign(monitors))\n"
     "end",
     "  if away then\n"
     "    local monitors = connected()\n"
     "    settle(away, monitors, assign(monitors))\n"
     "  end\n"
     "end",
     "monitor-workspaces.lua reclaim(): settle old monitor only if it exists"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("reclaim-workspaces patch: %d file edits applied" % len(changed))
