import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
REPLACEMENTS = [
    # omarchy:args header: list --branch (prefix stays omarchy:, the
    # rename map leaves it and the fork router parses it).
    ("bin/hexciri-plugin-add",
     "# omarchy:args=[git-url] [--enable] [--yes]\n",
     "# omarchy:args=[git-url] [--branch <name>] [--enable] [--yes]\n",
     "plugin-add: omarchy:args lists --branch",
     None),
    # Init: branch starts empty (no --branch = default branch, old path).
    ("bin/hexciri-plugin-add",
     "url=\"\"\n"
     "enable_after=\"\"\n",
     "url=\"\"\n"
     "enable_after=\"\"\n"
     "branch=\"\"\n",
     "plugin-add: branch var init",
     None),
    # Usage/help line: list --branch.
    ("bin/hexciri-plugin-add",
     "    echo \"Usage: hexciri plugin add [git-url] [--enable] [--yes]\"\n",
     "    echo \"Usage: hexciri plugin add [git-url] [--branch <name>] [--enable] [--yes]\"\n",
     "plugin-add: usage lists --branch",
     None),
    # Arg parsing: --branch <name> with validation. Allowlist keeps it
    # to ref-safe characters; the leading-dash and .. checks close the
    # git-option-smuggling and ref-traversal cases explicitly. A missing
    # value dies before anything is cloned.
    ("bin/hexciri-plugin-add",
     "  --enable)\n"
     "    enable_after=true\n"
     "    shift\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "  --enable)\n"
     "    enable_after=true\n"
     "    shift\n"
     "    ;;\n"
     "  --branch)\n"
     "    [[ -n ${2:-} ]] || fail \"--branch requires a branch name\"\n"
     "    branch=\"$2\"\n"
     "    if ! [[ $branch =~ ^[A-Za-z0-9._/-]+$ ]] || [[ $branch == -* ]] || [[ $branch == *..* ]]; then\n"
     "      fail \"invalid branch name: $branch\"\n"
     "    fi\n"
     "    shift 2\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "plugin-add: --branch parsing + validation",
     None),
    # Clone: --branch goes through a clone_args array (empty when no
    # --branch, so the no-branch call is byte-identical to before).
    # The fail message names the branch when one was requested.
    ("bin/hexciri-plugin-add",
     "if ! git clone -- \"$url\" \"$stage\"; then\n"
     "  rm -rf \"$stage\"\n"
     "  fail \"failed to clone $url\"\n"
     "fi\n",
     "clone_args=()\n"
     "clone_desc=\"$url\"\n"
     "if [[ -n ${branch:-} ]]; then\n"
     "  clone_args=(--branch \"$branch\")\n"
     "  clone_desc=\"$url (branch $branch)\"\n"
     "fi\n"
     "if ! git clone \"${clone_args[@]}\" -- \"$url\" \"$stage\"; then\n"
     "  rm -rf \"$stage\"\n"
     "  fail \"failed to clone $clone_desc\"\n"
     "fi\n",
     "plugin-add: clone honors --branch",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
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
print("plugin-add-branch patch: %d file edits applied" % len(changed))
