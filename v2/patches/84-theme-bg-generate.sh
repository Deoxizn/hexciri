#!/usr/bin/env bash
# Hexciri fork patch 84: draw a theme background from its colors when a
# theme has no backgrounds at all (upstream PR #20097, theme-bg-generate
# slice only).
#
# What it does (PR behavior, unchanged in the slice ported): a theme left
# with no backgrounds of its own or the user's gets one drawn from its
# colors: the mark in the theme's accent, centered on its background
# color, as backgrounds/<mark>.png. The fallback call sits in
# hexciri-theme-set right after the colors.toml/alacritty step and runs
# only when find sees no image or video file in either backgrounds dir.
#
# Fork adaptations:
# - Renamed: bin/omarchy-theme-bg-generate -> bin/hexciri-theme-bg-generate,
#   backgrounds/omarchy.png -> backgrounds/hexciri.png, the
#   hexciri-theme-color call, and $HOME/.config/hexciri/backgrounds.
#   The `# omarchy:summary/args/hidden` metadata headers are kept as-is:
#   every other fork bin keeps them (the rename map never touches the
#   "omarchy:" prefix; it is the internal namespace, not a file or CLI).
# - The icon glyph: upstream draws U+E900 with `-font omarchy`, the
#   Omarchy logo from Omarchy's private-use icon font, which v2 never
#   installs. There is no Hexciri-mark glyph in any installed font. The
#   fork's established rebrand for exactly this glyph is the Arch logo
#   U+F303 in JetBrainsMono Nerd Font (install.sh rename map: the U+E900
#   escape and the literal U+E900 bytes both map to U+F303, and
#   fontFamily "omarchy" maps to "JetBrainsMono Nerd Font"), so the
#   generated still draws the Arch logo in the theme accent. If a real
#   Hexciri-mark font ever ships, this one -font/-annotate pair is the
#   only place to point at it.
# - The file is created whole in FORK_OUT/bin/ (it does not exist at the
#   pin): `theme-*` is already in is_allowed_bin, so a future pin bump
#   that ships upstream's script would copy it under the same name.
#
# Skipped from the PR, deliberately (re-triage 2026-11-28): the
# OMARCHY_PACKAGED_THEMES_PATH lookup machinery (the packaged_backgrounds
# copy in theme-set that pulls stills/intros/loops from the
# omarchy-themes-backgrounds package; vendor in-repo is the status quo,
# no separate package), the boot-intro hunk, docs, tests, and all theme
# stills. The fork's theme-set keeps its existing intros/loops loop
# untouched; only the fallback call is added.
#
# Standalone: bash v2/patches/84-theme-bg-generate.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "84-theme-bg-generate.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "84-theme-bg-generate.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. Create bin/hexciri-theme-bg-generate (upstream PR #20097, renamed) ---
step "Creating hexciri-theme-bg-generate (PR #20097)"
install_new_file "bin/hexciri-theme-bg-generate" 755 <<'HEXCIRI_EOF_BG_GENERATE'
#!/bin/bash

# omarchy:summary=Draw a theme background from its colors and the Hexciri mark
# omarchy:args=<theme-dir>
# omarchy:hidden=true

# A theme with no backgrounds of its own, because hexciri-themes-backgrounds
# isn't installed or the theme ships none, still gets one: the Hexciri mark in
# the theme's accent, centered on its background color, as backgrounds/hexciri.png.
# The mark is the Arch logo U+F303 in JetBrainsMono Nerd Font: the fork's
# established rebrand for upstream's U+E900 Omarchy logo (install.sh rename
# map), since no Hexciri-mark glyph exists in any installed font.

theme=${1:?Usage: hexciri-theme-bg-generate <theme-dir>}

background=$(hexciri-theme-color --file "$theme/colors.toml" background 2>/dev/null)
accent=$(hexciri-theme-color --file "$theme/colors.toml" accent 2>/dev/null)
if [[ -z $background || -z $accent ]]; then
  echo "hexciri-theme-bg-generate: $theme/colors.toml names no background and accent" >&2
  exit 1
fi

mkdir -p "$theme/backgrounds"
magick -size 3840x2160 "xc:$background" \
  -font "JetBrainsMono Nerd Font" -pointsize 432 -fill "$accent" -gravity center -annotate +0+0 $'' \
  "$theme/backgrounds/hexciri.png"
HEXCIRI_EOF_BG_GENERATE

# --- 2. Add the fallback call to bin/hexciri-theme-set ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern).
step "Adding the theme-bg-generate fallback call to hexciri-theme-set"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 84 theme-set edit failed"; }
import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the theme-bg-generate fallback" % rel)

# Anchor on the colors.toml/alacritty block + the top-level
# CHOSEN_THEME_BACKGROUND assignment. (The other CHOSEN_THEME_BACKGROUND
# occurrence sits indented inside choose_theme_background(), so the
# unindented anchor below is already unique; the alacritty block pins
# the exact upstream insertion point.)
ANCHOR = ('# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n'
          'if [[ ! -f $NEXT_THEME_PATH/colors.toml && -f $NEXT_THEME_PATH/alacritty.toml ]]; then\n'
          '  hexciri-theme-colors-from-alacritty "$NEXT_THEME_PATH"\n'
          'fi\n'
          '\n'
          'CHOSEN_THEME_BACKGROUND=""\n')
NEW = ('# Generate colors.toml from alacritty.toml if theme is missing colors.toml\n'
       'if [[ ! -f $NEXT_THEME_PATH/colors.toml && -f $NEXT_THEME_PATH/alacritty.toml ]]; then\n'
       '  hexciri-theme-colors-from-alacritty "$NEXT_THEME_PATH"\n'
       'fi\n'
       '\n'
       '# A theme with no backgrounds, its own or the user\'s, gets one drawn from its colors.\n'
       'if [[ -z $(find -L "$NEXT_THEME_PATH/backgrounds" "$HOME/.config/hexciri/backgrounds/$THEME_NAME" -maxdepth 1 -type f \\\n'
       "  \\( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.gif' -o -iname '*.bmp' -o -iname '*.webp' \\\n"
       "     -o -iname '*.mp4' -o -iname '*.m4v' -o -iname '*.mov' -o -iname '*.webm' -o -iname '*.mkv' -o -iname '*.avi' \\) \\\n"
       '  -print -quit 2>/dev/null) ]]; then\n'
       '  hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true\n'
       'fi\n'
       '\n'
       'CHOSEN_THEME_BACKGROUND=""\n')

if NEW in s:
    print("theme-set bg-generate fallback already present, skipping")
else:
    if s.count(ANCHOR) != 1:
        _die('theme-set fallback anchor occurs %d times, want exactly 1' % s.count(ANCHOR))
    s = s.replace(ANCHOR, NEW, 1)
    if s.count('hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true') != 1:
        _die('theme-set fallback call occurs %d times after the edit, want exactly 1' % s.count('hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true'))
    if 'packaged_backgrounds=' in s:
        _die('theme-set gained the packaged-backgrounds machinery, which patch 84 deliberately does not port')
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: theme-bg-generate fallback call added to %s (PR #20097 slice)" % rel)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Validation: new script + patched theme-set must still parse ---
bash -n "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bin/hexciri-theme-bg-generate fails bash -n"
bash -n "$FORK_OUT/bin/hexciri-theme-set" || die "bin/hexciri-theme-set fails bash -n after the fallback edit"
grep -q 'hexciri-theme-bg-generate "$NEXT_THEME_PATH" || true' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the bg-generate fallback call"
grep -q "backgrounds/hexciri.png" "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its hexciri.png output path"
grep -q 'JetBrainsMono Nerd Font' "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its fork icon font"
# The mark is a literal U+F303 glyph in the source (upstream's style), not
# a $'\uF303' escape: this bash leaves \uF303 unexpanded (C locale), which
# the behavior sim caught -- the escape would have reached magick as the
# six literal characters \uF303. $'\xef\x8c\x83' is the same three bytes.
grep -q $'\xef\x8c\x83' "$FORK_OUT/bin/hexciri-theme-bg-generate" || die "bg-generate lost its literal U+F303 mark glyph"
if grep -q 'omarchy-theme-bg-generate\|backgrounds/omarchy.png\|-font omarchy' "$FORK_OUT/bin/hexciri-theme-bg-generate" "$FORK_OUT/bin/hexciri-theme-set"; then
  die "upstream 'omarchy' reference survived in the bg-generate files"
fi
[ -x "$FORK_OUT/bin/hexciri-theme-bg-generate" ] || die "bin/hexciri-theme-bg-generate is not executable"

printf 'theme bg-generate patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 84: theme-bg-generate + theme-set fallback (PR #20097 slice; packaged-backgrounds machinery skipped)"
