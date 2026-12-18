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
    print("patched: %s" % label)


# Upstream #23639, reworked for this fork: a switch that cannot select the
# output must not move streams or announce the new output.
edit("bin/hexciri-audio-output-set-default",
     """timeout 2 wpctl set-default "$node_id" 2>/dev/null || true
timeout 2 pactl set-default-sink "$sink_name" 2>/dev/null || true
""",
     """# Keep both defaults in sync when possible. If neither accepted the sink,
# moving streams would leave current and future playback on different outputs.
selected=false
timeout 2 wpctl set-default "$node_id" 2>/dev/null && selected=true
timeout 2 pactl set-default-sink "$sink_name" 2>/dev/null && selected=true
$selected || exit 1
""",
     "set-default fails when no backend selects the sink")

edit("bin/hexciri-audio-output-switch",
     """  hexciri-audio-output-set-default "$(jq -r '.index' <<<"$next_sink")" "$next_sink_name"
fi
""",
     """  hexciri-audio-output-set-default "$(jq -r '.index' <<<"$next_sink")" "$next_sink_name" || exit 1
fi
""",
     "switch stops when the default change fails")

print("failed output switch: %d edits applied" % changed)
