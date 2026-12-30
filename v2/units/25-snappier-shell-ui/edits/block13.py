import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-audio-output-sink"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = '''downstream="$(LC_ALL=C pactl list sink-inputs 2>/dev/null |
  awk -v virt="$sink" '
    BEGIN {
      output = virt
      sub(/^effect_input\\./, "effect_output.", output)
    }
    /^Sink Input #/ {target = ""}
    /^[[:space:]]*Sink:/ {target = $2}
    /node\\.name = / {
      name = $0
      sub(/.*node\\.name = "/, "", name)
      sub(/"$/, "", name)
      if (target != "" && (name == output || (output == virt && index(name, virt) == 1))) {selected = target; exit}
      if (target != "" && fallback == "" && index(name, virt) == 1) fallback = target
    }
    /application\\.name = "EasyEffects"/ {
      if (virt == "easyeffects_sink" && target != "") {selected = target; exit}
    }
    END {
      if (selected != "") print selected
      else if (fallback != "") print fallback
    }')"

if [[ -n $downstream ]]; then
  name="$(pactl list sinks short 2>/dev/null |
    awk -v id="$downstream" '$1 == id {print $2; exit}')"
  if [[ -n $name ]]; then
    printf '%s\\n' "$name"
    exit 0
  fi
fi
'''

new = '''downstream="$(LC_ALL=C pactl list sink-inputs 2>/dev/null |
  awk -v virt="$sink" '
    BEGIN {
      output = virt
      sub(/^effect_input\\./, "effect_output.", output)
    }
    FILENAME == ARGV[1] {
      sinks[$1] = $2
      if ($2 != virt && index($2, virt) == 1) longer[$2] = 1
      next
    }
    /^Sink Input #/ {target = ""}
    /^[[:space:]]*Sink:/ {target = $2}
    /node\\.name = / {
      name = $0
      sub(/.*node\\.name = "/, "", name)
      sub(/"$/, "", name)
      if (target == "") next
      if (name == output) {selected = target; exit}
      # Custom stream suffixes vary. A longer matching sink name owns the stream.
      if (fallback != "" || index(name, virt) != 1) next
      for (other in longer) if (index(name, other) == 1) next
      fallback = target
    }
    /application\\.name = "EasyEffects"/ {
      if (virt == "easyeffects_sink" && target != "") {selected = target; exit}
    }
    END {
      id = selected != "" ? selected : fallback
      if (id in sinks) print sinks[id]
    }' <(pactl list sinks short 2>/dev/null) -)"

if [[ -n $downstream ]]; then
  printf '%s\\n' "$downstream"
  exit 0
fi
'''

if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: audio-output-sink keeps similarly named filters separate (#25252)")
elif "FILENAME == ARGV[1]" in s:
    print("audio-output-sink filters: already present, skipping")
else:
    sys.exit("ERROR: audio-output-sink anchor not found")
