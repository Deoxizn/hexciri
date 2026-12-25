import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Port of upstream PR #24324: match recording/selection to logical monitor
# bounds (round instead of floor, handle flipped quarter turns).
old = """# accounting for portrait/transformed displays
JQ_MONITOR_GEO='
  def format_geo:
    .x as $x | .y as $y |
    (.width / .scale | floor) as $w |
    (.height / .scale | floor) as $h |
    .transform as $t |
    if $t == 1 or $t == 3 then
      "\\($x),\\($y) \\($h)x\\($w)"
    else
      "\\($x),\\($y) \\($w)x\\($h)"
    end;
'"""
new = """# Match Hyprland's rounded logical size, including flipped quarter turns.
JQ_MONITOR_GEO='
  def format_geo:
    .x as $x | .y as $y |
    (.width / .scale | round) as $w |
    (.height / .scale | round) as $h |
    if ((.transform // 0) % 2) == 1 then
      "\\($x),\\($y) \\($h)x\\($w)"
    else
      "\\($x),\\($y) \\($w)x\\($h)"
    end;
'"""
edit("bin/hexciri-capture-region", old, new, "capture-region monitor bounds (PR #24324)")

print("capture-region-monitor-bounds: %d edits applied" % changed)
