import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- bin/hexciri-shell-config: commit through the shell when a theme sets config ---
edit(
    "bin/hexciri-shell-config",
    "commit() {\n"
    "  local program=\"$1\" target\n"
    "  shift\n"
    "  [[ ! -e $CONFIG_FILE || -s $CONFIG_FILE ]] || fail \"shell.json is empty; refusing to overwrite it with defaults\"\n"
    "  mkdir -p \"$(dirname \"$CONFIG_FILE\")\"\n",
    "commit() {\n"
    "  local program=\"$1\" target\n"
    "  shift\n"
    "  local shown config result=\"changed\"\n"
    "  while [[ $result == \"changed\" ]] && shown=$(themed_config); do\n"
    "    config=$(jq -c -e \"$@\" \"$program\" <<<\"$shown\") || fail \"could not update shell config\"\n"
    "    result=$(hexciri-shell shell setShellConfig \"$shown\" \"$config\") || fail \"could not update shell config\"\n"
    "  done\n"
    "  [[ $result != \"ok\" ]] || return 0\n"
    "  [[ $result == \"changed\" ]] || fail \"$result\"\n"
    "  [[ ! -e $CONFIG_FILE || -s $CONFIG_FILE ]] || fail \"shell.json is empty; refusing to overwrite it with defaults\"\n"
    "  mkdir -p \"$(dirname \"$CONFIG_FILE\")\"\n",
    "shell-config commit through shell setShellConfig",
)

# --- bin/hexciri-bar: read shown config, reset defaults through commit_defaults ---
edit(
    "bin/hexciri-bar",
    "  commit \"$NORMALIZE\n"
    "    | .bar = \\$defaults[0].bar\n",
    "  commit_defaults bar \"$NORMALIZE\n"
    "    | .bar = \\$defaults[0].bar\n",
    "hexciri-bar defaults through commit_defaults",
)
edit(
    "bin/hexciri-bar",
    "    jq -r '.bar.position // \"top\"' \"$(source_file)\"\n",
    "    jq -r '.bar.position // \"top\"' <(shown_config)\n",
    "hexciri-bar position reads shown config",
)
edit(
    "bin/hexciri-bar",
    "  jq -r '.bar.background // (if .bar.transparent == false then \"opaque\" else \"none\" end)' \"$(source_file)\"\n",
    "  jq -r '.bar.background // (if .bar.transparent == false then \"opaque\" else \"none\" end)' <(shown_config)\n",
    "hexciri-bar background reads shown config",
)
edit(
    "bin/hexciri-bar",
    "  ' \"$(source_file)\" 2>/dev/null || exit 1\n",
    "  ' <(shown_config) 2>/dev/null || exit 1\n",
    "hexciri-bar get reads shown config",
)

# --- bin/hexciri-dock: read shown config, reset defaults through commit_defaults ---
edit(
    "bin/hexciri-dock",
    "    jq -r '.dock.position // \"bottom\"' \"$(source_file)\"\n",
    "    jq -r '.dock.position // \"bottom\"' <(shown_config)\n",
    "hexciri-dock position reads shown config",
)
edit(
    "bin/hexciri-dock",
    "    jq -r '.dock.visibility // (if .dock.autohide == true then \"hidden\" else \"first-app\" end)' \"$(source_file)\"\n",
    "    jq -r '.dock.visibility // (if .dock.autohide == true then \"hidden\" else \"first-app\" end)' <(shown_config)\n",
    "hexciri-dock visibility reads shown config",
)
edit(
    "bin/hexciri-dock",
    "    jq -r --slurpfile defaults \"$DEFAULTS_FILE\" \"$PINNED | .[]\" \"$(source_file)\"\n",
    "    jq -r --slurpfile defaults \"$DEFAULTS_FILE\" \"$PINNED | .[]\" <(shown_config)\n",
    "hexciri-dock pinned reads shown config",
)
edit(
    "bin/hexciri-dock",
    "    jq -r '.dock.background // (if .dock.backdrop == false then \"none\" elif .dock.backdrop == true then \"glassy\" else \"auto\" end)' \"$(source_file)\"\n",
    "    jq -r '.dock.background // (if .dock.backdrop == false then \"none\" elif .dock.backdrop == true then \"glassy\" else \"auto\" end)' <(shown_config)\n",
    "hexciri-dock background reads shown config",
)
edit(
    "bin/hexciri-dock",
    "  commit \"$NORMALIZE | .dock = \\$defaults[0].dock\" --slurpfile defaults \"$DEFAULTS_FILE\"\n",
    "  commit_defaults dock \"$NORMALIZE | .dock = \\$defaults[0].dock\" --slurpfile defaults \"$DEFAULTS_FILE\"\n",
    "hexciri-dock defaults through commit_defaults",
)

print("shell-config/bar/dock theme layout reads: %d edits applied" % changed)
