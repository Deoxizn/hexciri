"""Drop the local-model stack Hexciri does not ship.

Omarchy 4.6 runs local models in containers (Podman/crun, omarchy-local-ai).
Hexciri does not preinclude that stack, so the local-models plugin and every
hexciri-models call are dead here. The plugin directory is removed and the
callers stop offering what cannot run; nothing is stubbed.
"""
import os
import shutil
import sys

root = sys.argv[1]
changed = []

UNSUPPORTED = 'console.warn("local models are not supported on Hexciri")'

REPLACEMENTS = [
    # ---- agents panel ----
    ("shell/plugins/agents/Panel.qml",
     '        Util.execArgv(["bash", "-c", \'hexciri-models remove "$1"; hexciri-models refresh --quiet\', "remove", model.recipe])\n',
     '        ' + UNSUPPORTED + '\n',
     "Panel: removing a local model no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-models", running ? "stop" : "start", model.recipe])\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: start/stop no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-models", "share", model.recipe].concat(model.shared ? ["--off"] : []))\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: share no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-models", "update", "--detach", model.recipe])\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: update no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      : "hexciri-models logs " + recipe + "; logs=$?; hexciri-models dismiss " + recipe + " >/dev/null 2>&1; (exit $logs)"\n',
     '      : "printf \'%s\\\\n\' \'Local models are not supported on Hexciri\'; false"\n',
     "Panel: logs no longer call hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-launch-floating-terminal-with-presentation", "hexciri-models link setup"])\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: link setup no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-models", "start", model.recipe])\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: choosing a model no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     '      Util.execArgv(["hexciri-models", "status", "--write"])\n',
     '      ' + UNSUPPORTED + '\n',
     "Panel: fit check no longer calls hexciri-models"),
    ("shell/plugins/agents/Panel.qml",
     "  // machine runs. The local models service follows hexciri-models and runs\n"
     "  // the setups started from the add screen.\n",
     "  // machine runs. Hexciri does not ship the container-based local model\n"
     "  // stack, so this service stays empty here.\n",
     "Panel: local models comment"),
    ("shell/plugins/agents/Panel.qml",
     "  // lines carry only what names a model, so the status hexciri-models\n"
     "  // rewrites twice a second while one downloads or loads doesn't rebuild\n",
     "  // lines carry only what names a model, so a status rewrite while one\n"
     "  // downloads or loads doesn't rebuild\n",
     "Panel: local status comment"),
    ("shell/plugins/agents/Panel.qml",
     "  // line follows what hexciri-models writes. The panel has no terminal: a\n",
     "  // line follows the model status file. The panel has no terminal: a\n",
     "Panel: local action comment"),

    # ---- usage collector comment ----
    ("bin/hexciri-agent-usage-qwen",
     "  from the launch files hexciri-models overlay qwen writes: a model on\n",
     "  from the launch files the local-model overlay wrote: a model on\n",
     "agent-usage-qwen: comment no longer names the removed command"),

    # ---- hexciri-agent ----
    ("bin/hexciri-agent",
     "# omarchy:args=[--inline] [--pick] [--local-model <recipe>] [--agent <id>]",
     "# omarchy:args=[--inline] [--pick] [--agent <id>]",
     "agent: --local-model leaves the usage line"),
    ("bin/hexciri-agent",
     '    --local-model)\n'
     '      use_local=true\n'
     '      local_model=${2:?--local-model needs a recipe id}\n'
     '      shift 2\n'
     '      ;;\n',
     '    --local-model)\n'
     '      echo "Local models are not supported on Hexciri (the container-based model stack is not shipped)." >&2\n'
     '      exit 1\n'
     '      ;;\n',
     "agent: --local-model fails cleanly"),
    ("bin/hexciri-agent",
     'if [[ $agent == "local" ]]; then\n'
     '  use_local=true\n'
     '  agent=pi\n'
     '  # The model the default pins, unless it\'s since been removed from this\n'
     '  # machine; a paired machine\'s is that machine\'s to answer for.\n'
     '  pinned=$(cat "$HOME/.config/hexciri/defaults/local-model" 2>/dev/null)\n'
     '  if [[ -z $local_model && -n $pinned ]]; then\n'
     '    if [[ $pinned == */* ]] || hexciri-models status --json 2>/dev/null | jq -e --arg recipe "$pinned" \'.models[$recipe]\' >/dev/null; then\n'
     '      local_model=$pinned\n'
     '    fi\n'
     '  fi\n'
     'elif [[ $use_local == "true" ]]; then\n'
     '  agent=pi\n'
     'fi\n',
     'if [[ $agent == "local" ]]; then\n'
     '  echo "Local models are not supported on Hexciri (the container-based model stack is not shipped)." >&2\n'
     '  exit 1\n'
     'fi\n',
     "agent: a local default fails cleanly"),
    ("bin/hexciri-agent",
     '# A model that is set up but not running, as one opened from its launcher may\n'
     '# be, is started first, in the terminal the agent will have: loading takes a\n'
     '# minute or so, and hexciri-models-warmup puts on a show for it there. So\n'
     '# a launch from outside a terminal reruns itself inside one. A model on a\n'
     '# paired machine is that machine\'s to start.\n'
     'if [[ $use_local == "true" && $local_model != */* ]]; then\n'
     '  local_state=$(hexciri-models status --json 2>/dev/null | jq -r --arg recipe "$local_model" \'\n'
     '    (if $recipe == "" then .last // "" else $recipe end) as $recipe\n'
     '    | .models[$recipe] // empty | "\\(.unit)/\\(.sub_state)"\' 2>/dev/null)\n'
     '  if [[ -n $local_state && $local_state != "active/running" ]]; then\n'
     '    if [[ $inline == "true" ]]; then\n'
     '      hexciri-models-warmup ${local_model:+"$local_model"} || exit 1\n'
     '    else\n'
     '      exec hexciri-launch-tui --app-id="$app_id" hexciri-agent --inline "${launch_args[@]}"\n'
     '    fi\n'
     '  fi\n'
     'fi\n',
     '',
     "agent: local model warmup removed"),
    ("bin/hexciri-agent",
     '# A local model points pi at the model `hexciri models use` runs, through a\n'
     '# launch-time overlay Hexciri owns, never by editing pi\'s own config.\n'
     'if [[ $use_local == "true" ]]; then\n'
     '  mapfile -t overlay < <(hexciri-models overlay pi ${local_model:+"$local_model"})\n'
     '  if (( ${#overlay[@]} != 3 )); then\n'
     '    hexciri-notification-send -u critical "$(hexciri-i18n agents.localMissing)" "$(hexciri-i18n agents.localMissingBody)"\n'
     '    exit 1\n'
     '  fi\n'
     '  command+=(--extension "${overlay[0]}" --provider "${overlay[1]}" --model "${overlay[2]}")\n'
     'fi\n',
     '',
     "agent: local model overlay removed"),

    # ---- hexciri-default-agent ----
    ("bin/hexciri-default-agent",
     "# omarchy:args=[local|pi|omp|",
     "# omarchy:args=[pi|omp|",
     "default-agent: local leaves the usage line"),
    ("bin/hexciri-default-agent",
     "# omarchy:examples=hexciri default agent | hexciri default agent codex | hexciri default agent local | hexciri default agent local qwen3.8-27b-gufo",
     "# omarchy:examples=hexciri default agent | hexciri default agent codex",
     "default-agent: local examples removed"),
    ("bin/hexciri-default-agent",
     '  # A local model to pin may follow "local".\n'
     '  (($# == 1)) || { [[ $1 == "local" ]] && (($# == 2)); } || exit 1\n',
     '  (($# == 1)) || exit 1\n',
     "default-agent: no local pin argument"),
    ("bin/hexciri-default-agent",
     '# The local model a default of "local" opens: a recipe, or host/recipe for one\n'
     '# a paired machine shares. Without one it opens the model started last.\n'
     'local_model_file="$HOME/.config/hexciri/defaults/local-model"\n',
     '',
     "default-agent: local pin file removed"),
    ("bin/hexciri-default-agent",
     'local) agent="local"; name="Local model" ;;\n',
     'local) echo "Local models are not supported on Hexciri (the container-based model stack is not shipped)." >&2; exit 1 ;;\n',
     "default-agent: local fails cleanly"),
    ("bin/hexciri-default-agent",
     'elif [[ $agent == "pi" || $agent == "local" ]]; then\n'
     '  # Pi is one of Hexciri\'s base packages, and the local model opens in it, so\n'
     '  # there is nothing to install.\n',
     'elif [[ $agent == "pi" ]]; then\n'
     '  # Pi is one of Hexciri\'s base packages, so there is nothing to install.\n',
     "default-agent: pi-only install branch"),
    ("bin/hexciri-default-agent",
     '  echo "Usage: hexciri-default-agent <local|pi|',
     '  echo "Usage: hexciri-default-agent <pi|',
     "default-agent: local leaves the usage error"),
    ("bin/hexciri-default-agent",
     'if [[ $agent == "local" && -n ${2:-} ]]; then\n'
     '  printf \'%s\\n\' "$2" >"$local_model_file"\n'
     'elif [[ $agent == "local" ]]; then\n'
     '  rm -f "$local_model_file"\n'
     'fi\n',
     '',
     "default-agent: no local pin write"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = os.path.join(root, rel)
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    # The shared unsupported-message replacement makes `new in s` true for
    # every later site, so only skip when the anchor itself is gone.
    if s.count(old) == 0 and (new == "" or new in s):
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

# The agents README still described the local-model lines. Replace the whole
# bullet with the truth, not a reworded command name.
readme = os.path.join(root, "shell/plugins/agents/README.md")
if os.path.exists(readme):
    with open(readme) as f:
        doc = f.read()
    if "not shipped: Hexciri has no container-based" not in doc:
        start = doc.find("- **Local models**")
        end = doc.find("\n- **Default**", start)
        if start != -1 and end != -1:
            doc = (doc[:start]
                   + "- **Local models** - not shipped: Hexciri has no container-based local model stack.\n"
                   + doc[end + 1:])
            with open(readme, "w") as f:
                f.write(doc)
            print("patched: agents README local models note")
            changed.append("agents README local models note")

# The local-models plugin is the UI for the container stack Hexciri does not
# ship. Its service runs `hexciri-models refresh` at startup, which fails on
# every boot, and the agents panel reads it as the local model source.
local_models = os.path.join(root, "shell/plugins/local-models")
if os.path.isdir(local_models):
    shutil.rmtree(local_models)
    print("patched: removed shell/plugins/local-models (container-based model stack not shipped)")
    changed.append("local-models plugin removed")

for label in changed:
    print("patched: %s" % label)
print("local-model removal: %d edits applied" % len(changed))
