import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-setup-hostname",
     'done\n'
     '\n'
     'sudo hostnamectl set-hostname "$name"\n',
     'done\n'
     '\n'
     'old=$(uname -n)\n'
     'sudo hostnamectl set-hostname "$name"\n'
     'new=$(uname -n)\n'
     '\n'
     '# A Chromium-based browser refuses to start on a profile whose SingletonLock, a\n'
     '# symlink to <host>-<pid>, names another host, so the locks follow the rename.\n'
     'config="${XDG_CONFIG_HOME:-$HOME/.config}"\n'
     'for lock in "$config"/*/SingletonLock "$config"/*/*/SingletonLock; do\n'
     '  holder=$(readlink "$lock" 2>/dev/null) || continue\n'
     '  if [[ $holder =~ ^"$old"-([0-9]+)$ ]]; then\n'
     '    ln -sfn "$new-${BASH_REMATCH[1]}" "$lock" || true\n'
     '  fi\n'
     'done\n',
     "setup-hostname: re-point browser SingletonLock symlinks"),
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
print("hostname browser locks edits: %d applied" % len(changed))
