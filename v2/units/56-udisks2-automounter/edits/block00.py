import sys

fork = sys.argv[1]
target = fork + "/default/hypr/autostart.lua"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


OLD = '  hl.exec_cmd("sleep 2 && " .. o.launch("udiskie --automount --no-notify --no-tray"))'
NEW = '  hl.exec_cmd("sleep 2 && " .. o.launch("hexciri-drive-automount"))'

try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if NEW in lines:
    if OLD in lines:
        _die("both old udiskie and new automount lines present, half-patched state")
    print("autostart: drive automounter already present, skipping")
else:
    hits = [i for i, l in enumerate(lines) if l == OLD]
    if len(hits) != 1:
        _die("udiskie autostart line occurs %d times, want exactly 1" % len(hits))
    lines[hits[0]] = NEW
    print("patched: autostart launches hexciri-drive-automount instead of udiskie")

with open(target, "w", encoding="utf-8") as f:
    f.write("\n".join(lines) + "\n")

# --- validation: no udiskie reference left, new line exactly once.
with open(target, encoding="utf-8") as f:
    raw = f.read()
if "udiskie" in raw:
    _die("udiskie still mentioned in autostart.lua after edit")
if raw.count(NEW) != 1:
    _die("automount launch line occurs %d times after edit" % raw.count(NEW))
print("autostart validates (%d lines)" % len(raw.splitlines()))
