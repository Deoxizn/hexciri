#!/usr/bin/env bash
# Unit test for theme hook 20 (v2/hexciri-theme-hook-thpm.sh):
#   - refreshes a stale Spicetify backup only when Spotify's prefs version differs
#   - applies the active palette to a new-layout Steam installation through
#     Adwaita-for-Steam v5, atomically, and skips when already current
#   - still invokes thpm hook-run theme-set and never fails the theme switch
#     when Spotify or Steam helpers fail
set -euo pipefail

REPO_ROOT="${1:-$(cd "$(dirname "$0")/../.." && pwd)}"
HOOK="$REPO_ROOT/v2/hexciri-theme-hook-thpm.sh"
[ -f "$HOOK" ] || { echo "test: missing $HOOK" >&2; exit 1; }
bash -n "$HOOK" || { echo "test: $HOOK fails bash -n" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP" 2>/dev/null || true' EXIT
export HOME="$TMP/home"
export XDG_CONFIG_HOME="$TMP/config"
mkdir -p "$HOME/.local/state/hexciri/current/theme" "$HOME/.local/share/Steam/steamui/adwaita" \
  "$HOME/.local/share/steam-adwaita/adwaita/css" "$HOME/.local/share/steam-adwaita/adwaita/colorthemes" \
  "$HOME/.local/share/steam-adwaita/scripts/installer" \
  "$HOME/.config/spotify" "$XDG_CONFIG_HOME/spicetify" "$TMP/bin"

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
orange = "#e7d6b1"
blue = "#9bb9de"
magenta = "#e0bdd3"
cyan = "#9bd0c7"
TOML

# Fake theme-color resolver with the palette above.
cat > "$TMP/bin/hexciri-theme-color" <<'EOF'
#!/usr/bin/env bash
cat <<'TSV'
accent	#9bb9de
foreground	#cfd0e6
background	#212130
dark_background	#191924
darker_background	#111118
lighter_background	#212130
muted	#6f748b
red	#dc96aa
green	#a9d3a6
yellow	#e7d6b1
orange	#e7d6b1
blue	#9bb9de
magenta	#e0bdd3
cyan	#9bd0c7
mode	dark
TSV
EOF
chmod +x "$TMP/bin/hexciri-theme-color"

cat > "$TMP/bin/thpm" <<'EOF'
#!/usr/bin/env bash
printf 'thpm %s\n' "$*" >> "$STUB_LOG"
exit 0
EOF
chmod +x "$TMP/bin/thpm"

cat > "$TMP/bin/spicetify" <<'EOF'
#!/usr/bin/env bash
printf 'spicetify %s\n' "$*" >> "$STUB_LOG"
if [[ ${STUB_SPICETIFY_FAIL:-0} == 1 ]]; then
  echo "spicetify failed" >&2
  exit 1
fi
if [[ ${1:-} == backup && ${2:-} == apply && -n ${STUB_SPICETIFY_CONFIG:-} ]]; then
  python3 - "$STUB_SPICETIFY_CONFIG" "$STUB_SPICETIFY_PREFS" <<'PY'
import configparser
import sys
cfg, prefs = sys.argv[1:3]
version = ""
for line in open(prefs):
    if line.strip().startswith("app.last-launched-version"):
        version = line.split("=", 1)[1].strip().strip('"')
parser = configparser.ConfigParser(interpolation=None)
parser.read(cfg)
if not parser.has_section("Backup"):
    parser.add_section("Backup")
parser.set("Backup", "version", version)
with open(cfg, "w") as stream:
    parser.write(stream)
PY
fi
exit 0
EOF
chmod +x "$TMP/bin/spicetify"

# Fake Adwaita-for-Steam v5 checkout and installer.
printf '5.0\n' > "$HOME/.local/share/steam-adwaita/adwaita/VERSION"
printf '/* shared */\n' > "$HOME/.local/share/steam-adwaita/adwaita/css/shared.css"
printf 'placeholder\n' > "$HOME/.local/share/steam-adwaita/scripts/installer/installer.py"
cat > "$HOME/.local/share/steam-adwaita/install.py" <<'PY'
import argparse
import shutil
from pathlib import Path

parser = argparse.ArgumentParser()
parser.add_argument("--target", required=True)
parser.add_argument("--color-theme", default="adwaita")
parser.add_argument("--color-scheme", default="auto")
parser.add_argument("--accent-color", default="auto")
parser.add_argument("--font", default="adwaita")
parser.add_argument("--windowcontrols-theme", default="auto")
parser.add_argument("--windowcontrols-layout", default="auto")
args, _unknown = parser.parse_known_args()
checkout = Path(__file__).resolve().parent
target = Path(args.target)
steamui = target / "steamui"
index = steamui / "index.html"
original = index.read_bytes()
(steamui / "index.original.html").write_bytes(original)
shutil.copytree(checkout / "adwaita", steamui / "adwaita", dirs_exist_ok=True)
config = f'@import "colorthemes/{args.color_theme}/{args.color_theme}.css";\n:root {{ --adw-color-scheme: {args.color_scheme}; }}\n'
(steamui / "adwaita/config.css").write_text(config)
html = original.decode().replace("</head>", "<link rel=stylesheet href=/adwaita/css/shared.css></head>")
index.write_text(html)
PY

# Fake old Steam install with the legacy THPM skin files.
printf '<html><head></head><body></body></html>\n' > "$HOME/.local/share/Steam/steamui/index.html"
printf 'stale\n' > "$HOME/.local/share/Steam/steamui/adwaita/stale.txt"

cat > "$HOME/.config/spotify/prefs" <<'EOF'
app.last-launched-version="1.3.12.2781.g1dd5c2566d12"
EOF
cat > "$XDG_CONFIG_HOME/spicetify/config-xpui.ini" <<EOF
[Setting]
prefs_path = $HOME/.config/spotify/prefs

[Backup]
version = 1.3.8.620.g39b276d5d7ac
EOF

export STUB_LOG="$TMP/calls.log"
export STUB_SPICETIFY_CONFIG="$XDG_CONFIG_HOME/spicetify/config-xpui.ini"
export STUB_SPICETIFY_PREFS="$HOME/.config/spotify/prefs"
: > "$STUB_LOG"

run_hook() {
  env PATH="$TMP/bin:$PATH" STUB_LOG="$STUB_LOG" \
    STUB_SPICETIFY_CONFIG="$STUB_SPICETIFY_CONFIG" STUB_SPICETIFY_PREFS="$STUB_SPICETIFY_PREFS" \
    ${STUB_SPICETIFY_FAIL:+STUB_SPICETIFY_FAIL="$STUB_SPICETIFY_FAIL"} \
    bash "$HOOK" pastelppuccin >"$TMP/out" 2>"$TMP/err"
}

run_hook
grep -Fxq 'spicetify backup apply' "$STUB_LOG" || { echo "FAIL: stale Spicetify backup was not refreshed" >&2; cat "$STUB_LOG" >&2; exit 1; }
grep -Fq 'refreshed stale Spicetify backup' "$TMP/err" || { echo "FAIL: missing Spotify refresh log" >&2; cat "$TMP/err" >&2; exit 1; }
grep -Fxq 'thpm hook-run theme-set pastelppuccin' "$STUB_LOG" || { echo "FAIL: thpm hook-run not called" >&2; cat "$STUB_LOG" >&2; exit 1; }
grep -Fq 'steam: applied Hexciri palette to 1 Steam installation(s)' "$TMP/err" || { echo "FAIL: Steam hook did not apply" >&2; cat "$TMP/err" >&2; exit 1; }
grep -Fq 'adwaita/css/shared.css' "$HOME/.local/share/Steam/steamui/index.html" || { echo "FAIL: Steam index.html not patched" >&2; exit 1; }
[ -f "$HOME/.local/share/Steam/steamui/index.original.html" ] || { echo "FAIL: Steam original index backup missing" >&2; exit 1; }
[ ! -e "$HOME/.local/share/Steam/steamui/adwaita/stale.txt" ] || { echo "FAIL: old Steam skin files were not replaced" >&2; exit 1; }
grep -Fq 'colorthemes/omarchy/omarchy.css' "$HOME/.local/share/Steam/steamui/adwaita/config.css" || { echo "FAIL: Steam config does not select omarchy color theme" >&2; exit 1; }
grep -Fq -- '--adw-accent-bg-dark: #9bb9de !important;' "$HOME/.local/share/Steam/steamui/adwaita/colorthemes/omarchy/omarchy.css" || { echo "FAIL: Steam palette did not use active accent" >&2; exit 1; }
[ -f "$HOME/.local/share/Steam/steamui/adwaita/VERSION" ] && [ "$(cat "$HOME/.local/share/Steam/steamui/adwaita/VERSION")" = "5.0" ] || { echo "FAIL: Steam skin VERSION not installed" >&2; exit 1; }

# Second run: backup matches now, Steam is current; neither should rerun.
: > "$STUB_LOG"
run_hook
! grep -Fq 'spicetify backup apply' "$STUB_LOG" || { echo "FAIL: fresh Spicetify backup was refreshed again" >&2; cat "$STUB_LOG" >&2; exit 1; }
! grep -Fq 'steam: applied' "$TMP/err" || { echo "FAIL: Steam was re-applied while already current" >&2; cat "$TMP/err" >&2; exit 1; }
grep -Fxq 'thpm hook-run theme-set pastelppuccin' "$STUB_LOG" || { echo "FAIL: thpm hook-run missing on second run" >&2; exit 1; }

# Failed Spotify refresh warns, keeps exit 0, and still runs THPM.
python3 - "$STUB_SPICETIFY_CONFIG" <<'PY'
import configparser, sys
p = configparser.ConfigParser(interpolation=None)
p.read(sys.argv[1])
p.set("Backup", "version", "1.3.8.620.g39b276d5d7ac")
open(sys.argv[1], "w").write("")
p.write(open(sys.argv[1], "w"))
PY
: > "$STUB_LOG"
STUB_SPICETIFY_FAIL=1 run_hook
grep -Fq 'WARN: spotify: Spicetify backup mismatch' "$TMP/err" || { echo "FAIL: failed Spotify refresh did not warn" >&2; cat "$TMP/err" >&2; exit 1; }
grep -Fxq 'thpm hook-run theme-set pastelppuccin' "$STUB_LOG" || { echo "FAIL: thpm hook-run skipped after Spotify failure" >&2; exit 1; }

# Old steam-adwaita checkout warns and leaves an unpatched Steam root alone.
rm -rf "$HOME/.local/share/steam-adwaita/scripts"
printf '<html><head></head><body></body></html>\n' > "$HOME/.local/share/Steam/steamui/index.html"
: > "$STUB_LOG"
STUB_SPICETIFY_FAIL= run_hook
grep -Fq 'WARN: steam: steam-adwaita is not the v5 installer' "$TMP/err" || { echo "FAIL: old steam-adwaita did not warn" >&2; cat "$TMP/err" >&2; exit 1; }
! grep -Fq 'adwaita/css/shared.css' "$HOME/.local/share/Steam/steamui/index.html" || { echo "FAIL: old steam-adwaita modified Steam index.html" >&2; exit 1; }

echo "theme THPM hook test passed: Spotify backup self-heal, Steam v5 palette, failure paths"
