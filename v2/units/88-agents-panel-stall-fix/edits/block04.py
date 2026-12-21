import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-default-agent"
changed = 0


def edit(old, new, label):
    global changed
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
    print("patched: %s" % label)


edit('codex) agent="codex"; name="Codex" ;;\ncrush) agent="crush"; name="Crush" ;;\ngrok) agent="grok"; name="Grok" ;;\nopenclaw) agent="openclaw"; name="OpenClaw"; agent_installer="hexciri-install-openclaw-cli" ;;\nagy | antigravity | antigravity-cli | gemini | gemini-cli) agent="agy"; name="Antigravity"; agent_package="antigravity-cli" ;;\nhermes) agent="hermes"; name="Hermes"; agent_installer="hexciri-install-hermes-cli" ;;\ncopilot | github-copilot) agent="copilot"; name="GitHub Copilot" ;;\nmuse | muse-code | musecode) agent="muse"; name="Muse Code" ;;\ncursor | cursor-agent) agent="cursor-agent"; name="Cursor CLI" ;;\n',
     'codex) agent="codex"; name="Codex" ;;\ncrush) agent="crush"; name="Crush" ;;\ngrok) agent="grok"; name="Grok" ;;\nopenclaw) agent="openclaw"; name="OpenClaw" ;;\nagy | antigravity | antigravity-cli | gemini | gemini-cli) agent="agy"; name="Antigravity"; agent_package="antigravity-cli" ;;\nhermes) agent="hermes"; name="Hermes" ;;\ncopilot | github-copilot) agent="copilot"; name="GitHub Copilot" ;;\nmuse | muse-code | musecode) agent="muse"; name="Muse Code" ;;\ncursor | cursor-agent) agent="cursor-agent"; name="Cursor CLI" ;;\n',
     'default-agent hunk 1')

edit('qwen | qwen-code) agent="qwen"; name="Qwen Code" ;;\ndsh | deepseek | deepseek-harness)\n  agent="dsh"; name="DeepSeek Harness"; agent_package="npm:@deepseek-ai/dsh"\n  # Every DSH release so far is a prerelease. A declared "latest" follows the\n  # npm latest tag, but `mise use` lists only stable versions unless told to\n  # include prereleases.\n  agent_prereleases=true\n  ;;\nmcode | minimax-code | minimax) agent="mcode"; name="MiniMax Code"; agent_tool="npm:@minimax-ai/code"; agent_package="$agent_tool[allow_builds=better-sqlite3]" ;;\n',
     'qwen | qwen-code) agent="qwen"; name="Qwen Code" ;;\ndsh | deepseek | deepseek-harness)\n  agent="dsh"; name="DeepSeek Harness"; agent_package="npm:@deepseek-ai/dsh"\n  # Every DSH release so far is a prerelease.\n  agent_prereleases=true\n  ;;\nmcode | minimax-code | minimax) agent="mcode"; name="MiniMax Code"; agent_tool="npm:@minimax-ai/code"; agent_package="$agent_tool[allow_builds=better-sqlite3]" ;;\n',
     'default-agent hunk 2')

edit("esac\n\nagent_package=${agent_package:-$agent}\n# Hexciri declares a tool that takes backend options under its bare name, with\n# the options inside the declaration's table, because mise drops bracket options\n# from a table-valued key. The bracketed package is only for the user's config.\nagent_tool=${agent_tool:-$agent_package}\n\n# Hermes and OpenClaw are not mise tools: each is a self-updating runtime in\n# the user's home, Hermes the desktop app's and OpenClaw the one its Control\n# UI updates. Each has its own installer with the same --check/--now contract\n# mise-backed agents get from mise; see hexciri-install-hermes-cli and\n# hexciri-install-openclaw-cli.\nif [[ -n ${agent_installer:-} ]]; then\n  # Not hexciri-cmd-present: a command on PATH says nothing about whether the\n  # install behind it finished or runs the sessions hexciri-agent starts.\n",
     'esac\n\nagent_package=${agent_package:-$agent}\nagent_tool=${agent_tool:-$agent_package}\n\nif [[ -n ${agent_installer:-} ]]; then\n  # Not hexciri-cmd-present: a command on PATH says nothing about whether the\n  # install behind it finished or runs the sessions hexciri-agent starts.\n',
     'default-agent hunk 3')

edit('  agent_present() { true; }\n  agent_install() { true; }\nelse\n  # hexciri-mise-install\'s wrappers run `mise use` and `mise x`, current ones on\n  # lines of their own and older ones after an inline variable; either way\n  # running one installs the tool it wraps. A symlink is the user\'s own install.\n  mise_wrapper() {\n    [[ ! -L $1 ]] && head -c 4096 "$1" | grep -qaE \'mise (use|x) \'\n  }\n\n  # Anything at the wrapper\'s path other than the wrapper is the user\'s own\n  # install, such as the symlink Cursor\'s installer leaves. A mise copy would\n  # only shadow it, since the mise shims precede ~/.local/bin on PATH.\n  user_install() {\n    [[ -x $HOME/.local/bin/$agent ]] && ! mise_wrapper "$HOME/.local/bin/$agent"\n  }\n  # A system install counts too: v1 installed opencode with pacman, and\n  # a /usr/bin binary is a real install, not a mise shim. Only mise\'s own\n  # shims and command wrappers are skipped, as in\n  # hexciri-agent-account-add\'s cli_missing().\n  system_install() {\n    local mise_data=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}\n    local dir path=""\n    local IFS=:\n    for dir in $PATH; do\n      if [[ $dir != "$mise_data/command-wrappers/bin" && $dir != "$mise_data/shims" ]]; then\n        path+="${path:+:}$dir"\n      fi\n    done\n    PATH=$path type -P "$agent" >/dev/null\n  }\n  agent_present() { user_install || system_install || mise where "$agent_tool" &>/dev/null; }\n  # Hexciri declares the default agents as mise tools, so installing one is\n  # enough and leaves the user\'s config alone. A user who removed the\n  # preinstalls, like one without Hexciri\'s declarations, selects it instead.\n  # An npm-backed agent needs node, itself a lazy tool where Hexciri declares\n  # it, and mise won\'t install it as the agent\'s dependency while it\'s missing.\n  npm_backed() {\n    [[ $1 == npm:* || $(mise tool "${1%%\\[*}" --backend 2>/dev/null) == npm:* ]]\n  }\n  agent_install() {\n    # A system install is a real install too (pacman opencode, v1): do\n    # not mise-install over it just because it is not in ~/.local/bin.\n    user_install || system_install && return\n    if hexciri-mise-default-tools declares "$agent_tool"; then\n      if npm_backed "$agent_tool"; then\n        mise install node "$agent_tool"\n      else\n        mise install "$agent_tool"\n      fi\n    else\n      if npm_backed "$agent_package" && ! mise where node &>/dev/null; then\n        mise install node || return 1\n      fi\n      if [[ ${agent_prereleases:-} == "true" ]]; then\n        MISE_PRERELEASES=true mise use -g "$agent_package"\n      else\n        mise use -g "$agent_package"\n      fi\n    fi\n  }\nfi\n\n',
     '  agent_present() { true; }\n  agent_install() { true; }\nelse\n  # Anything at the wrapper\'s path is the user\'s own install, such as the\n  # symlink Cursor\'s installer leaves.\n  user_install() {\n    [[ -x $HOME/.local/bin/$agent ]]\n  }\n  # A system install counts too: v1 installed opencode with pacman, and a\n  # /usr/bin binary is a real install.\n  system_install() {\n    type -P "$agent" >/dev/null\n  }\n  agent_present() { user_install || system_install; }\n  # mise is gone from Hexciri, so an agent installs from pacman/AUR when a\n  # package exists. Otherwise it says so plainly; no silent failure.\n  agent_install() {\n    user_install || system_install && return\n    hexciri-pkg-present "$agent_package" 2>/dev/null && return 0\n    if hexciri-pkg-add "$agent_package" 2>/dev/null || hexciri-pkg-aur-add "$agent_package" 2>/dev/null; then\n      return 0\n    fi\n    echo "$name is not installed. Install it with: hexciri pkg add $agent_package" >&2\n    return 1\n  }\nfi\n\n',
     'default-agent hunk 4')

edit('  if [[ $installing == "true" && -n ${agent_installer:-} ]]; then\n    echo "Could not install $name" >&2\n  elif [[ $installing == "true" ]]; then\n    echo "Could not install $name with mise" >&2\n  else\n    echo "Could not set $name as the default coding agent" >&2\n  fi\n',
     '  if [[ $installing == "true" && -n ${agent_installer:-} ]]; then\n    echo "Could not install $name" >&2\n  elif [[ $installing == "true" ]]; then\n    echo "Could not install $name" >&2\n  else\n    echo "Could not set $name as the default coding agent" >&2\n  fi\n',
     'default-agent hunk 5')

print("agents without mise: %d edits applied" % changed)
