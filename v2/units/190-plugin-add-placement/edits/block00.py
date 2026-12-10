import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #21783: `hexciri plugin add` takes `hexciri plugin enable`'s
# placement flags (--section, --index, --before, --after). One implies
# --enable and is validated before anything is cloned, so a typo refuses
# cleanly instead of leaving a disabled plugin behind. A placement also
# skips the interactive placement prompt.
#
# Anchors are written against the file AFTER unit 106-plugin-add-branch
# runs (106 precedes 190 in MANIFEST): the --branch case sits between
# --enable and --yes, so the placement case slots in between --branch
# and --yes. The two units own separate areas of the same file and do
# not disturb each other.
REPLACEMENTS = [
    # omarchy:args header: list [placement] (prefix stays omarchy:, the
    # rename map leaves it and the fork router parses it). Anchor is the
    # post-106 header, which already lists --branch.
    ("bin/hexciri-plugin-add",
     "# omarchy:args=[git-url] [--branch <name>] [--enable] [--yes]\n",
     "# omarchy:args=[git-url] [--branch <name>] [--enable] [placement] [--yes]\n",
     "plugin-add: omarchy:args lists [placement]",
     None),
    # omarchy:examples header: show the placement form alongside --enable.
    # The rename map already turned the upstream example into hexciri
    # names (hexciri plugin add ... hexciri-weather.git).
    ("bin/hexciri-plugin-add",
     "# omarchy:examples=hexciri plugin add https://github.com/acme/hexciri-weather.git --enable\n",
     "# omarchy:examples=hexciri plugin add https://github.com/acme/hexciri-weather.git --enable | hexciri plugin add https://github.com/acme/hexciri-weather.git --section tray --yes\n",
     "plugin-add: omarchy:examples shows --section form",
     None),
    # Placement prompt skip: a placement given on the command line wins,
    # so select_bar_widget_placement returns at once instead of asking.
    # ENABLE_PLACEMENT is already declared above this function in the
    # pinned file and already passed to hexciri-plugin-enable at the end.
    ("bin/hexciri-plugin-add",
     "select_bar_widget_placement() {\n"
     "  local id=\"$1\"\n"
     "  local section\n"
     "  local default_section\n"
     "  interactive || return 0\n",
     "select_bar_widget_placement() {\n"
     "  local id=\"$1\"\n"
     "  local section\n"
     "  local default_section\n"
     "  (( ${#ENABLE_PLACEMENT[@]} == 0 )) || return 0\n"
     "  interactive || return 0\n",
     "plugin-add: placement skips interactive prompt",
     None),
    # Usage/help line: list the placement flags. Anchor is the post-106
    # usage, which already lists --branch.
    ("bin/hexciri-plugin-add",
     "    echo \"Usage: hexciri plugin add [git-url] [--branch <name>] [--enable] [--yes]\"\n",
     "    echo \"Usage: hexciri plugin add [git-url] [--branch <name>] [--enable] [--section <section>] [--index <n>] [--before|--after <widget-id>] [--yes]\"\n",
     "plugin-add: usage lists placement flags",
     None),
    # Arg parsing: --section/--index/--before/--after, each taking a
    # value. A placement implies --enable; --section and --index values
    # are validated here, before anything is cloned. Anchored on the
    # tail of 106's --branch case so the placement case lands between
    # --branch and --yes.
    ("bin/hexciri-plugin-add",
     "    if ! [[ $branch =~ ^[A-Za-z0-9._/-]+$ ]] || [[ $branch == -* ]] || [[ $branch == *..* ]]; then\n"
     "      fail \"invalid branch name: $branch\"\n"
     "    fi\n"
     "    shift 2\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "    if ! [[ $branch =~ ^[A-Za-z0-9._/-]+$ ]] || [[ $branch == -* ]] || [[ $branch == *..* ]]; then\n"
     "      fail \"invalid branch name: $branch\"\n"
     "    fi\n"
     "    shift 2\n"
     "    ;;\n"
     "  --section | --index | --before | --after)\n"
     "    # A placement is where to enable the plugin, so it implies --enable; the\n"
     "    # values are checked here so a typo refuses before anything is cloned.\n"
     "    [[ -n ${2:-} ]] || fail \"$1 requires a value\"\n"
     "    case \"$1\" in\n"
     "    --section)\n"
     "      [[ $2 =~ ^(left|centerBegin|center|centerEnd|tray|right)$ ]] ||\n"
     "        fail \"section must be left, centerBegin, center, centerEnd, tray, or right\"\n"
     "      ;;\n"
     "    --index)\n"
     "      [[ $2 =~ ^[0-9]+$ ]] || fail \"index must be a non-negative integer\"\n"
     "      ;;\n"
     "    esac\n"
     "    ENABLE_PLACEMENT+=(\"$1\" \"$2\")\n"
     "    enable_after=true\n"
     "    shift 2\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "plugin-add: --section/--index/--before/--after parsing + validation",
     None),
    # --before and --after are mutually exclusive: refuse right after the
    # parse loop, still before anything is cloned.
    ("bin/hexciri-plugin-add",
     "  esac\n"
     "done\n"
     "\n"
     "if [[ -z $url ]]; then\n",
     "  esac\n"
     "done\n"
     "\n"
     "[[ ! \" ${ENABLE_PLACEMENT[*]} \" =~ \" --before \" || ! \" ${ENABLE_PLACEMENT[*]} \" =~ \" --after \" ]] ||\n"
     "  fail \"use only one of --before or --after\"\n"
     "\n"
     "if [[ -z $url ]]; then\n",
     "plugin-add: --before/--after mutual exclusion",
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
print("plugin-add-placement patch: %d file edits applied" % len(changed))
