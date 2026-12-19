import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-update-stay-awake"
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


edit('  printf \'%s\\n\' "${process_stat%% *}"\n}\n',
     '  printf \'%s\\n\' "${process_stat%% *}"\n}\n\nlauncher_is_running() {\n  local launcher_pid="$1"\n  local running_pid=""\n\n  # pkexec can switch to root before it publishes; kill -0 then returns EPERM\n  # for a live launcher. Bash still tracks its direct child across the UID\n  # change and removes completed jobs without signaling them.\n  while read -r running_pid; do\n    [[ $running_pid == "$launcher_pid" ]] && return 0\n  done < <(jobs -pr)\n  return 1\n}\n',
     'stay-awake hunk 1')

edit('    fi\n    if [[ -n $launcher_pid ]] && ! kill -0 "$launcher_pid" 2>/dev/null; then\n      wait "$launcher_pid" || return 1\n',
     '    fi\n    if [[ -n $launcher_pid ]] && ! launcher_is_running "$launcher_pid"; then\n      wait "$launcher_pid" || return 1\n',
     'stay-awake hunk 2')

print("stay-awake without a TTY: %d edits applied" % changed)
