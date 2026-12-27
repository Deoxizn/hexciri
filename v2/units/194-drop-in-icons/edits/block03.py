import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-icons"


def edit(old, new, label):
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        sys.exit("ERROR: %s anchor occurs %d times, want 1: %s" % (fp, s.count(old), label))
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: %s" % label)


edit(
    'exec 7>"$CURRENT/.icons.lock"\n'
    'flock 7\n'
    '\n'
    'if [[ $IF_CHANGED == "true" && ! -d $THEME ]]; then\n',
    'exec 7>"$CURRENT/.icons.lock"\n'
    'flock 7\n'
    '\n'
    '# A killed draw leaves a .icons.* scratch dir behind; the lock is held, so\n'
    '# no other draw can be using one and anything left here is dead debris.\n'
    'for _stale in "$CURRENT"/.icons.*; do\n'
    '  [[ -d $_stale && ! -L $_stale ]] && rm -rf "$_stale"\n'
    'done\n'
    '\n'
    'if [[ $IF_CHANGED == "true" && ! -d $THEME ]]; then\n',
    "theme-set-icons: clear stale .icons.* scratch dirs under the lock",
)

edit(
    "    printf 'set\\t%s\\n' \"$SET\"\n"
    "    printf 'links\\t%s\\n' \"$LINKS\"\n",
    "    printf 'set\\t%s\\n' \"$SET\"\n"
    "    printf 'links\\t%s\\n' \"$LINKS\"\n"
    "    printf 'renderer\\t2\\n'\n",
    "theme-set-icons: stamp renderer version (one-time lowercase alias backfill)",
)

edit(
    'declare -A drawn=()\n'
    'rendered_svgs=("$scratch/out"/*.svg)\n'
    'missing_links=()\n'
    'run_batched mv -f -t "$ICONS" -- "${rendered_svgs[@]}" || exit 1\n'
    'for icon in "${rendered_svgs[@]}"; do\n'
    '  name=${icon##*/}\n'
    '  drawn[$name]=1\n'
    '  # A working icon of the user\'s own stays; a dangling link at the name goes.\n'
    '  [[ -e $LINKS/$name ]] || missing_links+=("$ICONS/$name")\n'
    'done\n'
    'links_changed=0\n',
    'declare -A drawn=()\n'
    'declare -A rendered_names=()\n'
    'rendered_svgs=("$scratch/out"/*.svg)\n'
    'missing_links=()\n'
    'run_batched mv -f -t "$ICONS" -- "${rendered_svgs[@]}" || exit 1\n'
    'for icon in "${rendered_svgs[@]}"; do\n'
    '  rendered_names[${icon##*/}]=1\n'
    'done\n'
    'for icon in "${rendered_svgs[@]}"; do\n'
    '  name=${icon##*/}\n'
    '  drawn[$name]=1\n'
    '  # Some shell widgets look themed icons up by their lowercased name\n'
    '  # (e.g. io.github.lgse.strata for Icon=io.github.lgse.Strata). Keep a\n'
    '  # lowercase alias beside the real render and in hicolor when the set\n'
    '  # has no lowercase template of its own, so both lookups hit the\n'
    '  # active theme\'s drawing instead of logging a missing icon.\n'
    '  lower=${name,,}\n'
    '  if [[ $lower != "$name" && -z ${rendered_names[$lower]:-} ]]; then\n'
    '    alias="$ICONS/$lower"\n'
    '    ln -sfn "$name" "$alias" || exit 1\n'
    '    drawn[$lower]=1\n'
    '    # A working icon of the user\'s own stays; a dangling link goes.\n'
    '    [[ -e $LINKS/$lower ]] || missing_links+=("$alias")\n'
    '  fi\n'
    '  # A working icon of the user\'s own stays; a dangling link at the name goes.\n'
    '  [[ -e $LINKS/$name ]] || missing_links+=("$ICONS/$name")\n'
    'done\n'
    'links_changed=0\n',
    "theme-set-icons: lowercase aliases for case-sensitive icon names",
)
