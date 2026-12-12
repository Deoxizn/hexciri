import sys

# Upstream #22795 (2026-12-11): guard packaged Bun x64 agents on pre-SSE4.2
# CPUs. Hexciri has no hexciri-install-ai-cli, so the guards land on the paths
# it does have: default-agent selection/install and the agent launcher. A
# user-installed binary outside /usr/bin passes untouched.
root = sys.argv[1]

DEFAULT_GUARD = r'''# Packaged Bun agents need SSE4.2 + POPCNT on x86-64 (upstream #22795).
# A user install outside /usr/bin is left alone.
agent_cpu_ok() {
  local location
  [[ -x $HOME/.local/bin/$agent ]] && return 0
  location=$(type -P "$agent" 2>/dev/null || true)
  [[ -n $location && $location != "/usr/bin/$agent" && $location != "/bin/$agent" ]] && return 0
  hexciri-agent-cpu-supported "$agent"
}

'''

AGENT_FN = r'''# Packaged Bun agents need SSE4.2 + POPCNT on x86-64 (upstream #22795).
# A user install outside /usr/bin is left alone.
agent_cpu_guard() {
  local location
  [[ -x $HOME/.local/bin/$agent ]] && return 0
  location=$(type -P "$agent" 2>/dev/null || true)
  [[ -n $location && $location != "/usr/bin/$agent" && $location != "/bin/$agent" ]] && return 0
  hexciri-agent-cpu-supported "$agent"
}

'''

edits = [
    (root + "/bin/hexciri-default-agent",
     """fi

if [[ $checking == "true" ]]; then
  agent_present
  exit
fi
""",
     """fi

""" + DEFAULT_GUARD + """if [[ $checking == "true" ]]; then
  agent_present && agent_cpu_ok
  exit
fi

agent_cpu_ok || exit 1
""",
     "default-agent guards Bun agents by CPU"),
    (root + "/bin/hexciri-agent",
     """[[ $PWD == "$HOME" && -d $HOME/Work ]] && cd "$HOME/Work"
""",
     """[[ $PWD == "$HOME" && -d $HOME/Work ]] && cd "$HOME/Work"

""" + AGENT_FN,
     "agent CPU guard helper"),
    (root + "/bin/hexciri-agent",
     """if [[ -n $agent_override ]]; then
  agent=$agent_override
  if hexciri-cmd-missing "$agent"; then
""",
     """if [[ -n $agent_override ]]; then
  agent=$agent_override
  agent_cpu_guard || exit 1
  if hexciri-cmd-missing "$agent"; then
""",
     "agent --agent override guards Bun agents by CPU"),
    (root + "/bin/hexciri-agent",
     """elif [[ $use_local == "true" ]]; then
  agent=pi
fi

""",
     """elif [[ $use_local == "true" ]]; then
  agent=pi
fi

agent_cpu_guard || exit 1

""",
     "agent launch guards Bun agents by CPU"),
]

for path, old, new, label in edits:
    try:
        with open(path, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor for %s occurs %d times in %s, want exactly 1"
              % (label, s.count(old), path), file=sys.stderr)
        sys.exit(1)
    with open(path, "w", encoding="utf-8") as f:
        f.write(s.replace(old, new, 1))
    print("patched: %s" % label)
