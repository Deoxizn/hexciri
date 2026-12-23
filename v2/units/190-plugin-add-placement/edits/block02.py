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


edit('bin/hexciri-plugin-remove',
     'hexciri-shell shell rescanPlugins >/dev/null\n\nif [[ -n $cloned_from && $was_enabled == "true" ]]; then\n  echo "Restored $cloned_from."\nelif [[ $was_enabled == "true" ]]; then\n  echo "Plugin was enabled and was unloaded from hexciri-shell."\nfi\n',
     'hexciri-shell shell rescanPlugins >/dev/null\n\nif [[ -n $cloned_from && $was_enabled == "true" ]]; then\n  if jq -e --arg id "$id" \'any(.[]; .id == $id and ((.kinds // []) | index("bar")))\' <<<"$shell_plugins" >/dev/null; then\n    restored_bar=$(omarchy-shell shell listPlugins | jq -r \'.[] | select(.active and ((.kinds // []) | index("bar"))) | .id\')\n    if [[ -n $restored_bar ]]; then\n      echo "Restored $restored_bar."\n    fi\n  else\n    echo "Restored $cloned_from."\n  fi\nelif [[ $was_enabled == "true" ]]; then\n  echo "Plugin was enabled and was unloaded from hexciri-shell."\nfi\n',
     'bin/hexciri-plugin-remove hunk 1')

print("Group C 190-plugin-add-placement: %d edits applied" % changed)
