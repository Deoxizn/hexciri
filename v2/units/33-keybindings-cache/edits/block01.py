#!/usr/bin/env python3
"""Unit 33 block01: Upstream #26008 — add JSON output to hexciri menu keybindings."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-menu-keybindings"
raw = p.read_text(encoding="utf-8")

sentinel = "output_keybindings_json()"
if sentinel in raw:
    print("bin/hexciri-menu-keybindings: already patched (#26008), skipping")
    sys.exit(0)

pairs = [
    (
        "      if (!seen) return\n",
        '      if (!seen || !("modmask" in f)) return\n'
        "      parsed = 1\n",
    ),
    (
        "    /^bind/ { emit(); seen = 1; delete f; next }\n",
        "    /[^[:space:]]/ { nonempty = 1 }\n"
        "    /^bind/ { emit(); seen = 1; delete f; next }\n",
    ),
    (
        "    END { emit() }\n",
        '    # hyprctl can print an error such as "unknown request" and exit zero.\n'
        "    END { emit(); if (nonempty && !parsed) exit 1 }\n",
    ),
    (
        '  awk -F $\'\\x1f\' -v alternatives="$(alternative_chord_actions)" \'\n',
        '  awk -F $\'\\x1f\' -v alternatives="$(alternative_chord_actions)" -v format="$1" \'\n',
    ),
    (
        "            args[entries] = arg;\n",
        "            # Keep the full display for sorting. JSON needs the source of\n"
        "            # the label in place of the private dispatch argument.\n"
        '            if (format == "--json") {\n'
        '                metadata[entries] = $3 == "" ? "command" : "description";\n'
        "            } else {\n"
        "                metadata[entries] = arg;\n"
        "            }\n",
    ),
    (
        '        printf "%-*s → %s\\t%s\\t%s\\n", column, chords[entry], actions[entry], dispatchers[entry], args[entry];\n',
        '        printf "%-*s → %s\\t%s\\t%s\\n", column, chords[entry], actions[entry], dispatchers[entry], metadata[entry];\n',
    ),
    (
        "  dynamic=$(dynamic_bindings)\n",
        "  dynamic=$(dynamic_bindings) || return 1\n"
        '  if [[ $1 == "--json" && -z $dynamic ]]; then\n'
        "    return 0\n"
        "  fi\n",
    ),
    (
        "    parse_binding_records |\n"
        "    prioritize_entries |\n"
        "    translate_binding_records\n",
        '    parse_binding_records "$1" |\n'
        "    prioritize_entries |\n"
        "    translate_binding_records || return 1\n",
    ),
    (
        "output_keybindings() {\n"
        "  output_binding_records | cut -f1\n"
        "}\n",
        "output_keybindings() {\n"
        "  output_binding_records | cut -f1\n"
        "}\n\n"
        "# The picker cache holds dispatch arguments and loses the label source. Use\n"
        "# the same resolver before caching, and only publish a complete lookup.\n"
        "output_keybindings_json() (\n"
        "  set -o pipefail\n"
        "  local records\n"
        "  records=$(output_binding_records_uncached --json) || return 1\n\n"
        "  jq -Rn '\n"
        '    [inputs | select(length > 0) | split("\\t")\n'
        "      | .[-2] as $dispatcher\n"
        '      | (.[:-2] | join("\\t") | split(" → ")) as $display\n'
        "      | {\n"
        "          keys: ($display[0] | rtrim),\n"
        '          label: (if .[-1] == "description" then $display[1:] | join(" → ") else $dispatcher end),\n'
        "          action: $dispatcher\n"
        "        }]\n"
        '  \' <<<"$records"\n'
        ")\n",
    ),
    (
        'if [[ ${1:-} == "--print" || ${1:-} == "-p" ]]; then\n'
        "  output_keybindings\n"
        'elif [[ ${1:-} == "--records" ]]; then\n'
        "  output_binding_records\n"
        'elif [[ ${1:-} == "--dispatch" ]]; then\n'
        '  dispatch_binding "${2:-}" "${3:-}"\n',
        'if (( $# == 1 )) && [[ $1 == "--print" || $1 == "-p" ]]; then\n'
        "  output_keybindings\n"
        'elif (( $# == 1 )) && [[ $1 == "--json" ]]; then\n'
        "  output_keybindings_json\n"
        'elif (( $# == 1 )) && [[ $1 == "--records" ]]; then\n'
        "  output_binding_records\n"
        'elif (( $# <= 3 )) && [[ $1 == "--dispatch" ]]; then\n'
        '  dispatch_binding "${2:-}" "${3:-}"\n'
        "elif (( $# )); then\n"
        '  echo "Usage: hexciri menu keybindings [--print|-p|--json]" >&2\n'
        "  exit 2\n",
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"hexciri-menu-keybindings: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-menu-keybindings (#26008)")
