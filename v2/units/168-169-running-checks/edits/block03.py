import sys

root = sys.argv[1]

# --- bin/hexciri-toggle-nightlight ---
fp = root + "/bin/hexciri-toggle-nightlight"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = "ON_TEMP=4000\nOFF_TEMP=6500\nIDENTITY_TEMP=6000\n"
new1 = ("DEFAULT_ON_TEMP=4000\n"
        "MIN_ON_TEMP=1000\n"
        "OFF_TEMP=6500\n"
        "IDENTITY_TEMP=6000\n"
        'SHELL_CONFIG="${HOME}/.config/omarchy/shell.json"\n'
        "\n"
        "configured_on_temp() {\n"
        "  local temp\n"
        "\n"
        "  [[ -r $SHELL_CONFIG ]] || { printf '%s\\n' \"$DEFAULT_ON_TEMP\"; return; }\n"
        "  temp=$(jq -r --argjson min \"$MIN_ON_TEMP\" --argjson identity \"$IDENTITY_TEMP\" '\n"
        "    if type == \"object\"\n"
        "       and .version == 1\n"
        "       and (.nightlight | type) == \"object\"\n"
        "       and (.nightlight.temperature | type) == \"number\"\n"
        "       and (.nightlight.temperature == (.nightlight.temperature | floor))\n"
        "       and (.nightlight.temperature >= $min)\n"
        "       and (.nightlight.temperature < $identity)\n"
        "    then (.nightlight.temperature | floor)\n"
        "    else empty\n"
        "    end\n"
        "  ' \"$SHELL_CONFIG\" 2>/dev/null) || true\n"
        "\n"
        "  if [[ -n $temp ]]; then\n"
        "    printf '%s\\n' \"$temp\"\n"
        "  else\n"
        "    printf '%s\\n' \"$DEFAULT_ON_TEMP\"\n"
        "  fi\n"
        "}\n"
        "\n")
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "configured_on_temp" not in s:
        sys.exit("ERROR: nightlight bin header anchor not found")

old2 = "  TARGET_TEMP=$ON_TEMP\n"
new2 = "  TARGET_TEMP=$(configured_on_temp)\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "TARGET_TEMP=$(configured_on_temp)" not in s:
        sys.exit("ERROR: nightlight bin target anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: toggle-nightlight reads config temperature (#25029)")

# --- NightlightModel.js ---
fp = root + "/shell/plugins/services/nightlight/NightlightModel.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old3 = "// Temperatures below the identity point count as night light. Keep in sync\n// with bin/hexciri-toggle-nightlight, which applies the same threshold.\n"
new3 = ("// Temperatures below the identity point count as night light. Keep in sync\n"
        "// with bin/hexciri-toggle-nightlight, which applies the same threshold and\n"
        "// config bounds.\n"
        "var DEFAULT_NIGHT_TEMPERATURE = 4000\n"
        "var MIN_NIGHT_TEMPERATURE = 1000\n")
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if "DEFAULT_NIGHT_TEMPERATURE = 4000" not in s:
        sys.exit("ERROR: NightlightModel header anchor not found")

old4 = "var IDENTITY_TEMPERATURE = 6000\n"
new4 = "var IDENTITY_TEMPERATURE = 6000\n"
# insert temperatureFromConfig after temperatureFromOutput? We'll add function before isNightlight.
old5 = "function isNightlight(temperature) {\n"
new5 = ("function temperatureFromConfig(value, fallback) {\n"
        "  var defaultTemp = fallback === undefined ? DEFAULT_NIGHT_TEMPERATURE : fallback\n"
        "  if (typeof value !== \"number\" || !isFinite(value) || Math.floor(value) !== value) return defaultTemp\n"
        "  if (value < MIN_NIGHT_TEMPERATURE || value >= IDENTITY_TEMPERATURE) return defaultTemp\n"
        "  return value\n"
        "}\n"
        "\n"
        "function isNightlight(temperature) {\n")
if old5 in s:
    s = s.replace(old5, new5, 1)
else:
    if "function temperatureFromConfig" not in s:
        sys.exit("ERROR: NightlightModel isNightlight anchor not found")

old6 = """if (typeof module !== "undefined") {
  module.exports = {
    IDENTITY_TEMPERATURE: IDENTITY_TEMPERATURE,
    temperatureFromOutput: temperatureFromOutput,
    isNightlight: isNightlight
  }
}"""
new6 = """if (typeof module !== "undefined") {
  module.exports = {
    DEFAULT_NIGHT_TEMPERATURE: DEFAULT_NIGHT_TEMPERATURE,
    MIN_NIGHT_TEMPERATURE: MIN_NIGHT_TEMPERATURE,
    IDENTITY_TEMPERATURE: IDENTITY_TEMPERATURE,
    temperatureFromOutput: temperatureFromOutput,
    temperatureFromConfig: temperatureFromConfig,
    isNightlight: isNightlight
  }
}"""
if old6 in s:
    s = s.replace(old6, new6, 1)
else:
    if "temperatureFromConfig: temperatureFromConfig" not in s:
        sys.exit("ERROR: NightlightModel exports anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: NightlightModel.js adds temperatureFromConfig (#25029)")

# --- Service.qml ---
fp = root + "/shell/plugins/services/nightlight/Service.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old7 = """  // Keep in sync with bin/hexciri-toggle-nightlight, which sets the same
  // temperatures for callers outside the shell (keybindings, menu, ssh).
  readonly property int nightTemperature: 4000
"""
new7 = """  // Keep in sync with bin/hexciri-toggle-nightlight, which reads the same
  // shell.json setting for callers outside the shell (keybindings, menu, ssh).
  readonly property int defaultNightTemperature: NightlightModel.DEFAULT_NIGHT_TEMPERATURE
  readonly property var nightlightConfig: shell && shell.shellConfig && shell.shellConfig.nightlight
    ? shell.shellConfig.nightlight : ({})
  readonly property int nightTemperature: NightlightModel.temperatureFromConfig(nightlightConfig.temperature, defaultNightTemperature)
"""
if old7 in s:
    s = s.replace(old7, new7, 1)
else:
    if "NightlightModel.temperatureFromConfig" not in s:
        sys.exit("ERROR: Service.qml nightTemperature anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Service.qml reads nightlight config (#25029)")
