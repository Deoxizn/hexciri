import json, sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-update",
     "  # AUR packages build against the upgraded system, so they go after it, and\n"
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n",
     "  # AUR packages build against the upgraded system, so they go after it, and\n"
     "  # share the update's one authorization like every step before them. One\n"
     "  # broken AUR package must not skip boot verification or the reboot prompt.\n"
     "  aur_updated=1\n"
     "  hexciri-update-aur-pkgs || aur_updated=0\n",
     "update: AUR failure does not abort the update"),
    ("bin/hexciri-update",
     '  if (( mise_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.miseFailed "\'hexciri update mise\'")\\e[0m" >&2\n'
     '  fi\n',
     '  if (( mise_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.miseFailed "\'hexciri update mise\'")\\e[0m" >&2\n'
     '  fi\n'
     '\n'
     '  if (( aur_updated == 0 )); then\n'
     '    echo -e "\\e[33m\\n$(hexciri-i18n update.aurFailed "\'hexciri update aur pkgs\'")\\e[0m" >&2\n'
     '  fi\n',
     "update: AUR failure warning with retry command"),
    ("default/i18n/en/cli.json",
     '  "update.miseFailed": "Some mise tools could not be updated. Review the errors above and run %1 to retry.",\n',
     '  "update.miseFailed": "Some mise tools could not be updated. Review the errors above and run %1 to retry.",\n'
     '  "update.aurFailed": "Some AUR packages could not be updated. Review the errors above and run %1 to retry.",\n',
     "cli.json: update.aurFailed string"),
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

# cli.json must still parse.
try:
    json.loads(open(root + "/default/i18n/en/cli.json").read())
except Exception as e:
    print("ERROR: cli.json does not parse after the AUR edit: %s" % e, file=sys.stderr)
    sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("AUR failure finish edits: %d applied" % len(changed))
