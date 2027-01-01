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

# 6. Built-in Tint families render in theme colors, follow a theme switch,
#    and can be named by theme.toml [cursors] without changing the user pick.
HOME3="$TMP/tint"
STATE3="$HOME3/.local/state/hexciri/current"
mkdir -p "$STATE3/theme/unpacked"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$STATE3/theme/colors.toml"
run_cursor_env "$HOME3" hexciri-cursors list | grep -Fxq 'Tint' || fail "Tint family not listed"
run_cursor_env "$HOME3" hexciri-cursors list | grep -Fxq 'Tint Arc' || fail "Tint Arc family not listed"
run_cursor_env "$HOME3" hexciri-cursors list | grep -Fxq 'Tint Tail' || fail "Tint Tail family not listed"
run_cursor_env "$HOME3" hexciri-cursors set Kite
kite3="$(<"$STATE3/cursors.theme")"
printf 'Tint\n' >"$STATE3/theme/unpacked/cursors"
run_cursor_env "$HOME3" hexciri-theme-set-cursors
named3="$(<"$STATE3/cursors.theme")"
[[ $named3 != "$kite3" && "$(run_cursor_env "$HOME3" hexciri-cursors current --id)" == "kite" ]] || fail "theme.toml Tint name did not show while keeping Kite pick"
icons3="$HOME3/.local/share/icons"
tint_names=$(find "$icons3/$named3/cursors" -mindepth 1 -maxdepth 1 | wc -l)
[[ $tint_names -eq 147 ]] || fail "Tint cursor theme has $tint_names names, want 147"
[[ -s "$icons3/$named3/cursors/default" && -s "$icons3/$named3/cursors/up-arrow" && -L "$icons3/$named3/cursors/up_arrow" ]] || fail "Tint shapes/aliases missing"
[[ "$(readlink "$icons3/$named3/cursors/up_arrow")" == "up-arrow" ]] || fail "Tint up_arrow alias wrong"
cp "$FORK_OUT/themes/rose-pine/colors.toml" "$STATE3/theme/colors.toml"
run_cursor_env "$HOME3" hexciri-theme-set-cursors
named_rose="$(<"$STATE3/cursors.theme")"
[[ $named_rose != "$named3" ]] || fail "theme.toml Tint cursor did not recolor on theme switch"
! cmp -s "$icons3/$named3/cursors/default" "$icons3/$named_rose/cursors/default" || fail "Tint cursor pixels did not change on theme switch"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$STATE3/theme/colors.toml"
rm -rf "$STATE3/theme/unpacked"
run_cursor_env "$HOME3" hexciri-theme-set-cursors
[[ "$(<"$STATE3/cursors.theme")" == "$kite3" ]] || fail "removing theme.toml cursor name did not restore user pick"
run_cursor_env "$HOME3" hexciri-cursors set Tint
tint_tokyo="$(<"$STATE3/cursors.theme")"
[[ "$(<"$STATE3/cursors.name")" == "tint" && $tint_tokyo != "$kite3" ]] || fail "Tint pick not saved"
cp "$FORK_OUT/themes/rose-pine/colors.toml" "$STATE3/theme/colors.toml"
run_cursor_env "$HOME3" hexciri-theme-set-cursors
tint_rose="$(<"$STATE3/cursors.theme")"
[[ $tint_rose != "$tint_tokyo" ]] || fail "Tint pick did not recolor on theme switch"
! cmp -s "$icons3/$tint_tokyo/cursors/default" "$icons3/$tint_rose/cursors/default" || fail "Tint pick pixels did not change on theme switch"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$STATE3/theme/colors.toml"
run_cursor_env "$HOME3" hexciri-cursors set Tint
[[ "$(<"$STATE3/cursors.theme")" == "$tint_tokyo" ]] || fail "Tint Tokyo Night cache not reused"
run_cursor_env "$HOME3" hexciri-cursors set "Tint Arc"
arc3="$(<"$STATE3/cursors.theme")"
[[ "$(<"$STATE3/cursors.name")" == "tint-arc" && $arc3 != "$tint_tokyo" ]] || fail "Tint Arc pick failed"
run_cursor_env "$HOME3" hexciri-cursors set "Tint Tail"
tail3="$(<"$STATE3/cursors.theme")"
[[ "$(<"$STATE3/cursors.name")" == "tint-tail" && $tail3 != "$arc3" && $tail3 != "$tint_tokyo" ]] || fail "Tint Tail pick failed"
# 7. Appearance > Cursor menu provider: curated rows plus the current custom
#    cursor, set through hexciri-cursors without touching the custom theme.
node - "$FORK_OUT" <<'JS' || fail "Appearance > Cursor menu provider missing from menu jsonc"
const assert = require('node:assert/strict')
const fs = require('node:fs')
const path = require('node:path')
const root = process.argv[2]
const model = require(path.join(root, 'shell/plugins/menu/MenuModel.js'))
const raw = fs.readFileSync(path.join(root, 'default/hexciri/hexciri-menu.jsonc'), 'utf8')
const rows = model.parseMenuJsonc(raw)
const entry = rows.find(row => row.id === 'appearance.cursor')
assert(entry && entry.kind === 'menu' && entry.providerSpec, 'appearance.cursor provider entry missing')
assert.equal(entry.label, 'Cursor')
assert.equal(entry.providerSpec.command, 'hexciri-cursors menu')
assert.equal(entry.providerSpec.action, 'hexciri-cursors set')
assert.equal(entry.providerSpec.volatile, true)
JS
menu_out="$(run_cursor_env "$HOME2" hexciri-cursors menu)"
[[ $(printf '%s\n' "$menu_out" | wc -l) -eq 5 ]] || fail "custom cursor menu should list four curated rows plus current"
for _line in \
  $'Kite\tkite\tFuture-dark-cursors' \
  $'Tint\ttint\tFuture-dark-cursors' \
  $'Tint Arc\ttint-arc\tFuture-dark-cursors' \
  $'Tint Tail\ttint-tail\tFuture-dark-cursors' \
  $'Current: Future Dark Cursors\tFuture-dark-cursors\tFuture-dark-cursors'; do
  printf '%s\n' "$menu_out" | grep -Fxq "$_line" || fail "menu row missing: $_line"
done
unset _line
run_cursor_env "$HOME2" hexciri-cursors set tint
[[ "$(<"$HOME2/.local/state/hexciri/current/cursors.name")" == "tint" ]] || fail "menu action did not set tint"
[[ -f "$HOME2/.icons/Future-dark-cursors/index.theme" && -s "$HOME2/.icons/Future-dark-cursors/cursors/default" ]] || fail "custom cursor was not preserved after menu set"
run_cursor_env "$HOME2" hexciri-cursors list | grep -Fqx 'Future Dark Cursors' || fail "custom cursor left the cursor list"
run_cursor_env "$HOME2" hexciri-cursors set Future-dark-cursors
[[ "$(<"$HOME2/.local/state/hexciri/current/cursors.name")" == "Future-dark-cursors" ]] || fail "custom cursor could not be reselected"
menu_kite_out="$(run_cursor_env "$HOME3" hexciri-cursors menu)"
[[ $(printf '%s\n' "$menu_kite_out" | wc -l) -eq 4 ]] || fail "curated cursor should have four menu rows"
printf '%s\n' "$menu_kite_out" | grep -Fxq $'Tint Tail\ttint-tail\ttint-tail' || fail "curated current row not marked"
pass "Appearance > Cursor lists curated cursors and current custom cursor"

# Live cursor handoff: without headless mode, a theme switch re-applies the
# recolored Tint theme to Hyprland and GSettings through the desktop helpers.
mkdir -p "$TMP/livebin"
for _cmd in hyprctl gsettings dbus-update-activation-environment xrdb flatpak; do
  cat >"$TMP/livebin/$_cmd" <<EOF
#!/bin/sh
printf '%s %s\n' "$_cmd" "\$*" >>"$TMP/live.log"
EOF
  chmod +x "$TMP/livebin/$_cmd"
done
unset _cmd
run_live_cursor_env() {
  env HOME="$HOME3" \
    XDG_DATA_HOME="$HOME3/.local/share" \
    XDG_CONFIG_HOME="$HOME3/.config" \
    XDG_CACHE_HOME="$HOME3/.cache" \
    XDG_STATE_HOME="$HOME3/.local/state" \
    HEXCIRI_PATH="$FORK_OUT" \
    HYPRLAND_INSTANCE_SIGNATURE=test \
    DBUS_SESSION_BUS_ADDRESS=unix:path="$TMP/fake-bus" \
    DISPLAY=:0 \
    PATH="$TMP/livebin:$FORK_OUT/bin:/usr/bin:/bin" \
    "$@"
}
run_cursor_env "$HOME3" hexciri-cursors set Tint
cp "$FORK_OUT/themes/rose-pine/colors.toml" "$STATE3/theme/colors.toml"
: >"$TMP/live.log"
run_live_cursor_env hexciri-theme-set-cursors
[[ "$(<"$STATE3/cursors.theme")" == "$tint_rose" ]] || fail "live theme switch did not select recolored Tint theme"
grep -Fq "hyprctl setcursor $tint_rose 24" "$TMP/live.log" || fail "live Hyprland cursor handoff missing recolored Tint"
grep -Fq "gsettings set org.gnome.desktop.interface cursor-theme $tint_rose" "$TMP/live.log" || fail "live GSettings cursor handoff missing recolored Tint"
grep -Fq "dbus-update-activation-environment --systemd" "$TMP/live.log" || fail "live activation environment not updated"
pass "built-in Tint families match theme colors, theme.toml [cursors] names, and live switch handoff"

echo "theme-cursor test passed"
