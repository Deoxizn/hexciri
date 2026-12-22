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


edit('bin/hexciri-launch-browser-prewarm',
     '  exit 0\nfi\n\n# Without a window, Chromium exits once startup settles and again whenever its\n# last window closes. --keep-alive-for-test holds it open through both.\nexec "$browser" --no-startup-window --keep-alive-for-test\n',
     '  exit 0\nfi\n\n# Skip prewarming when Hyprland has no active display to avoid a Wayland event loop.\nif monitors=$(hyprctl monitors -j 2>/dev/null) &&\n  jq -e \'type == "array" and all(.[]; .name == "FALLBACK" or .disabled == true)\' <<<"$monitors" >/dev/null 2>&1; then\n  exit 0\nfi\n\n# Without a window, Chromium exits once startup settles and again whenever its\n# last window closes. --keep-alive-for-test holds it open through both.\nexec "$browser" --no-startup-window --keep-alive-for-test\n',
     'bin/hexciri-launch-browser-prewarm hunk 1')

print("group D 167-browser-prewarm: %d edits applied" % changed)
