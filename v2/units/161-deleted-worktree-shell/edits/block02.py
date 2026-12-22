import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-restart-shell"
changed = 0


def edit(old, new, label):
    global changed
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


edit('  sleep 0.1\ndone\n\n# Spawn from Hyprland so the shell inherits the canonical session environment,\n# not transient variables from a terminal, SSH connection, or development tool.\nhyprctl dispatch \'hl.dsp.exec_cmd("hexciri-launch-shell")\' >/dev/null\n',
     '  sleep 0.1\ndone\n\n# A frozen shell never answers those kills, and the fresh one refuses to start\n# beside it. Stand its launcher down first, or it relaunches what is killed.\nreap_remaining_shells() {\n  local pid launcher\n  for pid in $(omarchy_shell_pids); do\n    (( pid > 1 )) || continue\n    launcher=$(awk \'/^PPid:/ { print $2 }\' "/proc/$pid/status")\n    [[ $(tr \'\\0\' \' \' <"/proc/$launcher/cmdline") == *"/hexciri-launch-shell "* ]] && kill -TERM "$launcher"\n    kill -KILL "$pid"\n  done 2>/dev/null\n}\nreap_remaining_shells\n\ndeadline=$((SECONDS + 5))\nwhile (( SECONDS < deadline )) && [[ -n $(omarchy_shell_pids) ]]; do\n  sleep 0.1\ndone\n\n# Spawn from Hyprland so the shell inherits the canonical session environment,\n# not transient variables from a terminal, SSH connection, or development tool.\nhyprctl dispatch \'hl.dsp.exec_cmd("hexciri-launch-shell")\' >/dev/null\n',
     'frozen shell hunk 1')

print("frozen shell reap: %d edits applied" % changed)
