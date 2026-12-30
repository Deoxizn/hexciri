import sys

root = sys.argv[1]
changed = 0


def edit(rel, old, new, label):
    global changed
    fp = root + "/" + rel
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if new in s and old not in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: %s anchor occurs %d times in %s, want 1: %s" % (rel, s.count(old), fp, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# PR #25539: keep monitor recovery active on incomplete Hyprland replies.
edit("bin/hexciri-hyprland-monitor-modeless",
     "state=$(jq 'if any(.[]; .disabled != true and (.width == 0 or .height == 0)) then 0 else 1 end' \\\n  <<<\"$monitors\" 2>/dev/null)\n",
     "state=$(jq '\n"
     "  if type != \"array\" then error(\"expected array\") else . end\n"
     "  | map(select(.disabled != true))\n"
     "  | if any(.[]; .width == 0 or .height == 0) then 0\n"
     "    elif all(.[] | .width, .height; type == \"number\" and . > 0) then 1\n"
     "    else 2 end\n"
     "' <<<\"$monitors\" 2>/dev/null) || exit 2\n",
     "monitor-modeless: validate incomplete Hyprland replies (#25539)")

# PR #25547: ignore commented monitor variables during clamshell recovery.
edit("bin/hexciri-hyprland-monitor-clamshell",
     '  value=$(sed -nE \'s/^[[:space:]]*local[[:space:]]+\'"$name"\'[[:space:]]*=[[:space:]]*("[^"]*"|[^"[:space:]]+)[[:space:]]*(--.*)?$/\\1/p\' "$MONITOR_LUA" | head -1)\n',
     '  value=$(monitor_rules | sed -nE \'s/^[[:space:]]*local[[:space:]]+\'"$name"\'[[:space:]]*=[[:space:]]*("[^"]*"|[^"[:space:]]+)[[:space:]]*$/\\1/p\' | head -1)\n',
     "monitor-clamshell: ignore commented locals (#25547)")

print("batch: %d file edits applied" % changed)
