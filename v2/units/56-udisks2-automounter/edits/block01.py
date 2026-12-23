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


edit('bin/hexciri-drive-automount',
     '\n}\n\n\nhandle_block_device() {\n  local path=$1 name dev hint_path backing mount_points cleartext\n',
     '\n}\n\n\nmount_mtp_volume() {\n  local uri=$1\n  gio mount "$uri" >/dev/null 2>&1\n}\n\nhandle_block_device() {\n  local path=$1 name dev hint_path backing mount_points cleartext\n',
     'bin/hexciri-drive-automount hunk 1')

edit('bin/hexciri-drive-automount',
     '}\n\n\n# Subscribe before scanning so drives plugged in during startup are never missed.\n\ncoproc MONITOR {\n',
     '}\n\n\nscan_mtp_volumes() {\n  command -v gio >/dev/null 2>&1 || return 0\n\n  local output line section="" uri="" should_automount=0\n  local -a candidates=()\n  declare -A mounted=()\n\n  output=$(gio mount -li 2>/dev/null) || return 0\n\n  while IFS= read -r line; do\n    if [[ $line =~ ^[[:space:]]*Mount\\([0-9]+\\): ]]; then\n      section=mount\n      if [[ $line =~ (mtp://[^[:space:]]+) ]]; then\n        mounted["${BASH_REMATCH[1]}"]=1\n      fi\n      continue\n    fi\n    if [[ $line =~ ^[[:space:]]*Volume\\([0-9]+\\): ]]; then\n      if [[ $section == volume && -n $uri && $should_automount -eq 1 ]]; then\n        candidates+=("$uri")\n      fi\n      section=volume\n      uri=""\n      should_automount=0\n      continue\n    fi\n    if [[ $section == mount && $line =~ default_location=(mtp://[^[:space:]]+) ]]; then\n      mounted["${BASH_REMATCH[1]}"]=1\n    elif [[ $section == volume ]]; then\n      if [[ $line =~ activation_root=(mtp://[^[:space:]]+) ]]; then\n        uri=${BASH_REMATCH[1]}\n      elif [[ $line =~ should_automount=1 ]]; then\n        should_automount=1\n      fi\n    fi\n  done <<<"$output"\n\n  if [[ $section == volume && -n $uri && $should_automount -eq 1 ]]; then\n    candidates+=("$uri")\n  fi\n\n  for uri in "${candidates[@]}"; do\n    [[ -n ${mounted[$uri]:-} ]] && continue\n    mount_mtp_volume "$uri" &\n  done\n}\n\nwatch_mtp_volumes() {\n  command -v gio >/dev/null 2>&1 || return 0\n\n  local line\n  setpriv --pdeathsig TERM gio mount -m 2>/dev/null | while IFS= read -r line; do\n    if [[ $line == "Volume added:"* ]]; then\n      scan_mtp_volumes\n    fi\n  done\n}\n\n# Subscribe before scanning so drives plugged in during startup are never missed.\n\ncoproc MONITOR {\n',
     'bin/hexciri-drive-automount hunk 2')

edit('bin/hexciri-drive-automount',
     'IFS= read -r _ <&"${MONITOR[0]}" || exit 0\n\n\nscan_existing\n\n\nwhile IFS= read -r line <&"${MONITOR[0]}"; do\n',
     'IFS= read -r _ <&"${MONITOR[0]}" || exit 0\n\n\nmtp_watcher_pid=""\nif command -v gio >/dev/null 2>&1; then\n  watch_mtp_volumes &\n  mtp_watcher_pid=$!\n  trap \'[[ -n $mtp_watcher_pid ]] && kill "$mtp_watcher_pid" 2>/dev/null || true\' EXIT\nfi\n\nscan_existing\nscan_mtp_volumes\n\n\nwhile IFS= read -r line <&"${MONITOR[0]}"; do\n',
     'bin/hexciri-drive-automount hunk 3')

print("Group C 56-udisks2-automounter: %d edits applied" % changed)
