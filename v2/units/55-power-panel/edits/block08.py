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


edit('bin/hexciri-battery-limit',
     '\napply_threshold() {\n  local want=$1 path actual\n  if (( ${#supported_batteries[@]} == 0 )); then\n    echo "Battery charge limit is not supported on this machine." >&2\n    exit 1\n  fi\n\n  for path in "${supported_batteries[@]}"; do\n    busctl call org.freedesktop.UPower "$path" org.freedesktop.UPower.Device EnableChargeThreshold b "$want" >/dev/null\n',
     '\napply_threshold() {\n  local want=$1 path actual\n\n  for path in "${supported_batteries[@]}"; do\n    busctl call org.freedesktop.UPower "$path" org.freedesktop.UPower.Device EnableChargeThreshold b "$want" >/dev/null\n',
     'bin/hexciri-battery-limit hunk 1')

edit('bin/hexciri-battery-limit',
     '    notify_shell\n    ;;\n  once)\n    apply_threshold false\n    mkdir -p "$state_dir"\n    printf \'%s\\n\' "$(date +%s)" >"$once_file"\n    notify_shell\n    ;;\n  toggle)\n',
     '    notify_shell\n    ;;\n  once)\n    # Publish a complete marker before uncapping even the first battery.\n    # A later UPower failure may leave some batteries already uncapped.\n    pending=$(mktemp "$state_dir/.top-up-once.XXXXXXXX")\n    trap \'rm -f "$pending"\' EXIT\n    printf \'%(%s)T\\n\' -1 >"$pending"\n    mv -T "$pending" "$once_file"\n    trap - EXIT\n    apply_threshold false\n    notify_shell\n    ;;\n  toggle)\n',
     'bin/hexciri-battery-limit hunk 2')

print("Group C 55-power-panel: %d edits applied" % changed)
