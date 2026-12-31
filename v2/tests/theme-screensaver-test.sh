#!/usr/bin/env bash
# Theme fonts/icons/screensaver checks for #24990 (+ #25197 template/font-set).
# Usage: theme-screensaver-test.sh <FORK_OUT>
set -euo pipefail

FORK_OUT="${1:?usage: theme-screensaver-test.sh <FORK_OUT>}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
ROOT="$FORK_OUT"
fail() { echo "FAIL: $*" >&2; exit 1; }
need_file() { [ -f "$ROOT/$1" ] || fail "missing $1"; }

for f in \
  bin/hexciri-launch-screensaver bin/hexciri-branding-file bin/hexciri-screensaver-current \
  bin/hexciri-screensaver-install bin/hexciri-screensaver-list bin/hexciri-screensaver-run \
  bin/hexciri-screensaver-set default/screensaver.qml default/screensavers.qml \
  default/themed/shell.toml.tpl; do
  need_file "$f"
done
for f in bin/hexciri-launch-screensaver bin/hexciri-branding-file bin/hexciri-screensaver-current \
  bin/hexciri-screensaver-install bin/hexciri-screensaver-list bin/hexciri-screensaver-run \
  bin/hexciri-screensaver-set; do
  [ -x "$ROOT/$f" ] || fail "$f is not executable"
  bash -n "$ROOT/$f" || fail "$f: bash -n failed"
done
grep -Fq 'exec /usr/lib/hexciri-screensaver/hexciri-screensaver "$@"' "$ROOT/bin/hexciri-launch-screensaver" || fail "launcher lost native exec line"
grep -Fq 'current/theme/screensaver' "$ROOT/bin/hexciri-launch-screensaver" || fail "launcher theme screensaver check missing"
grep -Fq 'HEXCIRI_SCREENSAVER_SETTINGS' "$ROOT/default/screensaver.qml" || fail "theme screensaver settings env missing"
grep -Fq 'HEXCIRI_SCREENSAVER_PALETTE' "$ROOT/default/screensavers.qml" || fail "screensavers palette env missing"
grep -Fq 'org.hexciri.screensaver' "$ROOT/default/screensavers.qml" || fail "screensavers namespace missing"
grep -Fq 'name_theme_fonts' "$ROOT/bin/hexciri-theme-set" || fail "theme-set font naming missing"
grep -Fq '[[ -d $THEME/icons ]]' "$ROOT/bin/hexciri-theme-set-icons" || fail "theme-set-icons theme override missing"
grep -Fq 'icons.themed' "$ROOT/bin/hexciri-icons-set" || fail "icons-set themed notice missing"
grep -Fq 'theme_fonts=~/.local/state/hexciri/current/theme/unpacked/fontconfig.conf' "$ROOT/bin/hexciri-font-set" || fail "font-set theme cleanup missing"
grep -Fq 'iconFontFamily' "$ROOT/shell/Ui/BarIconButton.qml" "$ROOT/shell/Ui/WidgetButton.qml" || fail "icon font family UI wiring missing"
grep -Fq 'Math.abs(root.paintedScale - 1) > 0.01' "$ROOT/shell/Ui/OpticalGlyph.qml" || fail "OpticalGlyph exact-size render rule missing"
grep -Fq '# icon-file        = "icons.ttf"' "$ROOT/default/themed/shell.toml.tpl" || fail "template icon-file comment missing"
grep -Fq '# family = "Chicago"' "$ROOT/default/themed/shell.toml.tpl" || fail "template font family comment missing"
grep -Fq '[dock]' "$ROOT/default/themed/shell.toml.tpl" || fail "template dock section missing"
grep -Fq 'background-texture = "stripes(#ffffff #eeeeee 2)"' "$ROOT/default/themed/shell.toml.tpl" || fail "template texture comment missing"
if grep -rn 'omarchy\|Omarchy' "$ROOT/default/screensaver.qml" "$ROOT/default/screensavers.qml" "$ROOT/bin/hexciri-screensaver-run" "$ROOT/bin/hexciri-screensaver-set" "$ROOT/bin/hexciri-screensaver-list" 2>/dev/null | grep -v ':.*# omarchy:' | grep -q .; then
  fail "omarchy reference leaked into screensaver files"
fi
python3 - "$ROOT" <<'PY' || fail "cli i18n/JSON checks failed"
import json, sys
root = sys.argv[1]
with open(root + "/default/i18n/en/cli.json", encoding="utf-8") as f:
    cli = json.load(f)
for k in ("icons.themed", "icons.themedBody", "screensaver.themed", "screensaver.themedBody", "screensaver.repoPlaceholder"):
    assert k in cli, k
with open(root + "/shell/plugins/bar/widgets/MenuBar.manifest.json", encoding="utf-8") as f:
    m = json.load(f)
assert m["id"] == "hexciri.menu-bar" and m["entryPoints"]["barWidget"] == "MenuBar.qml"
print("cli i18n + MenuBar manifest checked")
PY
for q in "$ROOT/default/screensaver.qml" "$ROOT/default/screensavers.qml" \
  "$ROOT/shell/plugins/bar/widgets/MenuBar.qml" "$ROOT/shell/plugins/bar/widgets/OpenWindows.qml" \
  "$ROOT/shell/Commons/MinimizedWindows.qml"; do
  o=$(tr -cd '{' < "$q" | wc -c); c=$(tr -cd '}' < "$q" | wc -c)
  [ "$o" = "$c" ] || fail "unbalanced braces in $q ($o open, $c close)"
done

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
# --- branding-file precedence ---
mkdir -p "$tmp/hexpath" "$tmp/home/.config/hexciri/branding" "$tmp/home/.local/state/hexciri/current/theme/unpacked"
printf 'logo\n' > "$tmp/hexpath/logo.txt"
printf 'icon\n' > "$tmp/hexpath/icon.txt"
run_brand() {
  HOME="$tmp/home" HEXCIRI_PATH="$tmp/hexpath" "$ROOT/bin/hexciri-branding-file" "$1"
}
[ "$(run_brand screensaver)" = "$tmp/hexpath/logo.txt" ] || fail "branding default should be logo.txt"
printf 'themed\n' > "$tmp/home/.local/state/hexciri/current/theme/unpacked/screensaver.txt"
[ "$(run_brand screensaver)" = "$tmp/home/.local/state/hexciri/current/theme/unpacked/screensaver.txt" ] || fail "branding theme should override default"
printf 'own\n' > "$tmp/home/.config/hexciri/branding/screensaver.txt"
[ "$(run_brand screensaver)" = "$tmp/home/.config/hexciri/branding/screensaver.txt" ] || fail "branding own should override theme"

# --- screensaver-list with shipped + installed folders ---
mkdir -p "$tmp/hexpath/default/screensavers/foo" "$tmp/home/.config/hexciri/screensavers/bar"
touch "$tmp/hexpath/default/screensavers/foo/Screensaver.qml" "$tmp/home/.config/hexciri/screensavers/bar/Screensaver.qml"
listed=$(HOME="$tmp/home" HEXCIRI_PATH="$tmp/hexpath" "$ROOT/bin/hexciri-screensaver-list")
[ "$listed" = $'terminal-effects\nbar\nfoo' ] || fail "screensaver-list unexpected: $listed"

# --- name_theme_fonts function from hexciri-theme-set ---
func=$(sed -n '/^name_theme_fonts() {/,/^}$/p' "$ROOT/bin/hexciri-theme-set")
[ -n "$func" ] || fail "could not extract name_theme_fonts"
eval "$func"
theme="$tmp/staged-theme"
mkdir -p "$theme/fonts" "$theme/unpacked"
printf 'font-bytes' > "$theme/fonts/A.ttf"
printf 'shell-before\n' > "$tmp/external-shell.toml"
ln -s "$tmp/external-shell.toml" "$theme/shell.toml"
printf '<dir>~/.local/state/hexciri/current/theme/fonts</dir>\n' > "$theme/unpacked/fontconfig.conf"
name_theme_fonts "$theme" || fail "name_theme_fonts failed"
folder=$(basename "$theme"/fonts-*)
[[ $folder =~ ^fonts-[0-9a-f]{12}$ ]] || fail "fonts folder not content-hashed: $folder"
[ ! -e "$theme/fonts" ] || fail "old fonts folder left behind"
[ "$(cat "$tmp/external-shell.toml")" = "shell-before" ] || fail "name_theme_fonts wrote through the shell.toml symlink"
[ -f "$theme/shell.toml" ] && [ ! -L "$theme/shell.toml" ] || fail "staged shell.toml should be a regular replaced file"
grep -Fq 'folder = "'"$folder"'"' "$theme/shell.toml" || fail "shell.toml missing [fonts] folder"
grep -Fq "/theme/$folder" "$theme/unpacked/fontconfig.conf" || fail "fontconfig.conf not repointed to hashed folder"

# --- icons-set propagates draw failure and reports theme icons ---
mkdir -p "$tmp/istub" "$tmp/ihome/.local/state/hexciri/current/theme/icons"
cat > "$tmp/istub/hexciri-theme-set-icons" <<'SH'
#!/bin/bash
exit "${FAKE_DRAW_RC:-0}"
SH
cat > "$tmp/istub/hexciri-icons-sync" <<'SH'
#!/bin/bash
exit 0
SH
cat > "$tmp/istub/hexciri-notification-send" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >> "$NOTIFY_LOG"
SH
cat > "$tmp/istub/hexciri-i18n" <<'SH'
#!/bin/bash
printf 'T(%s)' "$1"
SH
chmod +x "$tmp/istub/"*
if HOME="$tmp/ihome" HEXCIRI_PATH="$ROOT" PATH="$tmp/istub:$ROOT/bin:$PATH" FAKE_DRAW_RC=1 \
  "$ROOT/bin/hexciri-icons-set" Original >/dev/null 2>&1; then
  fail "icons-set accepted a failed icon draw"
fi
: > "$tmp/notify.log"
HOME="$tmp/ihome" HEXCIRI_PATH="$ROOT" PATH="$tmp/istub:$ROOT/bin:$PATH" NOTIFY_LOG="$tmp/notify.log" \
  "$ROOT/bin/hexciri-icons-set" Original >/dev/null || fail "icons-set failed on success path"
grep -Fq 'T(icons.themed)' "$tmp/notify.log" || fail "icons-set did not notify themed icons"

# --- theme screensaver validation before compilation ---
rm -rf "$tmp/ihome/.local/state/hexciri/current/theme/screensaver"
mkdir -p "$tmp/ihome/.local/state/hexciri/current/theme/screensaver" "$tmp/runtime"
XDG_RUNTIME_DIR="$tmp/runtime" HOME="$tmp/ihome" HEXCIRI_PATH="$ROOT" \
  "$ROOT/bin/hexciri-screensaver-run" theme >/dev/null 2>&1 && fail "empty theme screensaver should fail"
printf '// %s include\n' 'x' > "$tmp/ihome/.local/state/hexciri/current/theme/screensaver/screensaver.frag"
err=$(XDG_RUNTIME_DIR="$tmp/runtime" HOME="$tmp/ihome" HEXCIRI_PATH="$ROOT" \
  "$ROOT/bin/hexciri-screensaver-run" theme 2>&1 >/dev/null || true)
printf '%s' "$err" | grep -q "word include" || fail "theme shader include was not refused: $err"

# --- font-set drops the theme's terminal rules but keeps titlebar rules ---
mkdir -p "$tmp/fstub" "$tmp/fhome/.config/hexciri" "$tmp/fhome/.local/state/hexciri/current/theme/unpacked"
cat > "$tmp/fstub/fc-list" <<'SH'
#!/bin/bash
echo "TestMono:style=Regular"
SH
cat > "$tmp/fstub/hexciri-restart-shell" <<'SH'
#!/bin/bash
exit 0
SH
cat > "$tmp/fstub/hexciri-cmd-present" <<'SH'
#!/bin/bash
exit 1
SH
cat > "$tmp/fstub/hexciri-hook" <<'SH'
#!/bin/bash
exit 0
SH
chmod +x "$tmp/fstub/"*
fonts="$tmp/fhome/.local/state/hexciri/current/theme/unpacked/fontconfig.conf"
cat > "$fonts" <<'XML'
<fontconfig>
  <match target="pattern"><test name="prgname"><string>foot</string></test><edit name="family"><string>Hexciri theme A</string></edit></match>
  <match target="pattern"><test name="prgname"><string>Hyprland</string></test><test name="family"><string>A</string></test><edit name="family"><string>Hexciri theme A</string></edit></match>
</fontconfig>
XML
HOME="$tmp/fhome" HEXCIRI_PATH="$ROOT" PATH="$tmp/fstub:$ROOT/bin:$PATH" \
  "$ROOT/bin/hexciri-font-set" TestMono >/dev/null || fail "font-set failed"
grep -Fq 'prgname"><string>Hyprland<' "$fonts" || fail "font-set dropped titlebar font rule"
if grep -Fq 'prgname"><string>foot<' "$fonts"; then fail "font-set left terminal font rule"; fi
cat > "$fonts" <<'XML'
<fontconfig>
  <match target="pattern"><test name="prgname"><string>foot</string></test></match>
</fontconfig>
XML
HOME="$tmp/fhome" HEXCIRI_PATH="$ROOT" PATH="$tmp/fstub:$ROOT/bin:$PATH" \
  "$ROOT/bin/hexciri-font-set" TestMono >/dev/null || fail "font-set second run failed"
[ ! -e "$fonts" ] || fail "font-set should remove theme fontconfig with no titlebar rule"

echo "theme screensaver/fonts/icons checks passed"
