import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, present-marker). old must occur exactly once;
# present-marker already in the file means this edit is done (idempotent
# re-run). present defaults to new when the new text itself is a unique
# marker; hunk 1 needs its own marker because its new text (the
# default_config_file line alone) is also a substring of the unpatched
# file, so its marker is the post-removal shape instead: default line,
# one blank line, then the shipped-config guard.
REPLACEMENTS = [
    # Hunk 1: drop the shared `*.bak.<epoch>` name. Two refreshes in the
    # same second reused it, so the second overwrote the first backup.
    ("bin/hexciri-refresh-config",
     'default_config_file="$HEXCIRI_PATH/config/$config_file"\n'
     'backup_config_file="$user_config_file.bak.$(date +%s)"\n',
     'default_config_file="$HEXCIRI_PATH/config/$config_file"\n',
     "Drop the shared epoch backup name (PR #20342 hunk 1)",
     'default_config_file="$HEXCIRI_PATH/config/$config_file"\n'
     '\n'
     'if [[ ! -e $default_config_file ]]; then'),
    # Hunk 2: the refresh block itself. No copy at all when the live file
    # already matches the default (old code copied, then deleted the
    # backup as "identical"); unique backup name via mktemp; abort with
    # an error, live file and completed backup intact, if either copy
    # fails. "Hexciri default" is the fork rename of the PR's "Omarchy
    # default" (installer's Omarchy -> Hexciri rule).
    ("bin/hexciri-refresh-config",
     'if [[ -f $user_config_file ]]; then\n'
     '  cp -f "$user_config_file" "$backup_config_file"\n'
     '  cp -f "$default_config_file" "$user_config_file"\n'
     '\n'
     '  if cmp -s "$user_config_file" "$backup_config_file"; then\n'
     '    rm "$backup_config_file"\n'
     '  else\n'
     '    echo -e "\\e[31mReplaced $user_config_file with new Hexciri default.\\nSaved backup as ${backup_config_file}.\\n\\n\\e[32mChanges:\\e[0m"\n'
     '    diff "$user_config_file" "$backup_config_file" || true\n'
     '  fi\n'
     'else\n',
     'if [[ -f $user_config_file ]]; then\n'
     '  if cmp -s "$default_config_file" "$user_config_file"; then\n'
     '    exit 0\n'
     '  fi\n'
     '\n'
     '  backup_config_file=$(mktemp "$user_config_file.bak.$(date +%s).XXXXXX") || exit 1\n'
     '  if ! cp "$user_config_file" "$backup_config_file"; then\n'
     '    rm -f "$backup_config_file"\n'
     '    exit 1\n'
     '  fi\n'
     '  cp -f "$default_config_file" "$user_config_file" || exit 1\n'
     '\n'
     '  echo -e "\\e[31mReplaced $user_config_file with new Hexciri default.\\nSaved backup as ${backup_config_file}.\\n\\n\\e[32mChanges:\\e[0m"\n'
     '  diff "$user_config_file" "$backup_config_file" || true\n'
     'else\n',
     "Refresh block: skip-if-identical, mktemp backup, abort on copy failure (PR #20342 hunk 2)",
     None),
]

for rel, old, new, label, present in REPLACEMENTS:
    if present is None:
        present = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if present in s:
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
print("refresh-config-backups patch: %d file edits applied" % len(changed))
