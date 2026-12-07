import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-remove-gaming-steam",
     'command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && hexciri-lifecycle-dispatch pre-remove steam || true\n'
     'hexciri-pkg-drop steam\n',
     'command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && hexciri-lifecycle-dispatch pre-remove steam || true\n'
     '\n'
     '# Closing its window leaves Steam running in the tray, where it would keep\n'
     '# running and write data back after the rm.\n'
     'uid=$(id -u)\n'
     "steam_procs='steam|steamwebhelper'\n"
     'if pgrep -u "$uid" -x "$steam_procs" >/dev/null; then\n'
     '  pkill -u "$uid" -x "$steam_procs" || true\n'
     '  for ((i = 0; i < 50; i++)); do\n'
     '    pgrep -u "$uid" -x "$steam_procs" >/dev/null || break\n'
     '    sleep 0.2\n'
     '  done\n'
     '  if pgrep -u "$uid" -x "$steam_procs" >/dev/null; then\n'
     '    pkill -KILL -u "$uid" -x "$steam_procs" || true\n'
     '  fi\n'
     'fi\n'
     '\n'
     'hexciri-pkg-drop steam\n',
     "remove-gaming-steam: quit running Steam first"),
    ("bin/hexciri-remove-gaming-steam",
     'rm -rf \\\n'
     '  "$HOME/.steam" \\\n'
     '  "$HOME/.local/share/Steam" \\\n'
     '  "$HOME/.config/steam" \\\n'
     '  "$HOME/.cache/steam"\n',
     '# Keep the default locations in case XDG settings changed after Steam was installed.\n'
     'steam_dirs=("$HOME/.steam" "$HOME/.local/share/Steam" "$HOME/.config/steam" "$HOME/.cache/steam")\n'
     '[[ ${XDG_DATA_HOME:-} == /* ]] && steam_dirs+=("$XDG_DATA_HOME/Steam")\n'
     '[[ ${XDG_CONFIG_HOME:-} == /* ]] && steam_dirs+=("$XDG_CONFIG_HOME/steam")\n'
     '[[ ${XDG_CACHE_HOME:-} == /* ]] && steam_dirs+=("$XDG_CACHE_HOME/steam")\n'
     'rm -rf -- "${steam_dirs[@]}"\n',
     "remove-gaming-steam: XDG-aware Steam dirs"),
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
print("quit Steam before removing edits: %d applied" % len(changed))
