import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-window-minimize"

# Upstream #23163: the restore shortcut needs a minimize order. A window's
# minimize time is tagged beside the workspace it left, and a re-minimize
# replaces the old timestamp.
EDITS = [
    (
        """remember_minimized_from() {
  local address=$1 workspace=$2 clients tag
  if clients=$(hyprctl clients -j); then
    while read -r tag; do
      [[ $tag =~ ^hexciri-minimized-from-[0-9]+$ && $tag != "hexciri-minimized-from-$workspace" ]] || continue
""",
        """remember_minimized_window() {
  local address=$1 workspace=$2 clients tag
  if clients=$(hyprctl clients -j); then
    while read -r tag; do
      [[ $tag =~ ^hexciri-minimized-(from|at)-[0-9]+$ && $tag != "hexciri-minimized-from-$workspace" ]] || continue
""",
        "minimize forgets the old workspace and timestamp"),
    (
        """  hyprctl dispatch "hl.dsp.window.tag({ tag = \\"+hexciri-minimized-from-$workspace\\", window = \\"address:$address\\" })" >/dev/null
}
""",
        """  hyprctl dispatch "hl.dsp.window.tag({ tag = \\"+hexciri-minimized-from-$workspace\\", window = \\"address:$address\\" })" >/dev/null
  # A titlebar can minimize a window that was not focused last.
  hyprctl dispatch "hl.dsp.window.tag({ tag = \\"+hexciri-minimized-at-${EPOCHREALTIME//[^0-9]/}\\", window = \\"address:$address\\" })" >/dev/null
}
""",
        "minimize records when it happened"),
    (
        """remember_minimized_from "$ADDRESS" "$WORKSPACE"
""",
        """remember_minimized_window "$ADDRESS" "$WORKSPACE"
""",
        "minimize calls the renamed helper"),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in EDITS:
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("minimize timestamp: %d edits applied" % changed)
