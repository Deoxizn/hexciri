#!/usr/bin/env bash
# End-to-end theme.toml test for #8720 orchestrator stage 2.
#
# Usage: theme-set-toml-test.sh <FORK_OUT>
#
# Runs the real pipeline in an isolated HOME with stubbed desktop apps:
#   1. apply a theme.toml theme (theme-unpack -> templates/color)
#   2. verify unpack settings flow into templates and layout is applied
#   3. verify extracted Hexciri hooks (applied-state, hooks, icons, restart) run
#   4. verify theme-mode light/dark keeps the current background (KEEP_BACKGROUND)
#   5. verify a git-clone theme.toml is unpacked with --untrusted (no editor plugin)
set -euo pipefail

FORK_OUT="${1:?usage: theme-set-toml-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
V2_DIR="$(cd "$TEST_DIR/.." && pwd)"
for _bin in hexciri-theme-set hexciri-theme-unpack hexciri-theme-color \
  hexciri-theme-set-templates hexciri-theme-set-layout hexciri-theme-mode; do
  [ -x "$FORK_OUT/bin/$_bin" ] || { echo "test: missing $FORK_OUT/bin/$_bin" >&2; exit 1; }
done
[ -f "$V2_DIR/hexciri-theme-applied-state" ] || { echo "test: missing $V2_DIR/hexciri-theme-applied-state" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'sleep 0.2; rm -rf "$TMP" 2>/dev/null || true' EXIT
STUB="$TMP/bin"
HOME_TMP="$TMP/home"
RUNDIR="$TMP/run"
STUB_LOG="$TMP/calls.log"
mkdir -p "$STUB" "$HOME_TMP/.config/hexciri/themes" "$RUNDIR" "$TMP/state" "$TMP/cache"
chmod 700 "$RUNDIR"
: > "$STUB_LOG"

export HOME="$HOME_TMP"
export XDG_STATE_HOME="$TMP/state"
export XDG_CACHE_HOME="$TMP/cache"
export XDG_RUNTIME_DIR="$RUNDIR"
export HEXCIRI_PATH="$FORK_OUT"
export HEXCIRI_THEME_WAIT=1
export STUB_LOG STUB_FORK_OUT="$FORK_OUT" STUB_V2_DIR="$V2_DIR"
unset HEXCIRI_THEME_HEADLESS HEXCIRI_THEME_OFFLINE HEXCIRI_THEME_SKIP_BACKGROUND HEXCIRI_THEME_KEEP_BACKGROUND || true

make_stub() {
  local name="$1"
  cat > "$STUB/$name" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
{
  printf '%s' "${0##*/}"
  if (( $# > 0 )); then printf ' %s' "$@"; fi
  printf '\n'
} >&9
flock -u 9
exit 0
EOF
  chmod +x "$STUB/$name"
}

for _cmd in \
  hexciri-theme-set-icons hexciri-restart-terminal hexciri-theme-set-foot \
  hexciri-theme-set-tmux hexciri-restart-btop hexciri-restart-opencode \
  hexciri-restart-helix hexciri-theme-set-hunk hexciri-restart-hyprctl \
  hexciri-theme-set-gnome hexciri-theme-set-qt hexciri-theme-set-pi \
  hexciri-theme-set-claude hexciri-theme-set-hermes hexciri-theme-set-t3code \
  hexciri-theme-set-herdr-app hexciri-theme-set-browser \
  hexciri-theme-set-vscode hexciri-theme-set-obsidian \
  hexciri-theme-set-retroarch hexciri-theme-set-keyboard \
  hexciri-theme-set-fcitx5 hexciri-theme-set-cursors hexciri-icons-sync hexciri-theme-bg-cache \
  hexciri-restart-shell hexciri-theme-set-herdr-machines \
  hexciri-hyprland-workspace-layout-default hexciri-theme-set-splash \
  hexciri-boot-sync-dracut hexciri-hook hexciri-shell; do
  make_stub "$_cmd"
done

cat > "$STUB/pgrep" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'pgrep %s\n' "$*" >&9
flock -u 9
exit 0
EOF
chmod +x "$STUB/pgrep"

cat > "$STUB/setsid" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
chmod +x "$STUB/setsid"
make_stub sudo

# Background helpers: no OWE intro, animations off, so transitions stay simple.
cat > "$STUB/owe" <<'EOF'
#!/usr/bin/env bash
exit 1
EOF
chmod +x "$STUB/owe"
cat > "$STUB/hyprctl" <<'EOF'
#!/usr/bin/env bash
if [[ ${1:-} == -j ]]; then
  printf '{"bool":false}\n'
  exit 0
fi
exit 0
EOF
chmod +x "$STUB/hyprctl"

cat > "$STUB/hexciri-theme-set-templates" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-set-templates\n' >&9
flock -u 9
exec "$STUB_FORK_OUT/bin/hexciri-theme-set-templates" "$@"
EOF
chmod +x "$STUB/hexciri-theme-set-templates"

cat > "$STUB/hexciri-theme-set-layout" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-set-layout\n' >&9
flock -u 9
exec "$STUB_FORK_OUT/bin/hexciri-theme-set-layout" "$@"
EOF
chmod +x "$STUB/hexciri-theme-set-layout"

cat > "$STUB/hexciri-theme-applied-state" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-applied-state %s\n' "$*" >&9
flock -u 9
exec bash "$STUB_V2_DIR/hexciri-theme-applied-state" "$@"
EOF
chmod +x "$STUB/hexciri-theme-applied-state"

export PATH="$STUB:$FORK_OUT/bin:$PATH"

fail() {
  echo "FAIL: $*" >&2
  echo "--- calls ---" >&2
  cut -c1-160 "$STUB_LOG" >&2
  exit 1
}

# --- theme.toml fixture: dark/light, hyprland layout, terminal, shell.menu ----
THEME_DIR="$HOME/.config/hexciri/themes/toml-test"
mkdir -p "$THEME_DIR/backgrounds/dark" "$THEME_DIR/backgrounds/light"
printf 'DARK_BG\n' > "$THEME_DIR/backgrounds/dark/bg.png"
printf 'LIGHT_BG\n' > "$THEME_DIR/backgrounds/light/bg.png"
printf 'LIGHT_BG2\n' > "$THEME_DIR/backgrounds/light/bg2.png"
cat > "$THEME_DIR/theme.toml" <<'TOML'
[theme]
name = "Toml Test"
mode = "dark"

[hyprland]
layout = "floating"
gaps_in = 5
gaps_out = 12
rounding = 12
rounding_power = 2

[terminal]
opacity = 0.9
blur = true

[shell.menu]
background = "background"
selected_background = "accent magenta 0deg"
shadow_alpha = 0.5

[cursors]
name = "Tint"

[dark.colors]
background = "#1a1b26"
foreground = "#c0caf5"
accent = "#7aa2f7"
red = "#f7768e"
green = "#9ece6a"
yellow = "#e0af68"
blue = "#7aa2f7"
magenta = "#bb9af7"
cyan = "#7dcfff"

[light.colors]
background = "#e1e2e7"
foreground = "#3760bf"
accent = "#2e7de9"
red = "#f52a65"
green = "#587539"
yellow = "#8c6c3e"
blue = "#2e7de9"
magenta = "#9854f1"
cyan = "#007197"
TOML

STATE_CURRENT="$HOME/.local/state/hexciri/current"

# --- 1. apply the theme.toml theme end-to-end -------------------------------
: > "$STUB_LOG"
if ! "$FORK_OUT/bin/hexciri-theme-set" toml-test >"$TMP/apply.out" 2>"$TMP/apply.err"; then
  cat "$TMP/apply.out" "$TMP/apply.err" >&2
  fail "theme.toml theme apply failed"
fi
[ -f "$STATE_CURRENT/theme/theme.toml" ] || fail "theme.toml not staged"
[ -f "$STATE_CURRENT/theme/colors.toml" ] || fail "unpacked colors.toml missing"
grep -Fxq 'mode = "dark"' "$STATE_CURRENT/theme/colors.toml" || fail "dark mode not written to colors.toml"
grep -Fxq 'background = "#1a1b26"' "$STATE_CURRENT/theme/colors.toml" || fail "dark background not unpacked"
[ "$(cat "$STATE_CURRENT/theme/unpacked/layout" 2>/dev/null)" = "floating" ] || fail "unpacked layout missing"
[ "$(cat "$STATE_CURRENT/theme/unpacked/cursors" 2>/dev/null)" = "Tint" ] || fail "unpacked theme cursors missing"
grep -Fxq 'background_opacity 0.9' "$STATE_CURRENT/theme/unpacked/settings/kitty.conf" || fail "terminal opacity not unpacked"
grep -Fq 'background_blur 20' "$STATE_CURRENT/theme/unpacked/settings/kitty.conf" || fail "terminal blur not unpacked"
grep -Fq 'background_opacity 0.9' "$STATE_CURRENT/theme/kitty.conf" || fail "theme.toml terminal setting did not reach the generated kitty.conf"
grep -Fq 'rounding' "$STATE_CURRENT/theme/hyprland.lua" || fail "theme.toml hyprland settings did not reach generated hyprland.lua"
grep -Fq 'selected-background' "$STATE_CURRENT/theme/shell.toml" || fail "theme.toml shell.menu setting did not reach shell.toml"
grep -Fq '0deg' "$STATE_CURRENT/theme/shell.toml" || fail "theme.toml shell gradient missing"

# Pipeline calls: unpack (via goal checks above), real templates, real layout.
grep -Fxq 'hexciri-theme-set-templates' "$STUB_LOG" || fail "templates not called"
grep -Fxq 'hexciri-theme-set-layout' "$STUB_LOG" || fail "layout command not called"
grep -Fxq 'hexciri-theme-set-cursors' "$STUB_LOG" || fail "cursors command not called"
grep -Fxq 'hexciri-hyprland-workspace-layout-default floating --quiet' "$STUB_LOG" || fail "theme layout not applied"
[ "$(cat "$HOME/.local/state/hexciri/theme-layout/applied" 2>/dev/null)" = "floating" ] || fail "layout state not recorded"

# Extracted Hexciri hooks still run for a theme.toml theme.
grep -Fxq 'hexciri-hook theme-set toml-test' "$STUB_LOG" || fail "Hexciri theme-set hook not called"
grep -Fxq 'hexciri-theme-applied-state write toml-test' "$STUB_LOG" || fail "applied-state hook not called"
grep -Fxq 'hexciri-icons-sync' "$STUB_LOG" || fail "icons-sync hook not called"
grep -Fxq 'hexciri-restart-shell' "$STUB_LOG" || fail "restart-shell hook not called"
[ -f "$STATE_CURRENT/theme.applied-state" ] || fail "applied-state file missing"

# theme-color resolves the theme.toml palette directly (color fallback path).
[ "$("$FORK_OUT/bin/hexciri-theme-color" --file "$STATE_CURRENT/theme/theme.toml" mode)" = "dark" ] || fail "theme-color theme.toml mode wrong"
_theme_colors="$("$FORK_OUT/bin/hexciri-theme-color" --file "$STATE_CURRENT/theme/theme.toml" --all 2>&1)"
grep -Fq $'background\t#1a1b26' <<< "$_theme_colors" || fail "theme-color theme.toml background wrong: $(head -4 <<< "$_theme_colors" | tr '\n' '|')"
unset _theme_colors

# Background chosen for dark: only dark/bg.png -> bg.png.
[ -L "$STATE_CURRENT/background" ] || fail "background link missing"
[ "$(basename "$(readlink "$STATE_CURRENT/background")")" = "bg.png" ] || fail "initial background is not bg.png"

# --- 2. theme-mode light/dark + KEEP_BACKGROUND -----------------------------
: > "$STUB_LOG"
if ! "$FORK_OUT/bin/hexciri-theme-mode" light >"$TMP/mode-light.out" 2>"$TMP/mode-light.err"; then
  cat "$TMP/mode-light.out" "$TMP/mode-light.err" >&2
  fail "theme-mode light failed"
fi
[ "$(cat "$HOME/.local/state/hexciri/theme-mode" 2>/dev/null)" = "light" ] || fail "theme-mode choice not stored"
[ "$("$FORK_OUT/bin/hexciri-theme-color" mode)" = "light" ] || fail "mode after light switch is not light"
grep -Fxq 'mode = "light"' "$STATE_CURRENT/theme/colors.toml" || fail "light colors not applied"
grep -Fxq 'background = "#e1e2e7"' "$STATE_CURRENT/theme/colors.toml" || fail "light background not applied"
grep -Fxq 'hexciri-hook theme-set toml-test' "$STUB_LOG" || fail "Hexciri hook not called on mode switch"
# KEEP_BACKGROUND: light has bg.png and bg2.png; a mode switch must keep bg.png.
[ "$(basename "$(readlink "$STATE_CURRENT/background")")" = "bg.png" ] || fail "mode switch cycled the background instead of keeping it"

: > "$STUB_LOG"
if ! "$FORK_OUT/bin/hexciri-theme-mode" toggle >"$TMP/mode-toggle.out" 2>"$TMP/mode-toggle.err"; then
  cat "$TMP/mode-toggle.out" "$TMP/mode-toggle.err" >&2
  fail "theme-mode toggle failed"
fi
[ "$("$FORK_OUT/bin/hexciri-theme-color" mode)" = "dark" ] || fail "mode after toggle is not dark"
grep -Fxq 'background = "#1a1b26"' "$STATE_CURRENT/theme/colors.toml" || fail "dark background not restored"
[ "$(basename "$(readlink "$STATE_CURRENT/background")")" = "bg.png" ] || fail "toggle cycled the background instead of keeping it"

# --- 3. git-clone theme.toml is unpacked with --untrusted ------------------
REPO_THEME="$HOME/.config/hexciri/themes/repo-toml"
mkdir -p "$REPO_THEME/.git"
cat > "$REPO_THEME/theme.toml" <<'TOML'
[theme]
name = "Repo Toml"
mode = "dark"

[neovim]
plugin = "example/repo-plugin"
colorscheme = "repo"

[colors]
background = "#102030"
foreground = "#a0b0c0"
accent = "#7aa2f7"
red = "#f7768e"
green = "#9ece6a"
yellow = "#e0af68"
blue = "#7aa2f7"
magenta = "#bb9af7"
cyan = "#7dcfff"
TOML
: > "$STUB_LOG"
if ! "$FORK_OUT/bin/hexciri-theme-set" repo-toml >"$TMP/repo.out" 2>"$TMP/repo.err"; then
  cat "$TMP/repo.out" "$TMP/repo.err" >&2
  fail "git-clone theme.toml apply failed"
fi
[ -f "$STATE_CURRENT/theme/colors.toml" ] || fail "git-clone theme.toml colors.toml missing"
grep -Fxq 'background = "#102030"' "$STATE_CURRENT/theme/colors.toml" || fail "git-clone theme.toml background missing"
grep -Fq '[neovim]' "$TMP/repo.err" || fail "git-clone theme.toml did not report ignored [neovim]"
! grep -Fq 'example/repo-plugin' "$STATE_CURRENT/theme/neovim.lua" || fail "git-clone theme.toml installed an untrusted neovim plugin"

echo "theme.toml end-to-end test passed: unpack/templates/layout/color/mode + hooks"
