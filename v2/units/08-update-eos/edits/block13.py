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


edit('bin/hexciri-update-system-pkgs-when-conflicted',
     '  local path restorable=()\n\n  for path in "${moved[@]}"; do\n    if [[ ! -e $path && ! -L $path ]] && [[ -e $replaced$path || -L $replaced$path ]]; then\n      restorable+=("$path")\n    fi\n  done\n',
     '  local path restorable=()\n\n  for path in "${moved[@]}"; do\n    if [[ $path == "${running_modules:-}" && -d $path && ! -L $path ]]; then\n      # A failed retry can recreate the directory before it has restored all modules.\n      echo "Putting back missing running-kernel modules:"\n      sudo rsync -rlt --ignore-existing --omit-dir-times -- "$replaced$path/" "$path/" ||\n        printf \'Some modules could not be restored from %s\\n\' "$replaced$path" >&2\n      # The retry may have indexed the new tree before the missing modules came back.\n      sudo depmod -m "$modules_root" "${path##*/}" ||\n        printf \'Could not rebuild module indexes for %s\\n\' "$path" >&2\n    elif [[ ! -e $path && ! -L $path ]] && [[ -e $replaced$path || -L $replaced$path ]]; then\n      restorable+=("$path")\n    fi\n  done\n',
     'bin/hexciri-update-system-pkgs-when-conflicted hunk 1')

print("group D 08-update-eos: %d edits applied" % changed)
