#!/usr/bin/env bash
# Hexciri fork patch 174: give RetroArch a Sunset Grid menu that follows
# the theme (upstream #21620, commit e1edeec).
#
# What upstream does:
# - New bin omarchy-theme-set-retroarch (153-line Python script): draws
#   RetroArch's RGUI menu in the colors of the current theme. It writes
#   a preset (text colors) plus one Sunset Grid wallpaper per menu aspect
#   ratio to ~/.config/retroarch/omarchy/, on every theme switch. It
#   exits silently on a machine without ~/.config/retroarch.
# - omarchy-theme-set gains omarchy-theme-set-retroarch in
#   other_theme_commands, after obsidian.
# - omarchy-install-gaming-retroarch switches the menu driver from XMB
#   to RGUI, points it at the preset, picks the aspect ratio from the
#   focused monitor, turns on particles/shadows/inline thumbnails, and
#   runs omarchy-theme-set-retroarch once at install.
# - docs/theming.md and manual/26-gaming.md updated (no fork target:
#   the fork's FORK_OUT has no docs/ or manual/ dir, so those hunks are
#   skipped).
# - Test file skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - Renamed omarchy -> hexciri throughout (bins, the preset dir
#   ~/.config/retroarch/hexciri/, the theme-color call, the generated
#   preset comment, the docstring). New bins use hexciri:summary, the
#   fork convention for patch-created files.
# - theme-set: the pin's other_theme_commands has no splash entry, so
#   the retroarch line is added after obsidian (the fork's list goes
#   vscode, obsidian, keyboard, fcitx5).
# - The RGUI aspect-ratio probe reads the focused monitor with hyprctl
#   and jq, as upstream wrote it; it degrades to 4:3 (rgui_aspect_ratio
#   0) when the probe fails, so a machine without Hyprland still gets
#   a working menu.
#
# Standalone: bash v2/patches/174-retroarch-theme.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "174-retroarch-theme.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "174-retroarch-theme.sh: $1" >&2; exit 1; }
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

# --- 1. RetroArch theme script (upstream #21620, renamed) ---
step "Staging hexciri-theme-set-retroarch (upstream #21620)"
install_new_file "bin/hexciri-theme-set-retroarch" 755 <<'HEXCIRI_EOF_THEME_SET_RETROARCH'
#!/usr/bin/python3
# hexciri:summary=Redraw RetroArch's Sunset Grid menu from the current theme
# hexciri:hidden=true
"""Draw RetroArch's menu in the colors of the current Hexciri theme.

The menu is RGUI, RetroArch's 240-line pixel menu, set up by
hexciri-install-gaming-retroarch. RGUI takes its look from a preset file: text
colors plus one wallpaper per menu aspect ratio. This writes both to
~/.config/retroarch/hexciri/: a pixel-art sunset over a perspective grid, with
the sun kept below the box art RGUI shows top-right in a playlist. RetroArch
reads the preset when it starts, so a theme switch shows on its next launch.
"""

import os
import sys

HOME = os.path.expanduser("~")

# Only for a machine with RetroArch set up. Checked before the imports below,
# which are most of what this costs every other machine on a theme switch.
if not os.path.isdir(f"{HOME}/.config/retroarch"):
  sys.exit(0)

import math
import random
import re
import struct
import subprocess
import zlib

OUT = f"{HOME}/.config/retroarch/hexciri"
H = 240
# RGUI wants one wallpaper per menu aspect ratio, at exactly its framebuffer size.
SIZES = {
  "rgui_wallpaper": 320,
  "rgui_wallpaper_16_9": 426,
  "rgui_wallpaper_16_10": 384,
  "rgui_wallpaper_21_9": 560,
}
BAYER = [[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]



def rgb(value):
  """A color as a palette may write it (#rrggbb, #rrggbbaa, 0xAARRGGBB, rgb(), rgba()), or None."""
  if m := re.fullmatch(r"(?:#|rgba?\()([0-9A-Fa-f]{6})(?:[0-9A-Fa-f]{2})?\)?|0x[0-9A-Fa-f]{2}([0-9A-Fa-f]{6})", value, re.I):
    return tuple(int((m[1] or m[2])[i:i + 2], 16) for i in (0, 2, 4))
  if m := re.fullmatch(r"rgba?\( *(\d+) *, *(\d+) *, *(\d+) *(?:, *[\d.]+ *)?\)", value, re.I):
    return tuple(min(int(v), 255) for v in m.groups())
  return None


C = {}
for line in subprocess.run(["hexciri-theme-color", "--all"], capture_output=True, text=True).stdout.splitlines():
  key, _, value = line.partition("\t")
  if color := rgb(value):
    C[key] = color
if "background" not in C or "foreground" not in C:
  sys.exit(0)


def mix(a, b, t):
  return tuple(round(a[i] * (1 - t) + b[i] * t) for i in range(3))


bg, fg = C["background"], C["foreground"]
acc = C.get("accent", fg)
muted = C.get("muted", mix(bg, fg, .3))
red, yel = C.get("red", acc), C.get("yellow", acc)
dark = mix(bg, (0, 0, 0), .5)


def draw(W):
  p = [[bg] * W for _ in range(H)]

  def px(x, y, c):
    if 0 <= x < W and 0 <= y < H:
      p[y][x] = c

  def line(x0, y0, x1, y1, c):
    n = int(max(abs(x1 - x0), abs(y1 - y0), 1))
    for i in range(n + 1):
      px(round(x0 + (x1 - x0) * i / n), round(y0 + (y1 - y0) * i / n), c)

  hz = 178  # horizon
  # Sky: dithered gradient that only glows close to the horizon, so menu text stays readable.
  sky = [dark, bg, mix(bg, yel, .3), mix(bg, mix(yel, red, .4), .62)]
  for y in range(hz):
    v = (y / hz) ** 2.2 * (len(sky) - 1)
    i = min(int(v), len(sky) - 2)
    for x in range(W):
      p[y][x] = sky[i + 1] if (v - i) * 16 > BAYER[y % 4][x % 4] + .5 else sky[i]
  rnd = random.Random(1)
  for _ in range(W // 5):
    px(rnd.randrange(W), rnd.randrange(125), mix(bg, fg, rnd.choice([.25, .4, .7])))
  # Sun: low on the right, kept below the box art RGUI shows top-right in playlists.
  cx, r = W - 78, 42
  for y in range(hz - r, hz):
    d = hz - y
    if d < 28 and d % 6 < 1 + (28 - d) // 9:
      continue
    hw = int(math.sqrt(r * r - d * d))
    for x in range(cx - hw, cx + hw + 1):
      px(x, y, mix(red, mix(acc, fg, .45), d / r))
  # Floor grid
  for y in range(hz, H):
    for x in range(W):
      p[y][x] = dark
  for k in range(-18, 19):
    line(W // 2 + k * 9, hz, W // 2 + k * 64, H - 1, mix(dark, acc, .38))
  i = 1
  while hz + round(1.1 * i * i) < H:
    y = hz + round(1.1 * i * i)
    for x in range(W):
      p[y][x] = mix(dark, acc, min(.75, .3 + i * .06))
    i += 1
  for x in range(W):
    p[hz][x] = mix(acc, fg, .3)
  return p


def write_png(path, p):
  w = len(p[0])
  raw = b"".join(b"\0" + bytes(v for c in row for v in (*c, 255)) for row in p)

  def chunk(kind, data):
    return struct.pack(">I", len(data)) + kind + data + struct.pack(">I", zlib.crc32(kind + data))

  with open(path, "wb") as f:
    f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, H, 8, 6, 0, 0, 0))
      + chunk(b"IDAT", zlib.compress(raw, 6)) + chunk(b"IEND", b""))


os.makedirs(OUT, exist_ok=True)
preset = [
  ("rgui_entry_normal_color", "FF", mix(fg, bg, .22)),
  ("rgui_entry_hover_color", "FF", fg),
  ("rgui_title_color", "FF", mix(acc, fg, .3)),
  ("rgui_bg_dark_color", "E6", bg),
  ("rgui_bg_light_color", "E6", mix(bg, muted, .14)),
  ("rgui_border_dark_color", "FF", muted),
  ("rgui_border_light_color", "FF", acc),
  ("rgui_shadow_color", "FF", dark),
  ("rgui_particle_color", "C0", fg),
]
lines = ["# Generated by hexciri-theme-set-retroarch on every theme switch. Edits are overwritten.\n"]
lines += ['%s = "0x%s%02x%02x%02x"\n' % (k, a, *c) for k, a, c in preset]
for key, w in SIZES.items():
  name = f"sunset-grid-{w}x{H}.png"
  write_png(f"{OUT}/{name}", draw(w))
  lines.append(f'{key} = "{name}"\n')
with open(f"{OUT}/rgui-theme.cfg", "w") as f:
  f.writelines(lines)
HEXCIRI_EOF_THEME_SET_RETROARCH

# --- 2. FORK_OUT edits ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 174 FORK_OUT edit failed"; }
import sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-theme-set",
     "  hexciri-theme-set-obsidian\n",
     "  hexciri-theme-set-obsidian\n"
     "  hexciri-theme-set-retroarch\n",
     "theme-set: retroarch in other_theme_commands"),
    ("bin/hexciri-install-gaming-retroarch",
     '# XMB is the classic PS3-style menu (vs. ozone/rgui/glui)\n'
     'set_cfg menu_driver "xmb"\n',
     '# RGUI is the 240-line pixel menu (vs. xmb/ozone/glui), drawn as Sunset Grid in\n'
     '# the colors of the current theme by hexciri-theme-set-retroarch.\n'
     'set_cfg menu_driver "rgui"\n'
     'set_cfg rgui_menu_color_theme "0"\n'
     'set_cfg rgui_menu_theme_preset "$HOME/.config/retroarch/hexciri/rgui-theme.cfg"\n'
     '# The menu\'s shape follows the focused monitor as it is turned: 4:3, 16:9, 16:10 or 21:9.\n'
     "menu_aspect=$(hyprctl monitors -j 2>/dev/null | jq -r 'first(.[] | select(.focused)) | if ((.transform // 0) % 2) == 1 then .height * 100 / .width else .width * 100 / .height end | floor' 2>/dev/null || true)\n"
     'if [[ ! $menu_aspect =~ ^[0-9]+$ ]] || (( menu_aspect < 150 )); then\n'
     '  set_cfg rgui_aspect_ratio "0"\n'
     'elif (( menu_aspect < 170 )); then\n'
     '  set_cfg rgui_aspect_ratio "3"\n'
     'elif (( menu_aspect < 200 )); then\n'
     '  set_cfg rgui_aspect_ratio "1"\n'
     'else\n'
     '  set_cfg rgui_aspect_ratio "5"\n'
     'fi\n'
     'set_cfg rgui_particle_effect "5"\n'
     'set_cfg menu_rgui_shadows "true"\n'
     '\n'
     '# Box art beside each game in a playlist, fetched as the list is browsed and\n'
     '# scaled down smoothly rather than by dropping pixels.\n'
     'set_cfg rgui_inline_thumbnails "true"\n'
     'set_cfg rgui_thumbnail_downscaler "2"\n'
     'set_cfg network_on_demand_thumbnails "true"\n'
     'hexciri-theme-set-retroarch\n',
     "install-gaming-retroarch: RGUI Sunset Grid menu"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("RetroArch theme edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
for _bin in hexciri-theme-set hexciri-install-gaming-retroarch; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
python3 -m py_compile "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "hexciri-theme-set-retroarch fails py_compile"
grep -q 'hexciri-theme-set-retroarch' "$FORK_OUT/bin/hexciri-theme-set" || die "theme-set lost the retroarch command"
grep -q 'set_cfg menu_driver "rgui"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the RGUI driver"
grep -q 'rgui_menu_theme_preset "$HOME/.config/retroarch/hexciri/rgui-theme.cfg"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the preset path"
grep -q 'hexciri-theme-set-retroarch' "$FORK_OUT/bin/hexciri-install-gaming-retroarch" || die "retroarch installer lost the theme-set call"
grep -q 'hexciri-theme-color' "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "theme-set-retroarch lost the hexciri-theme-color call"
grep -q 'retroarch/hexciri' "$FORK_OUT/bin/hexciri-theme-set-retroarch" || die "theme-set-retroarch lost the hexciri preset dir"
if grep -q 'set_cfg menu_driver "xmb"' "$FORK_OUT/bin/hexciri-install-gaming-retroarch"; then
  die "retroarch installer still sets the XMB driver"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-theme-set-retroarch"; then
  die "upstream 'omarchy' reference survived in hexciri-theme-set-retroarch"
fi
printf 'RetroArch theme patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 174: give RetroArch a Sunset Grid menu that follows the theme (upstream #21620; RGUI + preset + wallpapers)"
