#!/usr/bin/env bash
# Unit test for the unit 09 OpenCode theme hook (24-hexciri-opencode).
# Runs the hook against an isolated HOME and checks the generated theme,
# cli.json merge (OpenCode 2), tui.json compatibility, and reload signal.
set -euo pipefail

REPO_ROOT="${1:-$(cd "$(dirname "$0")/../.." && pwd)}"
HOOK="$REPO_ROOT/v2/units/09-opencode/hooks/24-hexciri-opencode"
THEME_ENV="$REPO_ROOT/v2/hexciri-theme-env.sh"
[ -f "$HOOK" ] || { echo "test: missing $HOOK" >&2; exit 1; }
[ -f "$THEME_ENV" ] || { echo "test: missing $THEME_ENV" >&2; exit 1; }
bash -n "$HOOK" || { echo "test: $HOOK fails bash -n" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP" 2>/dev/null || true' EXIT
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$HOME/.local/state/hexciri/current/theme" "$XDG_CONFIG_HOME/opencode" "$TMP/bin"
cat > "$HOME/.local/state/hexciri/current/theme/colors.toml" <<'TOML'
mode = "dark"
accent = "#9bb9de"
foreground = "#cfd0e6"
background = "#212130"
dark_background = "#191924"
darker_background = "#111118"
lighter_background = "#212130"
muted = "#6f748b"
red = "#dc96aa"
green = "#a9d3a6"
yellow = "#e7d6b1"
blue = "#9bb9de"
magenta = "#e0bdd3"
cyan = "#9bd0c7"
bright_red = "#e4adbc"
bright_green = "#bdddba"
bright_yellow = "#f0e5cc"
bright_blue = "#b0c6e8"
bright_magenta = "#ecd0e2"
bright_cyan = "#afd9d2"
bright_foreground = "#e2e3f0"
TOML
cat > "$XDG_CONFIG_HOME/opencode/cli.json" <<'JSON'
{
  "$schema": "https://opencode.ai/v2/cli.json",
  "theme": {
    "name": "omarchy",
    "mode": "dark"
  },
  "plugins": ["./herdr-opencode"],
  "keybinds": {
    "leader": "ctrl+x"
  }
}
JSON
cat > "$XDG_CONFIG_HOME/opencode/tui.json" <<'JSON'
{
  "$schema": "https://opencode.ai/tui.json",
  "theme": "omarchy",
  "keep": true
}
JSON
cat > "$TMP/bin/opencode" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
cat > "$TMP/bin/hexciri-restart-opencode" <<EOF
#!/usr/bin/env bash
printf 'restart\n' >> "$TMP/restart.log"
EOF
chmod +x "$TMP/bin/opencode" "$TMP/bin/hexciri-restart-opencode"

PATH="$TMP/bin:$PATH" HEXCIRI_THEME_ENV="$THEME_ENV" bash "$HOOK" >"$TMP/out" 2>"$TMP/err"

python3 - "$HOME" "$XDG_CONFIG_HOME" "$TMP" <<'PY'
import json
import os
import sys

home, config, tmp = sys.argv[1:4]
theme_path = os.path.join(config, "opencode", "themes", "hexciri.json")
cli_path = os.path.join(config, "opencode", "cli.json")
tui_path = os.path.join(config, "opencode", "tui.json")

theme = json.load(open(theme_path))
t = theme["theme"]
assert t["accent"] == "#9bb9de", t
assert t["background"] == "#212130", t
assert t["text"] == "#cfd0e6", t
assert t["selectedListItemText"] == "#212130", t
assert t["markdownStrong"] == "#cfd0e6", t

cli = json.load(open(cli_path))
assert cli["theme"]["name"] == "hexciri", cli
assert cli["theme"]["mode"] == "dark", cli
assert cli["plugins"] == ["./herdr-opencode"], cli
assert cli["keybinds"] == {"leader": "ctrl+x"}, cli
assert cli["$schema"] == "https://opencode.ai/v2/cli.json", cli

tui = json.load(open(tui_path))
assert tui["theme"] == "hexciri", tui
assert tui["keep"] is True, tui

with open(os.path.join(tmp, "restart.log")) as f:
    assert f.read().splitlines() == ["restart"], "restart signal missing"
PY

# Rerun is idempotent and preserves user edits to cli.json.
python3 - "$XDG_CONFIG_HOME/opencode/cli.json" <<'PY'
import json, sys
p = sys.argv[1]
d = json.load(open(p))
d["theme"]["name"] = "other"
d["cursor"] = {"style": "block", "blinking": True}
json.dump(d, open(p, "w"), indent=2)
PY
PATH="$TMP/bin:$PATH" HEXCIRI_THEME_ENV="$THEME_ENV" bash "$HOOK" >/dev/null 2>&1
python3 - "$XDG_CONFIG_HOME/opencode/cli.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
assert d["theme"] == {"name": "hexciri", "mode": "dark"}, d["theme"]
assert d["cursor"] == {"style": "block", "blinking": True}, d
PY

echo "opencode theme hook test passed: theme, cli.json merge, tui.json, reload"
