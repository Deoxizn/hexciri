import os, sys
root = sys.argv[1]
changed = []

# running-browser -> runs-browser (pure rename, same content). The old file
# is removed from FORK_OUT; see the header for the lingering installed copy.
old_rb = root + "/bin/hexciri-running-browser"
new_rb = root + "/bin/hexciri-runs-browser"
if os.path.exists(new_rb) and not os.path.exists(old_rb):
    print("running-browser -> runs-browser: already present, skipping")
elif os.path.exists(old_rb):
    content = open(old_rb).read()
    if "pgrep -u" not in content or "hyprctl clients" not in content:
        print("ERROR: bin/hexciri-running-browser does not look like the running-browser check, refusing to rename it", file=sys.stderr)
        sys.exit(1)
    with open(new_rb, "w") as f:
        f.write(content)
    os.chmod(new_rb, 0o755)
    os.remove(old_rb)
    changed.append("running-browser -> runs-browser")
else:
    print("ERROR: bin/hexciri-running-browser not in fork output, cannot rename it to runs-browser (patch 168 must run first)", file=sys.stderr)
    sys.exit(1)

REPLACEMENTS = [
    ("bin/hexciri-bar",
     '    if "hexciri-installed-service-$service"; then\n',
     '    if "hexciri-runs-$service"; then\n',
     "bar: runs-$service check"),
    ("bin/hexciri-install-service-1password",
     'if ! hexciri-running-browser; then\n',
     'if ! hexciri-runs-browser; then\n',
     "1password: runs-browser check"),
    ("bin/hexciri-restart-browser",
     'if hexciri-running-browser; then\n',
     'if hexciri-runs-browser; then\n',
     "restart-browser: runs-browser check"),
    ("bin/hexciri-toggle-nightlight",
     'if ! pgrep -x hyprsunset >/dev/null; then\n',
     'if ! hexciri-runs-hyprsunset; then\n',
     "toggle-nightlight: runs-hyprsunset check"),
    ("shell/plugins/services/nightlight/Service.qml",
     '      "pgrep -x hyprsunset >/dev/null || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & sleep 1; }; " +\n',
     '      "hexciri-runs-hyprsunset || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & sleep 1; }; " +\n',
     "nightlight Service.qml: runs-hyprsunset check"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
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
print("running checks edits: %d applied" % len(changed))
