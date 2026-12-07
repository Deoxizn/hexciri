import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('bin/hexciri-restart-shell',
     '# hexciri-shell cannot reach it, and until it is gone it keeps the\n# notification server and polkit agent from the fresh shell. Only a config\n# inside an Hexciri tree counts, so someone\'s own Quickshell config stays.\nomarchy_shell_dirs() {\n  local dir\n\n  while IFS= read -r dir; do\n    [[ -x ${dir%/shell}/bin/hexciri-launch-shell ]] && printf \'%s\\n\' "$dir"\n  done < <(quickshell list -a -j 2>/dev/null |\n    jq -r \'.[].config_path | select(endswith("/shell/shell.qml")) | rtrimstr("/shell.qml")\' 2>/dev/null)\n}', '# A worktree is often deleted while its shell still runs, leaving nothing on\n# disk to recognise, so the shell\'s own HEXCIRI_PATH naming its tree counts too.\nomarchy_shell_pids() {\n  local pid dir tree\n\n  while IFS=$\'\\t\' read -r pid dir; do\n    tree=${dir%/shell}\n    if [[ -x $tree/bin/hexciri-launch-shell ]] ||\n      tr \'\\0\' \'\\n\' <"/proc/$pid/environ" 2>/dev/null | grep -Fxq "HEXCIRI_PATH=$tree"; then\n      printf \'%s\\n\' "$pid"\n    fi\n  done < <(quickshell list -a -j 2>/dev/null |\n    jq -r \'.[] | select(.config_path | endswith("/shell/shell.qml")) | "\\(.pid)\\t\\(.config_path | rtrimstr("/shell.qml"))"\' 2>/dev/null)\n}',
     'restart-shell: list shells by pid, recognising deleted worktrees'),
    ('bin/hexciri-restart-shell',
     'while timeout 30 quickshell kill -p "$CONFIG_DIR" --any-display >/dev/null 2>&1; do :; done\nwhile IFS= read -r dir; do\n  timeout 30 quickshell kill -p "$dir" --any-display >/dev/null 2>&1\ndone < <(omarchy_shell_dirs)\n\ndeadline=$((SECONDS + 30))\nwhile (( SECONDS < deadline )) && [[ -n $(omarchy_shell_dirs) ]]; do\n  sleep 0.1\ndone', '# By pid, not path: Quickshell refuses a path whose config is gone.\nwhile timeout 30 quickshell kill -p "$CONFIG_DIR" --any-display >/dev/null 2>&1; do :; done\nwhile IFS= read -r pid; do\n  timeout 30 quickshell kill --pid "$pid" >/dev/null 2>&1\ndone < <(omarchy_shell_pids)\n\ndeadline=$((SECONDS + 30))\nwhile (( SECONDS < deadline )) && [[ -n $(omarchy_shell_pids) ]]; do\n  sleep 0.1\ndone',
     'restart-shell: kill by pid'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 161: %d file edits applied" % len(changed))
