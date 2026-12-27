#!/usr/bin/env bash
# Focused test for the cursor feature port (unit 232).
#
# Usage: theme-cursor-test.sh <FORK_OUT>
#
# Runs the real hexciri-cursors / hexciri-theme-set-cursors in an isolated
# HOME (headless, no live cursor/DBus touched):
#   - no pick leaves the desktop alone
#   - a built-in set renders into XDG_DATA_HOME/icons, recolors per palette,
#     and reuses the cached render when returning to a palette
#   - a theme's own cursors/ stand in for the pick without changing the pick
#   - a theme naming a set in unpacked/cursors shows it; missing/broken
#     cursors fall back to the user's pick
#   - a lone legacy cursor theme in ~/.icons is adopted on first run and
#     survives palette changes
set -euo pipefail

FORK_OUT="${1:?usage: theme-cursor-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
for _f in bin/hexciri-cursors bin/hexciri-theme-set-cursors bin/hexciri-theme-color \
  default/cursors/render.py themes/tokyo-night/colors.toml themes/rose-pine/colors.toml; do
  [ -e "$FORK_OUT/$_f" ] || { echo "test: missing $FORK_OUT/$_f" >&2; exit 1; }
done
python3 -c 'import cairo, gi; gi.require_version("Rsvg", "2.0"); from gi.repository import Rsvg' 2>/dev/null ||
  { echo "test: python-cairo + python-gobject Rsvg required" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP" 2>/dev/null || true' EXIT

fail() {
  echo "FAIL: $*" >&2
  exit 1
}
pass() { echo "ok: $*"; }

run_cursor_env() {
  local home="$1"
  shift
  env HOME="$home" \
    XDG_DATA_HOME="$home/.local/share" \
    XDG_CONFIG_HOME="$home/.config" \
    XDG_CACHE_HOME="$home/.cache" \
    XDG_STATE_HOME="$home/.local/state" \
    HEXCIRI_PATH="$FORK_OUT" \
    HEXCIRI_THEME_HEADLESS=1 \
    PATH="$TMP/bin:$FORK_OUT/bin:/usr/bin:/bin" \
    "$@"
}

mkdir -p "$TMP/bin"
# Keep the test headless and silent if a theme's own cursor triggers a
# notification while picking a set under it.
cat > "$TMP/bin/hexciri-notification-send" <<'EOF'
#!/usr/bin/env bash
exit 0
EOF
chmod +x "$TMP/bin/hexciri-notification-send"

HOME1="$TMP/home"
STATE="$HOME1/.local/state/hexciri/current"
STOCK="$FORK_OUT/default/cursors/sets"
mkdir -p "$STATE/theme"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$STATE/theme/colors.toml"

# 1. No pick yet: theme-set-cursors leaves the desktop alone.
run_cursor_env "$HOME1" hexciri-theme-set-cursors
[[ ! -e "$STATE/cursors.theme" && ! -e "$STATE/cursors.name" ]] || fail "no pick should leave the desktop alone"
[[ "$(run_cursor_env "$HOME1" hexciri-cursors current --id)" == "adwaita" ]] || fail "default current id should be adwaita"
pass "no pick leaves the desktop alone"

# 2. A built-in set renders in theme colors and survives recoloring.
run_cursor_env "$HOME1" hexciri-cursors set Kite
[[ "$(cat "$STATE/cursors.name")" == "kite" ]] || fail "choice not kite"
first="$(<"$STATE/cursors.theme")"
[[ $first =~ ^Hexciri-[0-9a-f]{20}$ ]] || fail "active cursor name is not a Hexciri render: $first"
icons="$HOME1/.local/share/icons"
[[ -s "$icons/$first/cursors/default" && -s "$icons/$first/cursors/left_ptr" ]] || fail "rendered cursor theme missing shapes"
[[ "$(head -c 4 "$icons/$first/cursors/default" 2>/dev/null)" == "Xcur" ]] || fail "rendered default is not Xcursor data"
[[ "$(run_cursor_env "$HOME1" hexciri-cursors current --id)" == "kite" ]] || fail "current id should be kite"

cp "$FORK_OUT/themes/rose-pine/colors.toml" "$STATE/theme/colors.toml"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
second="$(<"$STATE/cursors.theme")"
[[ $first != "$second" && $second =~ ^Hexciri- ]] || fail "palette change should recolor the cursor theme"
! cmp -s "$icons/$first/cursors/default" "$icons/$second/cursors/default" || fail "palette change left cursor pixels unchanged"

cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$STATE/theme/colors.toml"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
[[ "$(<"$STATE/cursors.theme")" == "$first" ]] || fail "returning to a palette should reuse its cached render"
pass "a cursor choice survives recoloring and returning to a cached theme"

# 3. A theme's own cursors/ stand in for the pick, which stays.
cp -r "$STOCK/arcade" "$STATE/theme/cursors"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
themed="$(<"$STATE/cursors.theme")"
[[ $themed != "$first" && "$(run_cursor_env "$HOME1" hexciri-cursors current --id)" == "kite" ]] || fail "theme's own cursors should show without changing the pick"
run_cursor_env "$HOME1" hexciri-cursors set monolith
[[ "$(<"$STATE/cursors.theme")" == "$themed" && "$(run_cursor_env "$HOME1" hexciri-cursors current --id)" == "monolith" ]] || fail "a pick under a themed theme should stay for other themes"
echo broken >"$STATE/theme/cursors/cursors.toml"
run_cursor_env "$HOME1" hexciri-theme-set-cursors 2>/dev/null
monolith="$(<"$STATE/cursors.theme")"
[[ $monolith != "$themed" && $monolith =~ ^Hexciri- ]] || fail "broken theme cursors should fall back to the pick"
rm -rf "$STATE/theme/cursors"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
[[ "$(<"$STATE/cursors.theme")" == "$monolith" ]] || fail "pick should stand in after theme cursors are removed"
run_cursor_env "$HOME1" hexciri-cursors set Kite
pass "a theme can bring its own cursors"

# 4. A theme naming a set shows that set; missing/broken names fall back.
run_cursor_env "$HOME1" hexciri-cursors set arcade
arcade="$(<"$STATE/cursors.theme")"
run_cursor_env "$HOME1" hexciri-cursors set Kite
mkdir -p "$STATE/theme/unpacked"
printf 'Arcade\n' >"$STATE/theme/unpacked/cursors"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
[[ "$(<"$STATE/cursors.theme")" == "$arcade" && "$(run_cursor_env "$HOME1" hexciri-cursors current --id)" == "kite" ]] || fail "theme-named cursor set should show without changing the pick"
printf 'Nowhere\n' >"$STATE/theme/unpacked/cursors"
run_cursor_env "$HOME1" hexciri-theme-set-cursors 2>/dev/null
[[ "$(<"$STATE/cursors.theme")" == "$first" ]] || fail "unknown theme-named cursor set should fall back to the pick"
rm -rf "$STATE/theme/unpacked"
run_cursor_env "$HOME1" hexciri-theme-set-cursors
[[ "$(<"$STATE/cursors.theme")" == "$first" ]] || fail "removing the theme-named set should restore the pick render"
pass "a theme can name a cursor set"

# 5. A lone legacy ~/.icons cursor theme is adopted on first run and survives
#    theme changes (this is how existing Hexciri users keep a custom cursor).
HOME2="$TMP/adopt"
mkdir -p "$HOME2/.local/state/hexciri/current/theme" "$HOME2/.icons/Future-dark-cursors/cursors"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$HOME2/.local/state/hexciri/current/theme/colors.toml"
printf '[Icon Theme]\nName=Future-dark Cursors\n' >"$HOME2/.icons/Future-dark-cursors/index.theme"
cp "$icons/$first/cursors/default" "$HOME2/.icons/Future-dark-cursors/cursors/default"
run_cursor_env "$HOME2" hexciri-cursors list | grep -Fqx 'Future Dark Cursors' || fail "legacy ~/.icons theme not listed"
run_cursor_env "$HOME2" hexciri-theme-set-cursors
state2="$HOME2/.local/state/hexciri/current"
[[ "$(cat "$state2/cursors.name")" == "Future-dark-cursors" ]] || fail "lone ~/.icons cursor theme not adopted"
[[ "$(cat "$state2/cursors.theme")" == "Future-dark-cursors" ]] || fail "adopted ~/.icons cursor theme not published"
cp "$FORK_OUT/themes/rose-pine/colors.toml" "$HOME2/.local/state/hexciri/current/theme/colors.toml"
run_cursor_env "$HOME2" hexciri-theme-set-cursors
[[ "$(cat "$state2/cursors.theme")" == "Future-dark-cursors" ]] || fail "adopted cursor theme should survive a palette change"
pass "a lone legacy ~/.icons cursor theme is adopted and survives theme changes"

echo "theme-cursor test passed"
