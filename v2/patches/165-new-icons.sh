#!/usr/bin/env bash
# Hexciri fork patch 165: new-icons.
#
# What upstream does:
# - c777b9b (#21094): 78 new app icons, arcade + papercraft sets
#   (Alacritty, battle-net, bitwarden, brave-desktop, RetroArch,
#   Notion, and 72 more).
# - 0ccf30f (#21092): 50 new app/model icons, arcade + papercraft
#   (opencode, amp, antigravity, claude-desktop, cursor, grok-bot,
#   hermes, lmstudio, openclaw, perplexity, t3code, plus the
#   omarchy-models-* vendor/model icons with their -logo variants)
#   and the thinkingmachines agent-panel assets
#   (shell/plugins/agents/assets/thinkingmachines{,-light}.svg), which
#   #21092 redraws; they were added upstream after the pin, so the fork
#   has neither version and they land here in their #21092 form.
#
# Fork evaluation:
# - PORTED: all 128 new .svg.tpl templates plus the 2 thinkingmachines
#   assets, renamed omarchy- -> hexciri- in paths and contents
#   (omarchy-models-* -> hexciri-models-*). The models icons are
#   forward-compatible: the fork has no hexciri-models-launchers bin
#   (not in the install allowlist), so nothing names them yet, but
#   they render into the icon theme like any other template.
# - SKIPPED: bin/omarchy-models-launchers (no fork target) and the
#   bin/omarchy-theme-set-icons MODEL_FALLBACKS hunk (its fallback dir
#   is written by models-launchers, which does not exist in the fork;
#   porting the consumer without the producer would be dead code).
#   docs/theming.md, migrations/ and tests are skipped throughout
#   (not in FORK_OUT).
#
# Standalone: bash v2/patches/165-new-icons.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.
#
#   The icon files below are generated verbatim from the upstream
#   .patch files by shell-bar-panels-work/gen_icons.py (parse the
#   new-file bodies, apply the later commit's hunks on top, run the
#   fork rename map over paths and contents). Do not hand-edit them;
#   regenerate instead.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "165-new-icons.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "165-new-icons.sh: $1" >&2; exit 1; }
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

step "Staging arcade icons (upstream, renamed)"
install_new_file "icons/arcade/Alacritty.svg.tpl" 644 <<'HEXCIRI_EOF_165_01'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Alacritty</title>
  <desc>Alacritty in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM228 144h56v28h-56zM200 172h112v28h-112zM200 200h112v28h-112zM172 228h56v28h-56zM284 228h56v28h-56zM172 256h56v28h-56zM284 256h56v28h-56zM144 284h56v28h-56zM228 284h56v28h-56zM312 284h56v28h-56zM144 312h56v28h-56zM228 312h56v28h-56zM312 312h56v28h-56zM116 340h56v28h-56zM228 340h56v28h-56zM340 340h56v28h-56zM228 368h56v28h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h168v28h-168zM284 116h168v28h-168zM60 144h168v28h-168zM284 144h168v28h-168zM60 172h140v28h-140zM312 172h140v28h-140zM60 200h140v28h-140zM312 200h140v28h-140zM60 228h112v28h-112zM228 228h56v28h-56zM340 228h112v28h-112zM60 256h112v28h-112zM228 256h56v28h-56zM340 256h112v28h-112zM60 284h84v28h-84zM200 284h28v28h-28zM284 284h28v28h-28zM368 284h84v28h-84zM60 312h84v28h-84zM200 312h28v28h-28zM284 312h28v28h-28zM368 312h84v28h-84zM60 340h56v28h-56zM172 340h56v28h-56zM284 340h56v28h-56zM396 340h56v28h-56zM60 368h168v28h-168zM284 368h168v28h-168zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_01

install_new_file "icons/arcade/LimineSnapperSync.svg.tpl" 644 <<'HEXCIRI_EOF_165_02'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Limine Snapper Restore</title>
  <desc>A snapshot restore clock in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M60 60h392v28h-392zM60 88h28v28h-28zM424 88h28v28h-28zM60 116h28v28h-28zM424 116h28v28h-28zM60 144h28v28h-28zM424 144h28v28h-28zM60 172h28v28h-28zM424 172h28v28h-28zM60 200h28v28h-28zM424 200h28v28h-28zM60 228h28v28h-28zM424 228h28v28h-28zM60 256h28v28h-28zM424 256h28v28h-28zM60 284h28v28h-28zM424 284h28v28h-28zM60 312h28v28h-28zM424 312h28v28h-28zM60 340h28v28h-28zM424 340h28v28h-28zM60 368h28v28h-28zM424 368h28v28h-28zM60 396h392v28h-392z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M88 88h336v28h-336zM88 116h28v28h-28zM172 116h28v28h-28zM368 116h56v28h-56zM88 144h28v28h-28zM172 144h28v28h-28zM228 144h112v28h-112zM396 144h28v28h-28zM88 172h28v28h-28zM228 172h140v28h-140zM396 172h28v28h-28zM88 200h168v28h-168zM284 200h84v28h-84zM396 200h28v28h-28zM88 228h168v28h-168zM284 228h84v28h-84zM396 228h28v28h-28zM88 256h168v28h-168zM340 256h28v28h-28zM396 256h28v28h-28zM88 284h28v28h-28zM144 284h224v28h-224zM396 284h28v28h-28zM88 312h56v28h-56zM172 312h168v28h-168zM396 312h28v28h-28zM88 340h84v28h-84zM340 340h84v28h-84zM88 368h336v28h-336z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 116h56v28h-56zM200 116h168v28h-168zM116 144h56v28h-56zM200 144h28v28h-28zM340 144h56v28h-56zM116 172h112v28h-112zM368 172h28v28h-28zM368 200h28v28h-28zM368 228h28v28h-28zM368 256h28v28h-28zM116 284h28v28h-28zM368 284h28v28h-28zM144 312h28v28h-28zM340 312h56v28h-56zM172 340h168v28h-168z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M256 200h28v28h-28zM256 228h28v28h-28zM256 256h84v28h-84z"/>
</svg>
HEXCIRI_EOF_165_02

install_new_file "icons/arcade/ai.opencode.svg.tpl" 644 <<'HEXCIRI_EOF_165_03'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="67 67 378 378" shape-rendering="crispEdges">
  <title>OpenCode</title>
  <desc>OpenCode's mark in pixels, on its own.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h224v28h-224zM144 144h224v28h-224zM144 172h56v28h-56zM312 172h56v28h-56zM144 200h56v28h-56zM312 200h56v28h-56zM144 228h56v28h-56zM312 228h56v28h-56zM144 256h56v28h-56zM312 256h56v28h-56zM144 284h56v28h-56zM312 284h56v28h-56zM144 312h56v28h-56zM312 312h56v28h-56zM144 340h224v28h-224zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_03

install_new_file "icons/arcade/amp-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_04'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="60 60 392 392" shape-rendering="crispEdges">
  <title>Amp Desktop</title>
  <desc>Amp's mark in pixels, on its own.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h224v28h-224zM116 144h280v28h-280zM116 172h280v28h-280zM116 200h28v28h-28zM200 200h28v28h-28zM312 200h28v28h-28zM116 228h56v28h-56zM200 228h28v28h-28zM256 228h28v28h-28zM312 228h28v28h-28zM116 256h28v28h-28zM200 256h28v28h-28zM256 256h28v28h-28zM312 256h28v28h-28zM368 256h28v28h-28zM116 284h224v28h-224zM368 284h28v28h-28zM116 312h280v28h-280zM116 340h280v28h-280zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_04

install_new_file "icons/arcade/antigravity.svg.tpl" 644 <<'HEXCIRI_EOF_165_05'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="109 109 294 294" shape-rendering="crispEdges">
  <title>Antigravity</title>
  <desc>Antigravity's arch in pixels, on its own.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h84v28h-84zM200 172h112v28h-112zM200 200h112v28h-112zM172 228h168v28h-168zM172 256h56v28h-56zM284 256h56v28h-56zM172 284h28v28h-28zM312 284h28v28h-28zM144 312h56v28h-56zM312 312h56v28h-56zM144 340h28v28h-28zM340 340h28v28h-28z"/>
</svg>
HEXCIRI_EOF_165_05

install_new_file "icons/arcade/battle-net.svg.tpl" 644 <<'HEXCIRI_EOF_165_06'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Battle.net</title>
  <desc>Battle.net in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h28v28h-28zM172 116h84v28h-84zM172 144h28v28h-28zM256 144h28v28h-28zM144 172h168v28h-168zM172 200h28v28h-28zM284 200h84v28h-84zM172 228h28v28h-28zM312 228h84v28h-84zM172 256h28v28h-28zM312 256h28v28h-28zM368 256h56v28h-56zM144 284h84v28h-84zM284 284h112v28h-112zM144 312h28v28h-28zM200 312h168v28h-168zM144 340h112v28h-112zM144 368h84v28h-84zM256 368h28v28h-28z"/>
</svg>
HEXCIRI_EOF_165_06

install_new_file "icons/arcade/bitwarden.svg.tpl" 644 <<'HEXCIRI_EOF_165_07'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Bitwarden</title>
  <desc>Bitwarden in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 88h224v28h-224zM116 116h280v28h-280zM116 144h140v28h-140zM340 144h56v28h-56zM116 172h140v28h-140zM340 172h56v28h-56zM116 200h140v28h-140zM340 200h56v28h-56zM116 228h140v28h-140zM340 228h56v28h-56zM116 256h140v28h-140zM340 256h56v28h-56zM144 284h112v28h-112zM340 284h56v28h-56zM144 312h112v28h-112zM312 312h56v28h-56zM172 340h84v28h-84zM284 340h56v28h-56zM200 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_07

install_new_file "icons/arcade/brave-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_08'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Brave</title>
  <desc>Brave in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h112v28h-112zM144 116h224v28h-224zM116 144h84v28h-84zM312 144h84v28h-84zM116 172h56v28h-56zM200 172h28v28h-28zM284 172h28v28h-28zM340 172h56v28h-56zM116 200h56v28h-56zM340 200h56v28h-56zM144 228h28v28h-28zM228 228h56v28h-56zM340 228h28v28h-28zM144 256h56v28h-56zM228 256h56v28h-56zM312 256h56v28h-56zM144 284h56v28h-56zM312 284h56v28h-56zM144 312h84v28h-84zM284 312h84v28h-84zM172 340h168v28h-168zM200 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_08

install_new_file "icons/arcade/claude-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_09'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Claude</title>
  <desc>Claude's spark in pixels, on its own.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM144 144h28v28h-28zM228 144h56v28h-56zM340 144h28v28h-28zM172 172h28v28h-28zM228 172h56v28h-56zM312 172h28v28h-28zM200 200h112v28h-112zM116 228h280v28h-280zM116 256h280v28h-280zM200 284h112v28h-112zM172 312h28v28h-28zM228 312h56v28h-56zM312 312h28v28h-28zM144 340h28v28h-28zM228 340h56v28h-56zM340 340h28v28h-28zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_09

install_new_file "icons/arcade/co.anysphere.cursor.svg.tpl" 644 <<'HEXCIRI_EOF_165_10'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Cursor</title>
  <desc>Cursor's cube in pixels, on its own.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM172 144h168v28h-168zM144 172h224v28h-224zM144 200h56v28h-56zM340 200h28v28h-28zM144 228h84v28h-84zM340 228h28v28h-28zM144 256h112v28h-112zM312 256h56v28h-56zM144 284h112v28h-112zM312 284h56v28h-56zM144 312h112v28h-112zM284 312h84v28h-84zM172 340h84v28h-84zM284 340h56v28h-56zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_10

install_new_file "icons/arcade/com.libretro.RetroArch.svg.tpl" 644 <<'HEXCIRI_EOF_165_11'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>RetroArch</title>
  <desc>RetroArch in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 88h28v28h-28zM340 88h28v28h-28zM172 116h28v28h-28zM312 116h28v28h-28zM144 144h224v28h-224zM116 172h56v28h-56zM200 172h112v28h-112zM340 172h56v28h-56zM88 200h336v28h-336zM88 228h336v28h-336zM60 256h392v28h-392zM60 284h28v28h-28zM116 284h280v28h-280zM424 284h28v28h-28zM60 312h28v28h-28zM116 312h28v28h-28zM368 312h28v28h-28zM424 312h28v28h-28zM144 340h56v28h-56zM312 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_11

install_new_file "icons/arcade/com.notion.app.desktop.notion.svg.tpl" 644 <<'HEXCIRI_EOF_165_12'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Notion</title>
  <desc>Notion in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 60h280v28h-280zM88 88h336v28h-336zM88 116h56v28h-56zM368 116h56v28h-56zM88 144h56v28h-56zM172 144h56v28h-56zM284 144h56v28h-56zM368 144h56v28h-56zM88 172h56v28h-56zM172 172h84v28h-84zM284 172h56v28h-56zM368 172h56v28h-56zM88 200h56v28h-56zM172 200h168v28h-168zM368 200h56v28h-56zM88 228h56v28h-56zM172 228h56v28h-56zM256 228h84v28h-84zM368 228h56v28h-56zM88 256h56v28h-56zM172 256h56v28h-56zM284 256h56v28h-56zM368 256h56v28h-56zM88 284h56v28h-56zM172 284h56v28h-56zM284 284h56v28h-56zM368 284h56v28h-56zM88 312h56v28h-56zM368 312h56v28h-56zM88 340h336v28h-336zM116 368h280v28h-280z"/>
</svg>
HEXCIRI_EOF_165_12

install_new_file "icons/arcade/com.nvidia.geforcenow.svg.tpl" 644 <<'HEXCIRI_EOF_165_13'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>NVIDIA GeForce NOW</title>
  <desc>NVIDIA GeForce NOW in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h252v28h-252zM144 116h56v28h-56zM396 116h56v28h-56zM88 144h56v28h-56zM200 144h168v28h-168zM396 144h56v28h-56zM60 172h28v28h-28zM144 172h56v28h-56zM312 172h56v28h-56zM396 172h56v28h-56zM32 200h28v28h-28zM88 200h28v28h-28zM144 200h28v28h-28zM200 200h112v28h-112zM340 200h28v28h-28zM396 200h56v28h-56zM32 228h28v28h-28zM88 228h28v28h-28zM144 228h28v28h-28zM200 228h28v28h-28zM284 228h28v28h-28zM340 228h28v28h-28zM396 228h56v28h-56zM32 256h28v28h-28zM88 256h28v28h-28zM144 256h28v28h-28zM200 256h56v28h-56zM284 256h28v28h-28zM340 256h28v28h-28zM396 256h56v28h-56zM60 284h28v28h-28zM144 284h56v28h-56zM256 284h56v28h-56zM368 284h84v28h-84zM88 312h56v28h-56zM200 312h140v28h-140zM396 312h56v28h-56zM144 340h56v28h-56zM396 340h56v28h-56zM200 368h252v28h-252z"/>
</svg>
HEXCIRI_EOF_165_13

install_new_file "icons/arcade/cups.svg.tpl" 644 <<'HEXCIRI_EOF_165_14'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Manage Printing</title>
  <desc>A printer in pixels: a pale sheet feeding in, a dark body with a light in the highlight, and a page in the main color coming out.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_shadow }}" stroke="{{ icon_shadow }}" d="M144 60h224v28h-224zM144 88h28v56h-28zM340 88h28v56h-28zM144 256h224v28h-224zM144 284h28v168h-28zM340 284h28v168h-28zM172 424h168v28h-168z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 284h168v56h-168zM172 340h28v84h-28zM312 340h28v84h-28zM200 368h112v28h-112zM284 396h28v28h-28z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M340 200h56v28h-56z"/>
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M172 88h168v56h-168z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M88 172h336v28h-336zM88 200h252v56h-252zM396 200h28v112h-28zM340 228h56v28h-56zM88 256h56v56h-56zM368 256h28v56h-28z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M60 144h392v28h-392zM60 172h28v168h-28zM424 172h28v168h-28zM88 312h56v28h-56zM368 312h56v28h-56z"/>
  <path fill="{{ icon_ink }}" stroke="{{ icon_ink }}" d="M200 340h112v28h-112zM200 396h84v28h-84z"/>
</svg>
HEXCIRI_EOF_165_14

install_new_file "icons/arcade/dingtalk.svg.tpl" 644 <<'HEXCIRI_EOF_165_15'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>DingTalk</title>
  <desc>DingTalk in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h84v28h-84zM144 144h140v28h-140zM172 172h196v28h-196zM144 200h252v28h-252zM172 228h196v28h-196zM200 256h168v28h-168zM228 284h112v28h-112zM284 312h84v28h-84zM284 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_15

install_new_file "icons/arcade/docker.svg.tpl" 644 <<'HEXCIRI_EOF_165_16'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Docker</title>
  <desc>Docker in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 88h56v28h-56zM144 116h56v28h-56zM228 116h56v28h-56zM312 116h56v28h-56zM144 144h56v28h-56zM228 144h56v28h-56zM312 144h56v28h-56zM88 172h56v28h-56zM172 172h56v28h-56zM256 172h56v28h-56zM340 172h56v28h-56zM88 200h56v28h-56zM172 200h56v28h-56zM256 200h56v28h-56zM340 200h56v28h-56zM424 200h28v28h-28zM32 228h392v28h-392zM452 228h28v28h-28zM60 256h392v28h-392zM60 284h336v28h-336zM88 312h280v28h-280zM116 340h224v28h-224zM144 368h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_16

install_new_file "icons/arcade/dropbox.svg.tpl" 644 <<'HEXCIRI_EOF_165_17'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Dropbox</title>
  <desc>Dropbox in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 88h56v28h-56zM312 88h56v28h-56zM116 116h112v28h-112zM284 116h112v28h-112zM88 144h336v28h-336zM116 172h112v28h-112zM284 172h112v28h-112zM144 200h56v28h-56zM312 200h56v28h-56zM116 228h112v28h-112zM284 228h112v28h-112zM88 256h336v28h-336zM116 284h112v28h-112zM284 284h112v28h-112zM144 312h56v28h-56zM312 312h56v28h-56zM172 340h168v28h-168zM200 368h112v28h-112zM228 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_17

install_new_file "icons/arcade/emacs.svg.tpl" 644 <<'HEXCIRI_EOF_165_18'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Emacs</title>
  <desc>Emacs in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M256 144h56v28h-56zM172 172h140v28h-140zM200 200h28v28h-28zM228 228h56v28h-56zM172 256h84v28h-84zM144 284h84v28h-84zM172 312h168v28h-168zM256 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_18

install_new_file "icons/arcade/fcitx.svg.tpl" 644 <<'HEXCIRI_EOF_165_19'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Fcitx 5 Configuration</title>
  <desc>A compact keyboard in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 88h448v28h-448zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h448v28h-448z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 116h392v28h-392zM60 144h28v28h-28zM144 144h28v28h-28zM228 144h28v28h-28zM312 144h28v28h-28zM396 144h56v28h-56zM60 172h28v28h-28zM144 172h28v28h-28zM228 172h28v28h-28zM312 172h28v28h-28zM396 172h56v28h-56zM60 200h392v28h-392zM60 228h28v28h-28zM172 228h28v28h-28zM256 228h28v28h-28zM424 228h28v28h-28zM60 256h28v28h-28zM172 256h28v28h-28zM256 256h28v28h-28zM424 256h28v28h-28zM60 284h392v28h-392zM60 312h28v28h-28zM144 312h28v28h-28zM340 312h28v28h-28zM424 312h28v28h-28zM60 340h28v28h-28zM144 340h28v28h-28zM340 340h28v28h-28zM424 340h28v28h-28zM60 368h392v28h-392z"/>
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M88 144h56v28h-56zM172 144h56v28h-56zM256 144h56v28h-56zM340 144h56v28h-56zM88 172h56v28h-56zM172 172h56v28h-56zM256 172h56v28h-56zM340 172h56v28h-56zM88 228h84v28h-84zM200 228h56v28h-56zM284 228h140v28h-140zM88 256h84v28h-84zM200 256h56v28h-56zM284 256h140v28h-140zM368 312h56v28h-56zM368 340h56v28h-56z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M88 312h56v28h-56zM88 340h56v28h-56z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 312h168v28h-168zM172 340h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_19

install_new_file "icons/arcade/firefox.svg.tpl" 644 <<'HEXCIRI_EOF_165_20'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Firefox</title>
  <desc>Firefox in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M256 88h56v28h-56zM200 116h28v28h-28zM284 116h56v28h-56zM144 144h84v28h-84zM340 144h28v28h-28zM116 172h84v28h-84zM340 172h56v28h-56zM116 200h112v28h-112zM368 200h28v28h-28zM88 228h140v28h-140zM340 228h84v28h-84zM88 256h140v28h-140zM340 256h84v28h-84zM116 284h280v28h-280zM116 312h280v28h-280zM144 340h224v28h-224zM172 368h168v28h-168zM228 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_20

install_new_file "icons/arcade/grok-bot.svg.tpl" 644 <<'HEXCIRI_EOF_165_21'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Grok Bot</title>
  <desc>Grok Bot's face in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 88h168v28h-168zM116 116h280v28h-280zM116 144h280v28h-280zM88 172h168v28h-168zM284 172h28v28h-28zM340 172h28v28h-28zM396 172h28v28h-28zM88 200h168v28h-168zM284 200h28v28h-28zM340 200h28v28h-28zM396 200h28v28h-28zM88 228h336v28h-336zM88 256h336v28h-336zM88 284h336v28h-336zM88 312h336v28h-336zM116 340h280v28h-280zM116 368h280v28h-280zM172 396h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_21

install_new_file "icons/arcade/helix.svg.tpl" 644 <<'HEXCIRI_EOF_165_22'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Helix</title>
  <desc>Helix in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h56v28h-56zM172 144h84v28h-84zM312 144h56v28h-56zM200 172h140v28h-140zM200 200h140v28h-140zM172 228h84v28h-84zM284 228h84v28h-84zM144 256h84v28h-84zM256 256h84v28h-84zM172 284h140v28h-140zM172 312h140v28h-140zM144 340h56v28h-56zM256 340h84v28h-84zM312 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_22

install_new_file "icons/arcade/hermes-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_23'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Hermes</title>
  <desc>Hermes' portrait in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 88h280v28h-280zM88 116h336v28h-336zM88 144h84v28h-84zM340 144h84v28h-84zM88 172h56v28h-56zM200 172h112v28h-112zM368 172h56v28h-56zM88 200h56v28h-56zM172 200h28v28h-28zM312 200h28v28h-28zM368 200h56v28h-56zM88 228h56v28h-56zM172 228h28v28h-28zM228 228h56v28h-56zM312 228h28v28h-28zM368 228h56v28h-56zM88 256h56v28h-56zM172 256h28v28h-28zM312 256h28v28h-28zM368 256h56v28h-56zM88 284h84v28h-84zM228 284h56v28h-56zM340 284h84v28h-84zM88 312h84v28h-84zM340 312h84v28h-84zM88 340h56v28h-56zM172 340h168v28h-168zM368 340h56v28h-56zM88 368h336v28h-336zM116 396h280v28h-280z"/>
</svg>
HEXCIRI_EOF_165_23

install_new_file "icons/arcade/heroic.svg.tpl" 644 <<'HEXCIRI_EOF_165_24'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Heroic Games Launcher</title>
  <desc>Heroic Games Launcher in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 60h112v28h-112zM116 88h84v28h-84zM312 88h84v28h-84zM88 116h56v28h-56zM228 116h56v28h-56zM368 116h56v28h-56zM88 144h28v28h-28zM228 144h56v28h-56zM396 144h28v28h-28zM88 172h28v28h-28zM228 172h56v28h-56zM396 172h28v28h-28zM88 200h28v28h-28zM228 200h56v28h-56zM396 200h28v28h-28zM88 228h28v28h-28zM228 228h56v28h-56zM396 228h28v28h-28zM88 256h28v28h-28zM228 256h56v28h-56zM396 256h28v28h-28zM116 284h28v28h-28zM200 284h112v28h-112zM368 284h28v28h-28zM116 312h28v28h-28zM228 312h56v28h-56zM368 312h28v28h-28zM144 340h28v28h-28zM228 340h56v28h-56zM340 340h28v28h-28zM172 368h56v28h-56zM284 368h56v28h-56zM200 396h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_24

install_new_file "icons/arcade/hexciri-models-deepseek-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_25'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>DeepSeek</title>
  <desc>DeepSeek's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h28v28h-28zM144 172h112v28h-112zM312 172h84v28h-84zM116 200h168v28h-168zM312 200h56v28h-56zM116 228h28v28h-28zM200 228h140v28h-140zM116 256h28v28h-28zM228 256h112v28h-112zM116 284h56v28h-56zM256 284h84v28h-84zM144 312h196v28h-196zM200 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_25

install_new_file "icons/arcade/hexciri-models-deepseek.svg.tpl" 644 <<'HEXCIRI_EOF_165_26'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>DeepSeek</title>
  <desc>DeepSeek's mark in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h28v28h-28zM144 172h112v28h-112zM312 172h84v28h-84zM116 200h168v28h-168zM312 200h56v28h-56zM116 228h28v28h-28zM200 228h140v28h-140zM116 256h28v28h-28zM228 256h112v28h-112zM116 284h56v28h-56zM256 284h84v28h-84zM144 312h196v28h-196zM200 340h56v28h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h392v28h-392zM60 144h168v28h-168zM256 144h196v28h-196zM60 172h84v28h-84zM256 172h56v28h-56zM396 172h56v28h-56zM60 200h56v28h-56zM284 200h28v28h-28zM368 200h84v28h-84zM60 228h56v28h-56zM144 228h56v28h-56zM340 228h112v28h-112zM60 256h56v28h-56zM144 256h84v28h-84zM340 256h112v28h-112zM60 284h56v28h-56zM172 284h84v28h-84zM340 284h112v28h-112zM60 312h84v28h-84zM340 312h112v28h-112zM60 340h140v28h-140zM256 340h196v28h-196zM60 368h392v28h-392zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_26

install_new_file "icons/arcade/hexciri-models-local-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_27'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Local Model</title>
  <desc>A processor chip in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 116h28v28h-28zM284 116h28v28h-28zM172 144h168v28h-168zM144 172h56v28h-56zM312 172h56v28h-56zM116 200h56v28h-56zM200 200h112v28h-112zM340 200h56v28h-56zM144 228h28v28h-28zM200 228h28v28h-28zM284 228h28v28h-28zM340 228h28v28h-28zM144 256h28v28h-28zM200 256h28v28h-28zM284 256h28v28h-28zM340 256h28v28h-28zM116 284h56v28h-56zM200 284h112v28h-112zM340 284h56v28h-56zM144 312h56v28h-56zM312 312h56v28h-56zM172 340h168v28h-168zM200 368h28v28h-28zM284 368h28v28h-28z"/>
</svg>
HEXCIRI_EOF_165_27

install_new_file "icons/arcade/hexciri-models-local.svg.tpl" 644 <<'HEXCIRI_EOF_165_28'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Local Model</title>
  <desc>A processor chip in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 116h28v28h-28zM284 116h28v28h-28zM172 144h168v28h-168zM144 172h56v28h-56zM312 172h56v28h-56zM116 200h56v28h-56zM200 200h112v28h-112zM340 200h56v28h-56zM144 228h28v28h-28zM200 228h28v28h-28zM284 228h28v28h-28zM340 228h28v28h-28zM144 256h28v28h-28zM200 256h28v28h-28zM284 256h28v28h-28zM340 256h28v28h-28zM116 284h56v28h-56zM200 284h112v28h-112zM340 284h56v28h-56zM144 312h56v28h-56zM312 312h56v28h-56zM172 340h168v28h-168zM200 368h28v28h-28zM284 368h28v28h-28z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h140v28h-140zM228 116h56v28h-56zM312 116h140v28h-140zM60 144h112v28h-112zM340 144h112v28h-112zM60 172h84v28h-84zM200 172h112v28h-112zM368 172h84v28h-84zM60 200h56v28h-56zM172 200h28v28h-28zM312 200h28v28h-28zM396 200h56v28h-56zM60 228h84v28h-84zM172 228h28v28h-28zM228 228h56v28h-56zM312 228h28v28h-28zM368 228h84v28h-84zM60 256h84v28h-84zM172 256h28v28h-28zM228 256h56v28h-56zM312 256h28v28h-28zM368 256h84v28h-84zM60 284h56v28h-56zM172 284h28v28h-28zM312 284h28v28h-28zM396 284h56v28h-56zM60 312h84v28h-84zM200 312h112v28h-112zM368 312h84v28h-84zM60 340h112v28h-112zM340 340h112v28h-112zM60 368h140v28h-140zM228 368h56v28h-56zM312 368h140v28h-140zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_28

install_new_file "icons/arcade/hexciri-models-nvidia-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_29'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>NVIDIA</title>
  <desc>NVIDIA's eye in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h168v28h-168zM172 172h56v28h-56zM340 172h56v28h-56zM144 200h28v28h-28zM228 200h112v28h-112zM368 200h28v28h-28zM116 228h28v28h-28zM172 228h28v28h-28zM228 228h28v28h-28zM312 228h28v28h-28zM368 228h28v28h-28zM116 256h28v28h-28zM172 256h28v28h-28zM228 256h56v28h-56zM312 256h28v28h-28zM368 256h28v28h-28zM144 284h28v28h-28zM228 284h56v28h-56zM340 284h28v28h-28zM172 312h56v28h-56zM312 312h56v28h-56zM228 340h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_29

install_new_file "icons/arcade/hexciri-models-nvidia.svg.tpl" 644 <<'HEXCIRI_EOF_165_30'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>NVIDIA</title>
  <desc>NVIDIA's eye in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h168v28h-168zM172 172h56v28h-56zM340 172h56v28h-56zM144 200h28v28h-28zM228 200h112v28h-112zM368 200h28v28h-28zM116 228h28v28h-28zM172 228h28v28h-28zM228 228h28v28h-28zM312 228h28v28h-28zM368 228h28v28h-28zM116 256h28v28h-28zM172 256h28v28h-28zM228 256h56v28h-56zM312 256h28v28h-28zM368 256h28v28h-28zM144 284h28v28h-28zM228 284h56v28h-56zM340 284h28v28h-28zM172 312h56v28h-56zM312 312h56v28h-56zM228 340h168v28h-168z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h392v28h-392zM60 144h168v28h-168zM396 144h56v28h-56zM60 172h112v28h-112zM228 172h112v28h-112zM396 172h56v28h-56zM60 200h84v28h-84zM172 200h56v28h-56zM340 200h28v28h-28zM396 200h56v28h-56zM60 228h56v28h-56zM144 228h28v28h-28zM200 228h28v28h-28zM256 228h56v28h-56zM340 228h28v28h-28zM396 228h56v28h-56zM60 256h56v28h-56zM144 256h28v28h-28zM200 256h28v28h-28zM284 256h28v28h-28zM340 256h28v28h-28zM396 256h56v28h-56zM60 284h84v28h-84zM172 284h56v28h-56zM284 284h56v28h-56zM368 284h84v28h-84zM60 312h112v28h-112zM228 312h84v28h-84zM368 312h84v28h-84zM60 340h168v28h-168zM396 340h56v28h-56zM60 368h392v28h-392zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_30

install_new_file "icons/arcade/hexciri-models-qwen-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_31'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Qwen</title>
  <desc>Qwen's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM200 144h112v28h-112zM116 172h280v28h-280zM144 200h224v28h-224zM172 228h56v28h-56zM284 228h56v28h-56zM172 256h56v28h-56zM284 256h56v28h-56zM144 284h224v28h-224zM116 312h280v28h-280zM200 340h112v28h-112zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_31

install_new_file "icons/arcade/hexciri-models-qwen.svg.tpl" 644 <<'HEXCIRI_EOF_165_32'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Qwen</title>
  <desc>Qwen's mark in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM200 144h112v28h-112zM116 172h280v28h-280zM144 200h224v28h-224zM172 228h56v28h-56zM284 228h56v28h-56zM172 256h56v28h-56zM284 256h56v28h-56zM144 284h224v28h-224zM116 312h280v28h-280zM200 340h112v28h-112zM228 368h56v28h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h168v28h-168zM284 116h168v28h-168zM60 144h140v28h-140zM312 144h140v28h-140zM60 172h56v28h-56zM396 172h56v28h-56zM60 200h84v28h-84zM368 200h84v28h-84zM60 228h112v28h-112zM228 228h56v28h-56zM340 228h112v28h-112zM60 256h112v28h-112zM228 256h56v28h-56zM340 256h112v28h-112zM60 284h84v28h-84zM368 284h84v28h-84zM60 312h56v28h-56zM396 312h56v28h-56zM60 340h140v28h-140zM312 340h140v28h-140zM60 368h168v28h-168zM284 368h168v28h-168zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_32

install_new_file "icons/arcade/hexciri-models-tencent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_33'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="88 60 364 364" shape-rendering="crispEdges">
  <title>Tencent</title>
  <desc>Tencent's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM228 144h112v28h-112zM144 172h224v28h-224zM172 200h224v28h-224zM228 228h112v28h-112zM200 256h84v28h-84zM200 284h56v28h-56zM172 312h84v28h-84zM172 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_33

install_new_file "icons/arcade/hexciri-models-tencent.svg.tpl" 644 <<'HEXCIRI_EOF_165_34'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Tencent</title>
  <desc>Tencent's mark in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM228 144h112v28h-112zM144 172h224v28h-224zM172 200h224v28h-224zM228 228h112v28h-112zM200 256h84v28h-84zM200 284h56v28h-56zM172 312h84v28h-84zM172 340h56v28h-56z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h168v28h-168zM284 116h168v28h-168zM60 144h168v28h-168zM340 144h112v28h-112zM60 172h84v28h-84zM368 172h84v28h-84zM60 200h112v28h-112zM396 200h56v28h-56zM60 228h168v28h-168zM340 228h112v28h-112zM60 256h140v28h-140zM284 256h168v28h-168zM60 284h140v28h-140zM256 284h196v28h-196zM60 312h112v28h-112zM256 312h196v28h-196zM60 340h112v28h-112zM228 340h224v28h-224zM60 368h392v28h-392zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_34

install_new_file "icons/arcade/hexciri-models-thinkingmachines-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_35'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Thinking Machines</title>
  <desc>Thinking Machines' mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 116h112v28h-112zM200 144h112v28h-112zM228 172h84v28h-84zM116 200h84v28h-84zM256 200h140v28h-140zM116 228h112v28h-112zM284 228h112v28h-112zM116 256h112v28h-112zM284 256h112v28h-112zM116 284h140v28h-140zM312 284h84v28h-84zM200 312h84v28h-84zM200 340h112v28h-112zM200 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_35

install_new_file "icons/arcade/hexciri-models-thinkingmachines.svg.tpl" 644 <<'HEXCIRI_EOF_165_36'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Thinking Machines</title>
  <desc>Thinking Machines' mark in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 116h112v28h-112zM200 144h112v28h-112zM228 172h84v28h-84zM116 200h84v28h-84zM256 200h140v28h-140zM116 228h112v28h-112zM284 228h112v28h-112zM116 256h112v28h-112zM284 256h112v28h-112zM116 284h140v28h-140zM312 284h84v28h-84zM200 312h84v28h-84zM200 340h112v28h-112zM200 368h112v28h-112z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h140v28h-140zM312 116h140v28h-140zM60 144h140v28h-140zM312 144h140v28h-140zM60 172h168v28h-168zM312 172h140v28h-140zM60 200h56v28h-56zM200 200h56v28h-56zM396 200h56v28h-56zM60 228h56v28h-56zM228 228h56v28h-56zM396 228h56v28h-56zM60 256h56v28h-56zM228 256h56v28h-56zM396 256h56v28h-56zM60 284h56v28h-56zM256 284h56v28h-56zM396 284h56v28h-56zM60 312h140v28h-140zM284 312h168v28h-168zM60 340h140v28h-140zM312 340h140v28h-140zM60 368h140v28h-140zM312 368h140v28h-140zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_36

install_new_file "icons/arcade/hexciri-models-zai-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_37'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Z.ai</title>
  <desc>Z.ai's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 144h112v28h-112zM284 144h112v28h-112zM116 172h84v28h-84zM256 172h84v28h-84zM228 200h84v28h-84zM200 228h84v28h-84zM172 256h84v28h-84zM144 284h84v28h-84zM116 312h84v28h-84zM256 312h84v28h-84zM116 340h112v28h-112zM284 340h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_37

install_new_file "icons/arcade/hexciri-models-zai.svg.tpl" 644 <<'HEXCIRI_EOF_165_38'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Z.ai</title>
  <desc>Z.ai's mark in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 144h112v28h-112zM284 144h112v28h-112zM116 172h84v28h-84zM256 172h84v28h-84zM228 200h84v28h-84zM200 228h84v28h-84zM172 256h84v28h-84zM144 284h84v28h-84zM116 312h84v28h-84zM256 312h84v28h-84zM116 340h112v28h-112zM284 340h112v28h-112z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h392v28h-392zM60 144h56v28h-56zM228 144h56v28h-56zM396 144h56v28h-56zM60 172h56v28h-56zM200 172h56v28h-56zM340 172h112v28h-112zM60 200h168v28h-168zM312 200h140v28h-140zM60 228h140v28h-140zM284 228h168v28h-168zM60 256h112v28h-112zM256 256h196v28h-196zM60 284h84v28h-84zM228 284h224v28h-224zM60 312h56v28h-56zM200 312h56v28h-56zM340 312h112v28h-112zM60 340h56v28h-56zM228 340h56v28h-56zM396 340h56v28h-56zM60 368h392v28h-392zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_38

install_new_file "icons/arcade/kitty.svg.tpl" 644 <<'HEXCIRI_EOF_165_39'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Kitty</title>
  <desc>Kitty in pixels, in a terminal window.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h56v28h-56zM312 116h56v28h-56zM144 144h84v28h-84zM284 144h84v28h-84zM144 172h224v28h-224zM116 200h84v28h-84zM228 200h56v28h-56zM312 200h84v28h-84zM144 228h224v28h-224zM172 256h168v28h-168zM172 284h56v28h-56zM284 284h56v28h-56zM172 312h168v28h-168zM172 340h168v28h-168z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M60 88h392v28h-392zM60 116h84v28h-84zM200 116h112v28h-112zM368 116h84v28h-84zM60 144h84v28h-84zM228 144h56v28h-56zM368 144h84v28h-84zM60 172h84v28h-84zM368 172h84v28h-84zM60 200h56v28h-56zM200 200h28v28h-28zM284 200h28v28h-28zM396 200h56v28h-56zM60 228h84v28h-84zM368 228h84v28h-84zM60 256h112v28h-112zM340 256h112v28h-112zM60 284h112v28h-112zM228 284h56v28h-56zM340 284h112v28h-112zM60 312h112v28h-112zM340 312h112v28h-112zM60 340h112v28h-112zM340 340h112v28h-112zM60 368h392v28h-392zM60 396h392v28h-392z"/>
  <path fill="{{ icon_edge }}" stroke="{{ icon_edge }}" d="M32 60h448v28h-448zM32 88h28v28h-28zM452 88h28v28h-28zM32 116h28v28h-28zM452 116h28v28h-28zM32 144h28v28h-28zM452 144h28v28h-28zM32 172h28v28h-28zM452 172h28v28h-28zM32 200h28v28h-28zM452 200h28v28h-28zM32 228h28v28h-28zM452 228h28v28h-28zM32 256h28v28h-28zM452 256h28v28h-28zM32 284h28v28h-28zM452 284h28v28h-28zM32 312h28v28h-28zM452 312h28v28h-28zM32 340h28v28h-28zM452 340h28v28h-28zM32 368h28v28h-28zM452 368h28v28h-28zM32 396h28v28h-28zM452 396h28v28h-28zM32 424h448v28h-448z"/>
</svg>
HEXCIRI_EOF_165_39

install_new_file "icons/arcade/libreoffice-base.svg.tpl" 644 <<'HEXCIRI_EOF_165_40'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>LibreOffice Base</title>
  <desc>LibreOffice Base's database cylinder on a page in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M88 60h336v28h-336zM88 88h336v28h-336zM88 116h84v28h-84zM340 116h84v28h-84zM88 144h56v28h-56zM368 144h56v28h-56zM88 172h84v28h-84zM340 172h84v28h-84zM88 200h56v28h-56zM368 200h56v28h-56zM88 228h336v28h-336zM88 256h56v28h-56zM368 256h56v28h-56zM88 284h56v28h-56zM368 284h56v28h-56zM88 312h336v28h-336zM88 340h56v28h-56zM368 340h56v28h-56zM88 368h84v28h-84zM340 368h84v28h-84zM88 396h336v28h-336z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M172 116h168v28h-168zM144 144h224v28h-224z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 172h168v28h-168zM144 200h224v28h-224zM144 256h224v28h-224zM144 284h224v28h-224zM144 340h224v28h-224zM172 368h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_40

install_new_file "icons/arcade/libreoffice-draw.svg.tpl" 644 <<'HEXCIRI_EOF_165_41'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>LibreOffice Draw</title>
  <desc>LibreOffice Draw's geometric shapes on a page in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M88 60h336v28h-336zM88 88h84v28h-84zM284 88h140v28h-140zM88 116h56v28h-56zM312 116h112v28h-112zM88 144h56v28h-56zM312 144h112v28h-112zM88 172h56v28h-56zM396 172h28v28h-28zM88 200h84v28h-84zM396 200h28v28h-28zM88 228h84v28h-84zM396 228h28v28h-28zM88 256h56v28h-56zM396 256h28v28h-28zM88 284h28v28h-28zM396 284h28v28h-28zM88 312h28v28h-28zM340 312h84v28h-84zM88 340h336v28h-336zM88 368h336v28h-336zM88 396h336v28h-336z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 88h112v28h-112zM144 116h168v28h-168zM144 144h168v28h-168zM144 172h168v28h-168zM172 200h28v28h-28zM256 200h28v28h-28z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M312 172h84v28h-84zM284 200h112v28h-112zM284 228h112v28h-112zM312 256h84v28h-84zM340 284h56v28h-56z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M200 200h56v28h-56zM172 228h112v28h-112zM144 256h168v28h-168zM116 284h224v28h-224zM116 312h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_41

install_new_file "icons/arcade/libreoffice-math.svg.tpl" 644 <<'HEXCIRI_EOF_165_42'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>LibreOffice Math</title>
  <desc>LibreOffice Math's square root on a page in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M88 60h336v28h-336zM88 88h336v28h-336zM88 116h196v28h-196zM396 116h28v28h-28zM88 144h168v28h-168zM284 144h140v28h-140zM88 172h168v28h-168zM284 172h28v28h-28zM340 172h28v28h-28zM396 172h28v28h-28zM88 200h84v28h-84zM228 200h28v28h-28zM284 200h56v28h-56zM368 200h56v28h-56zM88 228h112v28h-112zM256 228h56v28h-56zM340 228h28v28h-28zM396 228h28v28h-28zM88 256h140v28h-140zM284 256h140v28h-140zM88 284h336v28h-336zM88 312h84v28h-84zM340 312h84v28h-84zM88 340h336v28h-336zM88 368h336v28h-336zM88 396h336v28h-336z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M284 116h112v28h-112zM256 144h28v28h-28zM256 172h28v28h-28zM172 200h56v28h-56zM256 200h28v28h-28zM200 228h56v28h-56zM228 256h56v28h-56z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M312 172h28v28h-28zM368 172h28v28h-28zM340 200h28v28h-28zM312 228h28v28h-28zM368 228h28v28h-28z"/>
  <path fill="{{ icon_ink }}" stroke="{{ icon_ink }}" d="M172 312h168v28h-168z"/>
</svg>
HEXCIRI_EOF_165_42

install_new_file "icons/arcade/libreoffice-startcenter.svg.tpl" 644 <<'HEXCIRI_EOF_165_43'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>LibreOffice</title>
  <desc>LibreOffice's page with suite tiles in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_paper }}" stroke="{{ icon_paper }}" d="M88 60h252v28h-252zM88 88h252v28h-252zM88 116h252v28h-252zM88 144h252v28h-252zM88 172h364v28h-364zM88 200h84v28h-84zM284 200h28v28h-28zM424 200h28v28h-28zM88 228h84v28h-84zM284 228h28v28h-28zM424 228h28v28h-28zM88 256h84v28h-84zM284 256h28v28h-28zM424 256h28v28h-28zM88 284h364v28h-364zM88 312h84v28h-84zM284 312h28v28h-28zM424 312h28v28h-28zM88 340h84v28h-84zM284 340h28v28h-28zM424 340h28v28h-28zM88 368h84v28h-84zM284 368h28v28h-28zM424 368h28v28h-28zM88 396h364v28h-364z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M340 60h28v28h-28zM340 88h56v28h-56zM340 116h84v28h-84zM340 144h112v28h-112zM172 200h112v28h-112zM172 228h112v28h-112zM172 256h112v28h-112z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M312 200h112v28h-112zM312 228h112v28h-112zM312 256h112v28h-112z"/>
  <path fill="{{ icon_body }}" stroke="{{ icon_body }}" d="M172 312h112v28h-112zM172 340h112v28h-112zM172 368h112v28h-112z"/>
  <path fill="{{ icon_ink }}" stroke="{{ icon_ink }}" d="M312 312h112v28h-112zM312 340h112v28h-112zM312 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_43

install_new_file "icons/arcade/lmstudio-bin.svg.tpl" 644 <<'HEXCIRI_EOF_165_44'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>LM Studio</title>
  <desc>LM Studio's mark in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 88h280v28h-280zM88 116h336v28h-336zM88 144h56v28h-56zM368 144h56v28h-56zM88 172h56v28h-56zM200 172h112v28h-112zM368 172h56v28h-56zM88 200h56v28h-56zM368 200h56v28h-56zM88 228h56v28h-56zM172 228h140v28h-140zM368 228h56v28h-56zM88 256h56v28h-56zM368 256h56v28h-56zM88 284h56v28h-56zM200 284h140v28h-140zM368 284h56v28h-56zM88 312h56v28h-56zM368 312h56v28h-56zM88 340h56v28h-56zM228 340h112v28h-112zM368 340h56v28h-56zM88 368h336v28h-336zM116 396h280v28h-280z"/>
</svg>
HEXCIRI_EOF_165_44

install_new_file "icons/arcade/microsoft-edge.svg.tpl" 644 <<'HEXCIRI_EOF_165_45'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft Edge</title>
  <desc>Microsoft Edge in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 88h56v28h-56zM172 116h196v28h-196zM144 144h252v28h-252zM228 172h168v28h-168zM116 200h112v28h-112zM284 200h140v28h-140zM88 228h140v28h-140zM284 228h140v28h-140zM88 256h112v28h-112zM284 256h112v28h-112zM116 284h112v28h-112zM284 284h84v28h-84zM116 312h56v28h-56zM200 312h56v28h-56zM144 340h224v28h-224zM172 368h28v28h-28zM228 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_45

install_new_file "icons/arcade/microsoft-excel.svg.tpl" 644 <<'HEXCIRI_EOF_165_46'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft Excel</title>
  <desc>Microsoft Excel in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 116h224v28h-224zM172 144h28v28h-28zM284 144h28v28h-28zM396 144h28v28h-28zM116 172h308v28h-308zM88 200h168v28h-168zM284 200h28v28h-28zM396 200h28v28h-28zM88 228h56v28h-56zM200 228h112v28h-112zM368 228h56v28h-56zM88 256h84v28h-84zM200 256h112v28h-112zM368 256h56v28h-56zM88 284h168v28h-168zM284 284h28v28h-28zM396 284h28v28h-28zM116 312h308v28h-308zM172 340h28v28h-28zM284 340h28v28h-28zM396 340h28v28h-28zM172 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_46

install_new_file "icons/arcade/microsoft-onedrive.svg.tpl" 644 <<'HEXCIRI_EOF_165_47'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft OneDrive</title>
  <desc>Microsoft OneDrive in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h84v28h-84zM172 172h56v28h-56zM284 172h56v28h-56zM116 200h112v28h-112zM312 200h56v28h-56zM88 228h56v28h-56zM228 228h168v28h-168zM88 256h28v28h-28zM228 256h112v28h-112zM396 256h28v28h-28zM88 284h28v28h-28zM172 284h56v28h-56zM312 284h56v28h-56zM396 284h28v28h-28zM116 312h56v28h-56zM368 312h56v28h-56zM144 340h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_47

install_new_file "icons/arcade/microsoft-outlook.svg.tpl" 644 <<'HEXCIRI_EOF_165_48'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft Outlook</title>
  <desc>Microsoft Outlook in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 116h196v28h-196zM200 144h84v28h-84zM312 144h28v28h-28zM368 144h28v28h-28zM116 172h280v28h-280zM88 200h84v28h-84zM200 200h84v28h-84zM312 200h28v28h-28zM368 200h28v28h-28zM88 228h56v28h-56zM172 228h28v28h-28zM228 228h56v28h-56zM312 228h28v28h-28zM368 228h28v28h-28zM88 256h56v28h-56zM172 256h28v28h-28zM228 256h56v28h-56zM312 256h112v28h-112zM88 284h84v28h-84zM200 284h84v28h-84zM312 284h56v28h-56zM396 284h28v28h-28zM116 312h140v28h-140zM284 312h56v28h-56zM396 312h28v28h-28zM172 340h28v28h-28zM312 340h112v28h-112zM172 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_48

install_new_file "icons/arcade/microsoft-powerpoint.svg.tpl" 644 <<'HEXCIRI_EOF_165_49'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft PowerPoint</title>
  <desc>Microsoft PowerPoint in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h112v28h-112zM172 144h56v28h-56zM256 144h28v28h-28zM340 144h28v28h-28zM116 172h168v28h-168zM368 172h28v28h-28zM88 200h56v28h-56zM200 200h84v28h-84zM368 200h28v28h-28zM88 228h56v28h-56zM228 228h84v28h-84zM368 228h56v28h-56zM88 256h56v28h-56zM172 256h84v28h-84zM368 256h56v28h-56zM88 284h168v28h-168zM368 284h28v28h-28zM116 312h140v28h-140zM368 312h28v28h-28zM172 340h56v28h-56zM312 340h56v28h-56zM228 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_49

install_new_file "icons/arcade/microsoft-teams.svg.tpl" 644 <<'HEXCIRI_EOF_165_50'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft Teams</title>
  <desc>Microsoft Teams in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h84v28h-84zM228 144h28v28h-28zM284 144h28v28h-28zM340 144h56v28h-56zM116 172h168v28h-168zM340 172h56v28h-56zM88 200h56v28h-56zM200 200h196v28h-196zM88 228h84v28h-84zM200 228h56v28h-56zM312 228h28v28h-28zM368 228h56v28h-56zM88 256h84v28h-84zM200 256h56v28h-56zM312 256h28v28h-28zM396 256h28v28h-28zM88 284h168v28h-168zM312 284h28v28h-28zM396 284h28v28h-28zM116 312h140v28h-140zM312 312h84v28h-84zM200 340h28v28h-28zM312 340h56v28h-56zM200 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_50

install_new_file "icons/arcade/microsoft-word.svg.tpl" 644 <<'HEXCIRI_EOF_165_51'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Microsoft Word</title>
  <desc>Microsoft Word in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 116h224v28h-224zM172 144h28v28h-28zM396 144h28v28h-28zM116 172h308v28h-308zM88 200h168v28h-168zM396 200h28v28h-28zM88 228h56v28h-56zM228 228h56v28h-56zM368 228h56v28h-56zM88 256h56v28h-56zM172 256h28v28h-28zM228 256h56v28h-56zM368 256h56v28h-56zM88 284h168v28h-168zM396 284h28v28h-28zM116 312h308v28h-308zM172 340h28v28h-28zM396 340h28v28h-28zM172 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_165_51

install_new_file "icons/arcade/minecraft-launcher.svg.tpl" 644 <<'HEXCIRI_EOF_165_52'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Minecraft</title>
  <desc>A Minecraft grass block in pixels.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M200 60h112v28h-112zM144 88h224v28h-224zM88 116h336v28h-336zM60 144h392v28h-392zM60 172h112v28h-112zM200 172h140v28h-140zM368 172h84v28h-84zM60 200h28v28h-28zM144 200h84v28h-84zM284 200h84v28h-84zM424 200h28v28h-28zM172 228h56v28h-56zM284 228h56v28h-56zM228 256h56v28h-56z"/>
  <path fill="{{ icon_shadow }}" stroke="{{ icon_shadow }}" d="M172 172h28v28h-28zM340 172h28v28h-28zM368 200h56v28h-56zM340 228h112v28h-112zM284 256h168v28h-168zM256 284h196v28h-196zM256 312h196v28h-196zM256 340h168v28h-168zM256 368h112v28h-112zM256 396h56v28h-56z"/>
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M88 200h56v28h-56zM228 200h56v28h-56zM60 228h112v28h-112zM228 228h56v28h-56zM60 256h168v28h-168zM60 284h196v28h-196zM60 312h196v28h-196zM88 340h168v28h-168zM144 368h112v28h-112zM200 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_52

install_new_file "icons/arcade/net.lutris.Lutris.svg.tpl" 644 <<'HEXCIRI_EOF_165_53'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Lutris</title>
  <desc>Lutris in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h112v28h-112zM144 116h252v28h-252zM116 144h140v28h-140zM340 144h56v28h-56zM116 172h84v28h-84zM88 200h280v28h-280zM88 228h84v28h-84zM200 228h196v28h-196zM88 256h56v28h-56zM172 256h224v28h-224zM88 284h56v28h-56zM172 284h224v28h-224zM116 312h56v28h-56zM200 312h196v28h-196zM116 340h252v28h-252zM144 368h196v28h-196zM200 396h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_53

install_new_file "icons/arcade/openclaw.svg.tpl" 644 <<'HEXCIRI_EOF_165_54'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>OpenClaw</title>
  <desc>OpenClaw's mascot in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 116h168v28h-168zM144 144h224v28h-224zM116 172h56v28h-56zM200 172h28v28h-28zM284 172h28v28h-28zM340 172h56v28h-56zM116 200h280v28h-280zM88 228h336v28h-336zM88 256h336v28h-336zM116 284h280v28h-280zM144 312h224v28h-224zM172 340h168v28h-168zM200 368h28v28h-28zM284 368h28v28h-28zM200 396h28v28h-28zM284 396h28v28h-28z"/>
</svg>
HEXCIRI_EOF_165_54

install_new_file "icons/arcade/org.ladybird.Ladybird.svg.tpl" 644 <<'HEXCIRI_EOF_165_55'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Ladybird</title>
  <desc>Ladybird in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 60h28v28h-28zM340 60h28v28h-28zM172 88h28v28h-28zM312 88h28v28h-28zM172 116h168v28h-168zM144 144h224v28h-224zM88 172h28v28h-28zM172 172h168v28h-168zM396 172h28v28h-28zM116 200h112v28h-112zM284 200h112v28h-112zM88 228h56v28h-56zM172 228h56v28h-56zM284 228h56v28h-56zM368 228h56v28h-56zM88 256h140v28h-140zM284 256h140v28h-140zM60 284h168v28h-168zM284 284h168v28h-168zM88 312h56v28h-56zM172 312h56v28h-56zM284 312h56v28h-56zM368 312h56v28h-56zM88 340h140v28h-140zM284 340h140v28h-140zM116 368h112v28h-112zM284 368h112v28h-112zM144 396h84v28h-84zM284 396h84v28h-84zM172 424h56v28h-56zM284 424h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_55

install_new_file "icons/arcade/perplexity.svg.tpl" 644 <<'HEXCIRI_EOF_165_56'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Perplexity</title>
  <desc>Perplexity's mark in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 88h28v28h-28zM228 88h56v28h-56zM340 88h28v28h-28zM144 116h56v28h-56zM228 116h56v28h-56zM312 116h56v28h-56zM144 144h224v28h-224zM116 172h28v28h-28zM172 172h56v28h-56zM284 172h56v28h-56zM368 172h28v28h-28zM88 200h336v28h-336zM88 228h28v28h-28zM172 228h28v28h-28zM228 228h84v28h-84zM340 228h28v28h-28zM396 228h28v28h-28zM88 256h28v28h-28zM172 256h28v28h-28zM228 256h84v28h-84zM340 256h28v28h-28zM396 256h28v28h-28zM88 284h336v28h-336zM116 312h28v28h-28zM172 312h56v28h-56zM284 312h56v28h-56zM368 312h28v28h-28zM144 340h56v28h-56zM228 340h56v28h-56zM312 340h56v28h-56zM144 368h28v28h-28zM228 368h56v28h-56zM340 368h28v28h-28zM228 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_56

install_new_file "icons/arcade/steam.svg.tpl" 644 <<'HEXCIRI_EOF_165_57'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Steam</title>
  <desc>Steam in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 88h56v28h-56zM172 116h168v28h-168zM144 144h224v28h-224zM116 172h140v28h-140zM340 172h56v28h-56zM88 200h168v28h-168zM368 200h28v28h-28zM116 228h112v28h-112zM368 228h56v28h-56zM144 256h56v28h-56zM312 256h112v28h-112zM284 284h112v28h-112zM116 312h56v28h-56zM228 312h168v28h-168zM144 340h224v28h-224zM172 368h168v28h-168zM228 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_57

install_new_file "icons/arcade/sublime-text.svg.tpl" 644 <<'HEXCIRI_EOF_165_58'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Sublime Text</title>
  <desc>Sublime Text in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M256 116h112v28h-112zM172 144h196v28h-196zM144 172h224v28h-224zM144 200h168v28h-168zM144 228h224v28h-224zM144 256h224v28h-224zM200 284h168v28h-168zM144 312h224v28h-224zM144 340h196v28h-196zM144 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_58

install_new_file "icons/arcade/t3code.svg.tpl" 644 <<'HEXCIRI_EOF_165_59'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>T3 Code</title>
  <desc>T3 Code's mark in pixels, on its own.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M88 144h140v28h-140zM284 144h140v28h-140zM88 172h140v28h-140zM284 172h140v28h-140zM144 200h56v28h-56zM368 200h56v28h-56zM144 228h56v28h-56zM312 228h112v28h-112zM144 256h56v28h-56zM312 256h112v28h-112zM144 284h56v28h-56zM368 284h56v28h-56zM144 312h56v28h-56zM284 312h140v28h-140zM144 340h56v28h-56zM284 340h140v28h-140z"/>
</svg>
HEXCIRI_EOF_165_59

install_new_file "icons/arcade/vscode.svg.tpl" 644 <<'HEXCIRI_EOF_165_60'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Visual Studio Code</title>
  <desc>Visual Studio Code in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M284 116h112v28h-112zM256 144h168v28h-168zM116 172h28v28h-28zM228 172h196v28h-196zM116 200h168v28h-168zM340 200h84v28h-84zM144 228h112v28h-112zM340 228h84v28h-84zM144 256h112v28h-112zM340 256h84v28h-84zM116 284h168v28h-168zM340 284h84v28h-84zM116 312h28v28h-28zM228 312h196v28h-196zM256 340h168v28h-168zM284 368h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_60

install_new_file "icons/arcade/windows.svg.tpl" 644 <<'HEXCIRI_EOF_165_61'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Windows</title>
  <desc>Windows in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M88 88h140v28h-140zM284 88h140v28h-140zM88 116h140v28h-140zM284 116h140v28h-140zM88 144h140v28h-140zM284 144h140v28h-140zM88 172h140v28h-140zM284 172h140v28h-140zM88 200h140v28h-140zM284 200h140v28h-140zM88 284h140v28h-140zM284 284h140v28h-140zM88 312h140v28h-140zM284 312h140v28h-140zM88 340h140v28h-140zM284 340h140v28h-140zM88 368h140v28h-140zM284 368h140v28h-140zM88 396h140v28h-140zM284 396h140v28h-140z"/>
</svg>
HEXCIRI_EOF_165_61

install_new_file "icons/arcade/xbox-cloud-gaming.svg.tpl" 644 <<'HEXCIRI_EOF_165_62'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Xbox Cloud Gaming</title>
  <desc>Xbox Cloud Gaming in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h112v28h-112zM200 116h112v28h-112zM144 144h28v28h-28zM340 144h28v28h-28zM116 172h84v28h-84zM312 172h84v28h-84zM116 200h84v28h-84zM312 200h84v28h-84zM88 228h84v28h-84zM228 228h56v28h-56zM340 228h84v28h-84zM88 256h56v28h-56zM200 256h112v28h-112zM368 256h56v28h-56zM116 284h28v28h-28zM172 284h168v28h-168zM368 284h28v28h-28zM116 312h28v28h-28zM172 312h168v28h-168zM368 312h28v28h-28zM144 340h224v28h-224zM172 368h168v28h-168zM228 396h56v28h-56z"/>
</svg>
HEXCIRI_EOF_165_62

install_new_file "icons/arcade/zed.svg.tpl" 644 <<'HEXCIRI_EOF_165_63'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Zed</title>
  <desc>Zed in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M88 60h336v28h-336zM88 88h336v28h-336zM88 116h56v28h-56zM368 116h56v28h-56zM88 144h56v28h-56zM200 144h140v28h-140zM368 144h56v28h-56zM88 172h56v28h-56zM284 172h56v28h-56zM368 172h56v28h-56zM88 200h56v28h-56zM256 200h56v28h-56zM368 200h56v28h-56zM88 228h56v28h-56zM228 228h56v28h-56zM368 228h56v28h-56zM88 256h56v28h-56zM200 256h56v28h-56zM368 256h56v28h-56zM88 284h56v28h-56zM172 284h56v28h-56zM368 284h56v28h-56zM88 312h56v28h-56zM172 312h140v28h-140zM368 312h56v28h-56zM88 340h56v28h-56zM368 340h56v28h-56zM88 368h336v28h-336zM88 396h336v28h-336z"/>
</svg>
HEXCIRI_EOF_165_63

install_new_file "icons/arcade/zen-browser.svg.tpl" 644 <<'HEXCIRI_EOF_165_64'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512" shape-rendering="crispEdges">
  <title>Zen Browser</title>
  <desc>Zen Browser in pixels, in the theme's colors.</desc>
  <!-- A 16 by 16 grid of 28 unit pixels. Each color is one path of rectangles,
       with a hairline stroke of its own so no seam shows between neighbors. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M200 88h112v28h-112zM144 116h224v28h-224zM116 144h56v28h-56zM228 144h56v28h-56zM340 144h56v28h-56zM116 172h28v28h-28zM172 172h56v28h-56zM284 172h56v28h-56zM368 172h28v28h-28zM88 200h56v28h-56zM172 200h28v28h-28zM312 200h28v28h-28zM368 200h56v28h-56zM88 228h84v28h-84zM340 228h84v28h-84zM88 256h84v28h-84zM340 256h84v28h-84zM88 284h56v28h-56zM172 284h28v28h-28zM312 284h28v28h-28zM368 284h56v28h-56zM116 312h28v28h-28zM172 312h56v28h-56zM284 312h56v28h-56zM368 312h28v28h-28zM116 340h56v28h-56zM228 340h56v28h-56zM340 340h56v28h-56zM144 368h224v28h-224zM200 396h112v28h-112z"/>
</svg>
HEXCIRI_EOF_165_64

step "Staging papercraft icons (upstream, renamed)"
install_new_file "icons/papercraft/Alacritty.svg.tpl" 644 <<'HEXCIRI_EOF_165_65'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Alacritty</title>
  <desc>Alacritty's flame A in a dark terminal window, as Foot and Ghostty, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="m10.065 0-8.57 21.269h3.595l6.91-16.244 6.91 16.244h3.594l-8.57-21.269zm1.935 9.935c-0.76666 1.8547-1.5334 3.7094-2.298 5.565 1.475 4.54 1.475 4.54 2.298 8.5 0.823-3.96 0.823-3.96 2.297-8.5-0.76637-1.8547-1.5315-3.7099-2.297-5.565z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The terminal; one hard shadow, as Hype's slides. -->
    <rect x="84" y="84" width="344" height="344" rx="26" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="84" y="84" width="344" height="344" rx="26" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(136 136) scale(10)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.8)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_65

install_new_file "icons/papercraft/LimineSnapperSync.svg.tpl" 644 <<'HEXCIRI_EOF_165_66'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Limine Snapper Restore</title>
  <desc>A dark snapshot plate with a counter-clockwise restore arrow in the main color and a clock hand in the highlight, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The plate; one hard shadow, as Hype's slides. -->
    <rect x="84" y="84" width="344" height="344" rx="54" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="84" y="84" width="344" height="344" rx="54" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Restore arc and arrowhead. -->
    <g fill="none" stroke="{{ icon_shadow }}" stroke-width="34" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 8)">
      <path d="M164 218A102 102 0 1 1 174 316"/>
      <path d="M148 156V224H216"/>
    </g>
    <g fill="none" stroke="url(#main)" stroke-width="34" stroke-linecap="round" stroke-linejoin="round">
      <path d="M164 218A102 102 0 1 1 174 316"/>
      <path d="M148 156V224H216"/>
    </g>
    <!-- Clock hands in highlight. -->
    <path d="M256 204V260L298 286" fill="none" stroke="{{ icon_shadow }}" stroke-width="26" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 6)"/>
    <path d="M256 204V260L298 286" fill="none" stroke="{{ icon_mark }}" stroke-width="26" stroke-linecap="round" stroke-linejoin="round"/>
  </g>
</svg>
HEXCIRI_EOF_165_66

install_new_file "icons/papercraft/ai.opencode.svg.tpl" 644 <<'HEXCIRI_EOF_165_67'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>OpenCode</title>
  <desc>OpenCode's mark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M16.195 5.695H7.805V18.305H16.195ZM20.391 22.5H3.609V1.5H20.391Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(69.7143 69.7143) scale(15.5238)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5153)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_67

install_new_file "icons/papercraft/amp-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_68'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Amp Desktop</title>
  <desc>Amp's mark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M6.211 1.5H17.789Q19.781 1.547 21.117 2.883Q22.453 4.219 22.5 6.211V17.789Q22.453 19.781 21.117 21.117Q19.781 22.453 17.789 22.5H6.211Q4.219 22.453 2.883 21.117Q1.547 19.781 1.5 17.789V6.211Q1.547 4.219 2.883 2.883Q4.219 1.547 6.211 1.5ZM17.555 8.859Q16.406 8.859 15.68 9.516L15.773 9H14.977L13.969 15.914L13.945 16.008H14.742L14.766 15.938L15.164 13.195Q15.445 13.734 15.961 14.016Q16.57 14.344 17.391 14.344Q18.586 14.32 19.359 13.523Q20.109 12.75 20.133 11.461Q20.109 10.266 19.383 9.562Q18.633 8.883 17.555 8.859ZM6.562 8.883Q5.367 8.883 4.617 9.68Q3.844 10.477 3.82 11.742Q3.844 12.961 4.57 13.641Q5.32 14.344 6.422 14.344Q7.547 14.344 8.273 13.688L8.203 14.203H9V14.133L9.75 9H8.953V9.07L8.812 10.031Q8.508 9.492 8.016 9.211Q7.383 8.859 6.562 8.883ZM10.57 14.133 11.32 9H10.547L10.523 9.07L9.773 14.203H10.57ZM12 14.133 12.75 9H11.953V9.07L11.203 14.203H12ZM14.18 9H13.383L13.359 9.07L12.633 14.203H13.406L13.43 14.133ZM6.633 9.562Q7.5 9.562 8.039 10.102Q8.555 10.617 8.578 11.508Q8.555 12.422 8.016 13.031Q7.477 13.641 6.562 13.664Q5.602 13.641 5.109 13.078Q4.641 12.516 4.641 11.719Q4.641 10.781 5.18 10.195Q5.719 9.586 6.633 9.562ZM17.391 9.539Q18.375 9.586 18.844 10.148Q19.312 10.711 19.312 11.508Q19.312 12.422 18.773 13.031Q18.234 13.641 17.32 13.641Q16.453 13.641 15.938 13.102Q15.398 12.586 15.375 11.719Q15.398 10.781 15.938 10.172Q16.477 9.562 17.391 9.539Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(76 76) scale(15)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5333)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_68

install_new_file "icons/papercraft/antigravity.svg.tpl" 644 <<'HEXCIRI_EOF_165_69'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Antigravity</title>
  <desc>Antigravity's arch on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M17.414 17.836Q16.523 16.523 15.844 15.305Q15.188 14.086 14.344 13.289Q13.477 12.492 12.07 12.469Q10.641 12.492 9.797 13.289Q8.953 14.086 8.297 15.305Q7.617 16.523 6.727 17.836Q5.836 19.148 4.312 20.227Q3.891 20.531 3.445 20.602Q3 20.672 2.695 20.531Q2.414 20.367 2.461 19.992Q2.508 19.617 3.094 19.031Q3.938 18.211 4.523 17.109Q5.133 16.008 5.602 14.719Q6.047 13.43 6.445 12.07Q6.82 10.711 7.195 9.398Q7.547 8.086 7.992 6.914Q8.414 5.766 8.977 4.875Q9.539 3.984 10.289 3.492Q11.039 2.977 12.07 2.977Q13.078 2.977 13.852 3.492Q14.602 3.984 15.164 4.875Q15.727 5.766 16.148 6.914Q16.57 8.086 16.945 9.398Q17.32 10.711 17.695 12.07Q18.07 13.43 18.539 14.719Q18.984 16.008 19.594 17.109Q20.203 18.211 21.023 19.031Q21.562 19.57 21.609 19.945Q21.656 20.32 21.375 20.484Q21.094 20.648 20.672 20.578Q20.25 20.531 19.828 20.227Q18.305 19.148 17.414 17.836Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(42.878 47.439) scale(17.6911)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.4522)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_69

install_new_file "icons/papercraft/battle-net.svg.tpl" 644 <<'HEXCIRI_EOF_165_70'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Battle.net</title>
  <desc>Battle.net's swirl on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M18.94 8.296C15.9 6.892 11.534 6 7.426 6.332c.206-1.36.714-2.308 1.548-2.508 1.148-.275 2.4.48 3.594 1.854.782.102 1.71.28 2.355.429C12.747 2.013 9.828-.282 7.607.565c-1.688.644-2.553 2.97-2.448 6.094-2.2.468-3.915 1.3-5.013 2.495-.056.065-.181.227-.137.305.034.058.146-.008.194-.04 1.274-.89 2.904-1.373 5.027-1.676.303 3.333 1.713 7.56 4.055 10.952-1.28.502-2.356.536-2.946-.087-.812-.856-.784-2.318-.19-4.04a26.764 26.764 0 0 1-.807-2.254c-2.459 3.934-2.986 7.61-1.143 9.11 1.402 1.14 3.847.725 6.502-.926 1.505 1.672 3.083 2.74 4.667 3.094.084.015.287.043.332-.034.034-.06-.08-.124-.131-.149-1.408-.657-2.64-1.828-3.964-3.515 2.735-1.929 5.691-5.263 7.457-8.988 1.076.86 1.64 1.773 1.398 2.595-.336 1.131-1.615 1.84-3.403 2.185a27.697 27.697 0 0 1-1.548 1.826c4.634.16 8.08-1.22 8.458-3.565.286-1.786-1.295-3.696-4.053-5.17.696-2.139.832-4.04.346-5.588-.029-.08-.106-.27-.196-.27-.068 0-.067.13-.063.187.135 1.547-.263 3.2-1.062 5.19zm-8.533 9.869c-1.96-3.145-3.09-6.849-3.082-10.594 3.702-.124 7.474.748 10.714 2.627-1.743 3.269-4.385 6.1-7.633 7.966h.001z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(83 83) scale(14.4167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5549)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_70

install_new_file "icons/papercraft/bitwarden.svg.tpl" 644 <<'HEXCIRI_EOF_165_71'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Bitwarden</title>
  <desc>Bitwarden's shield on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M21.722.296A.964.964 0 0 0 21.018 0H2.982a.959.959 0 0 0-.703.296.96.96 0 0 0-.297.702v12c0 .895.174 1.783.523 2.665.349.88.783 1.66 1.3 2.345.517.68 1.132 1.346 1.848 1.993a21.807 21.807 0 0 0 1.98 1.609c.605.427 1.235.83 1.893 1.212.657.381 1.125.638 1.4.772.276.134.5.241.664.311a.916.916 0 0 0 .814 0c.168-.073.389-.177.667-.311.275-.134.743-.394 1.401-.772a25.305 25.305 0 0 0 1.894-1.212A21.891 21.891 0 0 0 18.348 20c.716-.647 1.33-1.31 1.847-1.993s.949-1.463 1.3-2.345c.35-.879.524-1.767.524-2.665V1.001a.95.95 0 0 0-.297-.705zm-2.325 12.815c0 4.344-7.397 8.087-7.397 8.087V2.57h7.397v10.54z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(88 88) scale(14)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5714)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_71

install_new_file "icons/papercraft/brave-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_72'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Brave</title>
  <desc>Brave's lion on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M15.68 0l2.096 2.38s1.84-.512 2.709.358c.868.87 1.584 1.638 1.584 1.638l-.562 1.381.715 2.047s-2.104 7.98-2.35 8.955c-.486 1.919-.818 2.66-2.198 3.633-1.38.972-3.884 2.66-4.293 2.916-.409.256-.92.692-1.38.692-.46 0-.97-.436-1.38-.692a185.796 185.796 0 01-4.293-2.916c-1.38-.973-1.712-1.714-2.197-3.633-.247-.975-2.351-8.955-2.351-8.955l.715-2.047-.562-1.381s.716-.768 1.585-1.638c.868-.87 2.708-.358 2.708-.358L8.321 0h7.36zm-3.679 14.936c-.14 0-1.038.317-1.758.69-.72.373-1.242.637-1.409.742-.167.104-.065.301.087.409.152.107 2.194 1.69 2.393 1.866.198.175.489.464.687.464.198 0 .49-.29.688-.464.198-.175 2.24-1.759 2.392-1.866.152-.108.254-.305.087-.41-.167-.104-.689-.368-1.41-.741-.72-.373-1.617-.69-1.757-.69zm0-11.278s-.409.001-1.022.206-1.278.46-1.584.46c-.307 0-2.581-.434-2.581-.434S4.119 7.152 4.119 7.849c0 .697.339.881.68 1.243l2.02 2.149c.192.203.59.511.356 1.066-.235.555-.58 1.26-.196 1.977.384.716 1.042 1.194 1.464 1.115.421-.08 1.412-.598 1.776-.834.364-.237 1.518-1.19 1.518-1.554 0-.365-1.193-1.02-1.413-1.168-.22-.15-1.226-.725-1.247-.95-.02-.227-.012-.293.284-.851.297-.559.831-1.304.742-1.8-.089-.495-.95-.753-1.565-.986-.615-.232-1.799-.671-1.947-.74-.148-.068-.11-.133.339-.175.448-.043 1.719-.212 2.292-.052.573.16 1.552.403 1.632.532.079.13.149.134.067.579-.081.445-.5 2.581-.541 2.96-.04.38-.12.63.288.724.409.094 1.097.256 1.333.256s.924-.162 1.333-.256c.408-.093.329-.344.288-.723-.04-.38-.46-2.516-.541-2.961-.082-.445-.012-.45.067-.579.08-.129 1.059-.372 1.632-.532.573-.16 1.845.009 2.292.052.449.042.487.107.339.175-.148.069-1.332.508-1.947.74-.615.233-1.476.49-1.565.986-.09.496.445 1.241.742 1.8.297.558.304.624.284.85-.02.226-1.026.802-1.247.95-.22.15-1.413.804-1.413 1.169 0 .364 1.154 1.317 1.518 1.554.364.236 1.355.755 1.776.834.422.079 1.08-.4 1.464-1.115.384-.716.039-1.422-.195-1.977-.235-.555.163-.863.355-1.066l2.02-2.149c.341-.362.68-.546.68-1.243 0-.697-2.695-3.96-2.695-3.96s-2.274.436-2.58.436c-.307 0-.972-.256-1.585-.461-.613-.205-1.022-.206-1.022-.206z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_72

install_new_file "icons/papercraft/claude-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_73'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Claude</title>
  <desc>Claude's spark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" fill-rule="nonzero" d="m50.228 170.321 50.357-28.257.843-2.463-.843-1.361h-2.462l-8.426-.518-28.775-.778-24.952-1.037-24.175-1.296-6.092-1.297L0 125.796l.583-3.759 5.12-3.434 7.324.648 16.202 1.101 24.304 1.685 17.629 1.037 26.118 2.722h4.148l.583-1.685-1.426-1.037-1.101-1.037-25.147-17.045-27.22-18.017-14.258-10.37-7.713-5.25-3.888-4.925-1.685-10.758 7-7.713 9.397.649 2.398.648 9.527 7.323 20.35 15.75L94.817 91.9l3.889 3.24 1.555-1.102.195-.777-1.75-2.917-14.453-26.118-15.425-26.572-6.87-11.018-1.814-6.61c-.648-2.723-1.102-4.991-1.102-7.778l7.972-10.823L71.42 0 82.05 1.426l4.472 3.888 6.61 15.101 10.694 23.786 16.591 32.34 4.861 9.592 2.592 8.879.973 2.722h1.685v-1.556l1.36-18.211 2.528-22.36 2.463-28.776.843-8.1 4.018-9.722 7.971-5.25 6.222 2.981 5.12 7.324-.713 4.73-3.046 19.768-5.962 30.98-3.889 20.739h2.268l2.593-2.593 10.499-13.934 17.628-22.036 7.778-8.749 9.073-9.657 5.833-4.601h11.018l8.1 12.055-3.628 12.443-11.342 14.388-9.398 12.184-13.48 18.147-8.426 14.518.778 1.166 2.01-.194 30.46-6.481 16.462-2.982 19.637-3.37 8.88 4.148.971 4.213-3.5 8.62-20.998 5.184-24.628 4.926-36.682 8.685-.454.324.519.648 16.526 1.555 7.065.389h17.304l32.21 2.398 8.426 5.574 5.055 6.805-.843 5.184-12.962 6.611-17.498-4.148-40.83-9.721-14-3.5h-1.944v1.167l11.666 11.406 21.387 19.314 26.767 24.887 1.36 6.157-3.434 4.86-3.63-.518-23.526-17.693-9.073-7.972-20.545-17.304h-1.36v1.814l4.73 6.935 25.017 37.59 1.296 11.536-1.814 3.76-6.481 2.268-7.13-1.297-14.647-20.544-15.1-23.138-12.185-20.739-1.49.843-7.194 77.448-3.37 3.953-7.778 2.981-6.48-4.925-3.436-7.972 3.435-15.749 4.148-20.544 3.37-16.333 3.046-20.285 1.815-6.74-.13-.454-1.49.194-15.295 20.999-23.267 31.433-18.406 19.702-4.407 1.75-7.648-3.954.713-7.064 4.277-6.286 25.47-32.405 15.36-20.092 9.917-11.6-.065-1.686h-.583L44.07 198.125l-12.055 1.555-5.185-4.86.648-7.972 2.463-2.593 20.35-13.999-.064.065Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(84 84) scale(1.3438)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 5.9535)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_73

install_new_file "icons/papercraft/co.anysphere.cursor.svg.tpl" 644 <<'HEXCIRI_EOF_165_74'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Cursor</title>
  <desc>Cursor's cube on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M12.445 1.617 20.836 6.469Q21.188 6.68 21.211 7.102V16.898Q21.188 17.297 20.836 17.531L12.445 22.383Q12 22.617 11.555 22.383L3.164 17.531Q2.812 17.32 2.789 16.898V7.102Q2.812 6.68 3.164 6.469L11.555 1.617Q12 1.383 12.445 1.617ZM3.773 7.242 11.742 11.836Q12 12 12 12.305V21.492Q12.07 21.68 12.211 21.562L20.32 7.5Q20.391 7.336 20.32 7.195Q20.227 7.055 20.062 7.055H3.82Q3.656 7.102 3.773 7.242Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(59.4286 59.4286) scale(16.381)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.4884)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_74

install_new_file "icons/papercraft/com.libretro.RetroArch.svg.tpl" 644 <<'HEXCIRI_EOF_165_75'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>RetroArch</title>
  <desc>RetroArch's space invader on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M6.84 5.76L8.4 7.68H5.28l-.72 2.88H2.64l.72-2.88H1.44L0 13.44h3.84l-.48 1.92h3.36L4.2 18.24h2.82l2.34-2.88h5.28l2.34 2.88h2.82l-2.52-2.88h3.36l-.48-1.92H24l-1.44-5.76h-1.92l.72 2.88h-1.92l-.72-2.88H15.6l1.56-1.92h-2.04l-1.68 1.92h-2.88L8.88 5.76zm.24 3.84H9v1.92H7.08zm7.925 0h1.92v1.92h-1.92Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(80 80) scale(14.6667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5455)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_75

install_new_file "icons/papercraft/com.notion.app.desktop.notion.svg.tpl" 644 <<'HEXCIRI_EOF_165_76'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Notion</title>
  <desc>Notion's N cube on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M4.459 4.208c.746.606 1.026.56 2.428.466l13.215-.793c.28 0 .047-.28-.046-.326L17.86 1.968c-.42-.326-.981-.7-2.055-.607L3.01 2.295c-.466.046-.56.28-.374.466zm.793 3.08v13.904c0 .747.373 1.027 1.214.98l14.523-.84c.841-.046.935-.56.935-1.167V6.354c0-.606-.233-.933-.748-.887l-15.177.887c-.56.047-.747.327-.747.933zm14.337.745c.093.42 0 .84-.42.888l-.7.14v10.264c-.608.327-1.168.514-1.635.514-.748 0-.935-.234-1.495-.933l-4.577-7.186v6.952L12.21 19s0 .84-1.168.84l-3.222.186c-.093-.186 0-.653.327-.746l.84-.233V9.854L7.822 9.76c-.094-.42.14-1.026.793-1.073l3.456-.233 4.764 7.279v-6.44l-1.215-.139c-.093-.514.28-.887.747-.933zM1.936 1.035l13.31-.98c1.634-.14 2.055-.047 3.082.7l4.249 2.986c.7.513.934.653.934 1.213v16.378c0 1.026-.373 1.634-1.68 1.726l-15.458.934c-.98.047-1.448-.093-1.962-.747l-3.129-4.06c-.56-.747-.793-1.306-.793-1.96V2.667c0-.839.374-1.54 1.447-1.632z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(91 91) scale(13.75)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5818)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_76

install_new_file "icons/papercraft/com.nvidia.geforcenow.svg.tpl" 644 <<'HEXCIRI_EOF_165_77'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>NVIDIA GeForce NOW</title>
  <desc>NVIDIA's eye on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M8.948 8.798v-1.43a6.7 6.7 0 0 1 .424-.018c3.922-.124 6.493 3.374 6.493 3.374s-2.774 3.851-5.75 3.851c-.398 0-.787-.062-1.158-.185v-4.346c1.528.185 1.837.857 2.747 2.385l2.04-1.714s-1.492-1.952-4-1.952a6.016 6.016 0 0 0-.796.035m0-4.735v2.138l.424-.027c5.45-.185 9.01 4.47 9.01 4.47s-4.08 4.964-8.33 4.964c-.37 0-.733-.035-1.095-.097v1.325c.3.035.61.062.91.062 3.957 0 6.82-2.023 9.593-4.408.459.371 2.34 1.263 2.73 1.652-2.633 2.208-8.772 3.984-12.253 3.984-.335 0-.653-.018-.971-.053v1.864H24V4.063zm0 10.326v1.131c-3.657-.654-4.673-4.46-4.673-4.46s1.758-1.944 4.673-2.262v1.237H8.94c-1.528-.186-2.73 1.245-2.73 1.245s.68 2.412 2.739 3.11M2.456 10.9s2.164-3.197 6.5-3.533V6.201C4.153 6.59 0 10.653 0 10.653s2.35 6.802 8.948 7.42v-1.237c-4.84-.6-6.492-5.936-6.492-5.936z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(80 80) scale(14.6667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5455)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_77

install_new_file "icons/papercraft/cups.svg.tpl" 644 <<'HEXCIRI_EOF_165_78'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Manage Printing</title>
  <desc>A printer seen from the front: a pale sheet feeding in at the top, a dark body with a status light in the highlight, and a printed page in the main color coming out, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The blank sheet feeding in. -->
    <rect x="156" y="84" width="200" height="140" rx="16" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="156" y="84" width="200" height="140" rx="16" fill="{{ icon_paper }}"/>
    <!-- The body; one hard shadow, as Hype's slides. -->
    <rect x="72" y="172" width="368" height="172" rx="24" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="72" y="172" width="368" height="172" rx="24" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <rect x="104" y="206" width="72" height="14" rx="7" fill="{{ icon_edge }}"/>
    <rect x="360" y="204" width="48" height="18" rx="9" fill="{{ icon_mark }}"/>
    <!-- The slot, and the printed page coming out of it. -->
    <rect x="124" y="268" width="264" height="24" rx="12" fill="{{ icon_shadow }}"/>
    <rect x="148" y="280" width="216" height="148" rx="16" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="148" y="280" width="216" height="148" rx="16" fill="url(#main)"/>
    <rect x="176" y="316" width="112" height="14" rx="7" fill="{{ icon_shadow }}" opacity=".35"/>
    <rect x="176" y="346" width="160" height="14" rx="7" fill="{{ icon_shadow }}" opacity=".35"/>
    <rect x="176" y="376" width="136" height="14" rx="7" fill="{{ icon_shadow }}" opacity=".35"/>
  </g>
</svg>
HEXCIRI_EOF_165_78

install_new_file "icons/papercraft/dingtalk.svg.tpl" 644 <<'HEXCIRI_EOF_165_79'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>DingTalk</title>
  <desc>DingTalk's wing on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M573.7 252.5C422.5 197.4 201.3 96.7 201.3 96.7c-15.7-4.1-17.9 11.1-17.9 11.1c-5 61.1 33.6 160.5 53.6 182.8c19.9 22.3 319.1 113.7 319.1 113.7S326 357.9 270.5 341.9c-55.6-16-37.9 17.8-37.9 17.8c11.4 61.7 64.9 131.8 107.2 138.4c42.2 6.6 220.1 4 220.1 4s-35.5 4.1-93.2 11.9c-42.7 5.8-97 12.5-111.1 17.8c-33.1 12.5 24 62.6 24 62.6c84.7 76.8 129.7 50.5 129.7 50.5c33.3-10.7 61.4-18.5 85.2-24.2L565 743.1h84.6L603 928l205.3-271.9H700.8l22.3-38.7c.3.5.4.8.4.8S799.8 496.1 829 433.8l.6-1h-.1c5-10.8 8.6-19.7 10-25.8c17-71.3-114.5-99.4-265.8-154.5"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(43.0769 43.0769) scale(0.4159)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 19.237)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_79

install_new_file "icons/papercraft/docker.svg.tpl" 644 <<'HEXCIRI_EOF_165_80'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Docker</title>
  <desc>Docker's whale on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M13.983 11.078h2.119a.186.186 0 00.186-.185V9.006a.186.186 0 00-.186-.186h-2.119a.185.185 0 00-.185.185v1.888c0 .102.083.185.185.185m-2.954-5.43h2.118a.186.186 0 00.186-.186V3.574a.186.186 0 00-.186-.185h-2.118a.185.185 0 00-.185.185v1.888c0 .102.082.185.185.185m0 2.716h2.118a.187.187 0 00.186-.186V6.29a.186.186 0 00-.186-.185h-2.118a.185.185 0 00-.185.185v1.887c0 .102.082.185.185.186m-2.93 0h2.12a.186.186 0 00.184-.186V6.29a.185.185 0 00-.185-.185H8.1a.185.185 0 00-.185.185v1.887c0 .102.083.185.185.186m-2.964 0h2.119a.186.186 0 00.185-.186V6.29a.185.185 0 00-.185-.185H5.136a.186.186 0 00-.186.185v1.887c0 .102.084.185.186.186m5.893 2.715h2.118a.186.186 0 00.186-.185V9.006a.186.186 0 00-.186-.186h-2.118a.185.185 0 00-.185.185v1.888c0 .102.082.185.185.185m-2.93 0h2.12a.185.185 0 00.184-.185V9.006a.185.185 0 00-.184-.186h-2.12a.185.185 0 00-.184.185v1.888c0 .102.083.185.185.185m-2.964 0h2.119a.185.185 0 00.185-.185V9.006a.185.185 0 00-.184-.186h-2.12a.186.186 0 00-.186.186v1.887c0 .102.084.185.186.185m-2.92 0h2.12a.185.185 0 00.184-.185V9.006a.185.185 0 00-.184-.186h-2.12a.185.185 0 00-.184.185v1.888c0 .102.082.185.185.185M23.763 9.89c-.065-.051-.672-.51-1.954-.51-.338.001-.676.03-1.01.087-.248-1.7-1.653-2.53-1.716-2.566l-.344-.199-.226.327c-.284.438-.49.922-.612 1.43-.23.97-.09 1.882.403 2.661-.595.332-1.55.413-1.744.42H.751a.751.751 0 00-.75.748 11.376 11.376 0 00.692 4.062c.545 1.428 1.355 2.48 2.41 3.124 1.18.723 3.1 1.137 5.275 1.137.983.003 1.963-.086 2.93-.266a12.248 12.248 0 003.823-1.389c.98-.567 1.86-1.288 2.61-2.136 1.252-1.418 1.998-2.997 2.553-4.4h.221c1.372 0 2.215-.549 2.68-1.009.309-.293.55-.65.707-1.046l.098-.288Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(81 81) scale(14.5833)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5486)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_80

install_new_file "icons/papercraft/dropbox.svg.tpl" 644 <<'HEXCIRI_EOF_165_81'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Dropbox</title>
  <desc>Dropbox's open box on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M6 1.807L0 5.629l6 3.822 6.001-3.822L6 1.807zM18 1.807l-6 3.822 6 3.822 6-3.822-6-3.822zM0 13.274l6 3.822 6.001-3.822L6 9.452l-6 3.822zM18 9.452l-6 3.822 6 3.822 6-3.822-6-3.822zM6 18.371l6.001 3.822 6-3.822-6-3.822L6 18.371z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(83 83) scale(14.4167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5549)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_81

install_new_file "icons/papercraft/emacs.svg.tpl" 644 <<'HEXCIRI_EOF_165_82'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Emacs</title>
  <desc>GNU Emacs' mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M12,24C5.448,24,0.118,18.617,0.118,12S5.448,0,12,0c6.552,0,11.882,5.383,11.882,12S18.552,24,12,24z M12,0.661 C5.813,0.661,0.779,5.748,0.779,12S5.813,23.339,12,23.339c6.187,0,11.221-5.086,11.221-11.339S18.187,0.661,12,0.661z M8.03,20.197 c0,0,0.978,0.069,2.236-0.042c0.51-0.045,2.444-0.235,3.891-0.552c0,0,1.764-0.377,2.707-0.725c0.987-0.364,1.524-0.673,1.766-1.11 c-0.011-0.09,0.074-0.408-0.381-0.599c-1.164-0.488-2.514-0.4-5.185-0.457c-2.962-0.102-3.948-0.598-4.472-0.997 c-0.503-0.405-0.25-1.526,1.907-2.513c1.086-0.526,5.345-1.496,5.345-1.496c-1.434-0.709-4.109-1.955-4.659-2.224 c-0.482-0.236-1.254-0.591-1.421-1.021c-0.19-0.413,0.448-0.768,0.804-0.87c1.147-0.331,2.766-0.536,4.24-0.56 c0.741-0.012,0.861-0.059,0.861-0.059c1.022-0.17,1.695-0.869,1.414-1.976c-0.252-1.13-1.579-1.795-2.84-1.565 c-1.188,0.217-4.05,1.048-4.05,1.048c3.539-0.031,4.131,0.028,4.395,0.398c0.156,0.218-0.071,0.518-1.015,0.672 c-1.027,0.168-3.163,0.37-3.163,0.37c-2.049,0.122-3.492,0.13-3.925,1.046C6.202,7.564,6.787,8.094,7.043,8.425 c1.082,1.204,2.646,1.853,3.652,2.331c0.379,0.18,1.49,0.52,1.49,0.52c-3.265-0.18-5.619,0.823-7.001,1.977 c-1.562,1.445-0.871,3.168,2.33,4.228c1.891,0.626,2.828,0.921,5.648,0.667c1.661-0.09,1.923-0.036,1.939,0.1 c0.023,0.192-1.845,0.669-2.355,0.816C11.448,19.438,8.047,20.193,8.03,20.197z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_82

install_new_file "icons/papercraft/fcitx.svg.tpl" 644 <<'HEXCIRI_EOF_165_83'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Fcitx 5 Configuration</title>
  <desc>A compact keyboard seen from the front: a dark frame with pale keycaps, a wide spacebar in the main color, and a language key in the highlight, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The keyboard; one hard shadow, as Hype's slides. -->
    <rect x="68" y="128" width="376" height="256" rx="28" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="68" y="128" width="376" height="256" rx="28" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <!-- Top and middle key rows. -->
    <g fill="{{ icon_shadow }}" transform="translate(0 5)">
      <rect x="102" y="164" width="52" height="48" rx="11"/>
      <rect x="168" y="164" width="52" height="48" rx="11"/>
      <rect x="234" y="164" width="52" height="48" rx="11"/>
      <rect x="300" y="164" width="52" height="48" rx="11"/>
      <rect x="366" y="164" width="44" height="48" rx="11"/>
      <rect x="102" y="226" width="66" height="48" rx="11"/>
      <rect x="182" y="226" width="52" height="48" rx="11"/>
      <rect x="248" y="226" width="52" height="48" rx="11"/>
      <rect x="314" y="226" width="96" height="48" rx="11"/>
      <rect x="102" y="290" width="66" height="48" rx="11"/>
      <rect x="182" y="290" width="148" height="48" rx="11"/>
      <rect x="344" y="290" width="66" height="48" rx="11"/>
    </g>
    <g fill="{{ icon_paper }}">
      <rect x="102" y="164" width="52" height="48" rx="11"/>
      <rect x="168" y="164" width="52" height="48" rx="11"/>
      <rect x="234" y="164" width="52" height="48" rx="11"/>
      <rect x="300" y="164" width="52" height="48" rx="11"/>
      <rect x="366" y="164" width="44" height="48" rx="11"/>
      <rect x="102" y="226" width="66" height="48" rx="11"/>
      <rect x="182" y="226" width="52" height="48" rx="11"/>
      <rect x="248" y="226" width="52" height="48" rx="11"/>
      <rect x="314" y="226" width="96" height="48" rx="11"/>
      <rect x="344" y="290" width="66" height="48" rx="11"/>
    </g>
    <!-- Language switcher key in highlight, spacebar in main color. -->
    <rect x="102" y="290" width="66" height="48" rx="11" fill="{{ icon_mark }}"/>
    <rect x="182" y="290" width="148" height="48" rx="11" fill="url(#main)"/>
  </g>
</svg>
HEXCIRI_EOF_165_83

install_new_file "icons/papercraft/firefox.svg.tpl" 644 <<'HEXCIRI_EOF_165_84'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Firefox</title>
  <desc>Firefox's mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M20.452 3.445a11.002 11.002 0 00-2.482-1.908C16.944.997 15.098.093 12.477.032c-.734-.017-1.457.03-2.174.144-.72.114-1.398.292-2.118.56-1.017.377-1.996.975-2.574 1.554.583-.349 1.476-.733 2.55-.992a10.083 10.083 0 013.729-.167c2.341.34 4.178 1.381 5.48 2.625a8.066 8.066 0 011.298 1.587c1.468 2.382 1.33 5.376.184 7.142-.85 1.312-2.67 2.544-4.37 2.53-.583-.023-1.438-.152-2.25-.566-2.629-1.343-3.021-4.688-1.118-6.306-.632-.136-1.82.13-2.646 1.363-.742 1.107-.7 2.816-.242 4.028a6.473 6.473 0 01-.59-1.895 7.695 7.695 0 01.416-3.845A8.212 8.212 0 019.45 5.399c.896-1.069 1.908-1.72 2.75-2.005-.54-.471-1.411-.738-2.421-.767C8.31 2.583 6.327 3.061 4.7 4.41a8.148 8.148 0 00-1.976 2.414c-.455.836-.691 1.659-.697 1.678.122-1.445.704-2.994 1.248-4.055-.79.413-1.827 1.668-2.41 3.042C.095 9.37-.2 11.608.14 13.989c.966 5.668 5.9 9.982 11.843 9.982C18.62 23.971 24 18.591 24 11.956a11.93 11.93 0 00-3.548-8.511z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_84

install_new_file "icons/papercraft/grok-bot.svg.tpl" 644 <<'HEXCIRI_EOF_165_85'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Grok Bot</title>
  <desc>Grok Bot's face on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" fill-rule="evenodd" d="M228.541 114.228C228.541 130.133 225.184 145.994 218.738 160.534C212.674 174.217 203.904 186.669 193.065 196.988C155.933 232.34 99.497 238.596 55.5255 212.24C45.097 205.99 35.6851 198.072 27.7451 188.866C19.1926 178.953 12.3686 167.569 7.65781 155.351C2.60712 142.264 0 128.257 0 114.228C0 98.3219 3.35751 82.4611 9.80315 67.9215C15.8672 54.2382 24.6377 41.7862 35.4767 31.4668C72.6081 -3.88483 129.044 -10.1413 173.016 16.2153C183.444 22.4653 192.856 30.3829 200.796 39.5896C209.349 49.5018 216.173 60.8859 220.883 73.1037C225.934 86.1906 228.541 100.198 228.541 114.228Z M130.36 45.98L132.71 46.19L134.98 46.81L137.11 47.83L138.97 49.28L140.47 51.09L141.68 53.12L142.73 55.23L143.76 57.36L144.78 59.49L145.79 61.62L146.79 63.76L147.76 65.91L148.71 68.07L149.63 70.25L150.52 72.43L151.37 74.63L151.99 76.91L152.10 79.26L151.64 81.57L150.59 83.68L149.04 85.45L147.10 86.78L144.90 87.62L142.56 87.93L140.22 87.71L137.98 86.99L135.93 85.82L134.17 84.24L132.78 82.34L131.69 80.25L130.77 78.08L129.87 75.89L128.94 73.72L128.00 71.56L127.03 69.40L126.05 67.26L125.05 65.12L124.03 62.99L122.93 60.90L121.87 58.79L121.03 56.59L120.72 54.26L121.10 51.93L122.15 49.83L123.75 48.10L125.76 46.89L128.01 46.19Z M176.61 37.08L178.72 37.59L180.70 38.48L182.52 39.65L184.20 41.03L185.71 42.59L187.03 44.31L188.20 46.14L189.26 48.03L190.27 49.96L191.26 51.89L192.23 53.84L193.16 55.80L194.05 57.78L194.92 59.77L195.74 61.78L196.53 63.80L197.27 65.84L197.97 67.90L198.47 70.01L198.63 72.18L198.40 74.33L197.58 76.33L195.95 77.72L193.83 78.08L191.71 77.65L189.76 76.69L188.03 75.38L186.53 73.82L185.28 72.05L184.25 70.13L183.40 68.14L182.63 66.11L181.87 64.07L181.07 62.05L180.25 60.04L179.39 58.05L178.49 56.07L177.57 54.10L176.61 52.15L175.62 50.22L174.59 48.31L173.53 46.41L172.54 44.48L171.86 42.42L171.76 40.26L172.62 38.30L174.45 37.19Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(94.4667 94.4667) scale(1.4139)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 5.6581)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_85

install_new_file "icons/papercraft/helix.svg.tpl" 644 <<'HEXCIRI_EOF_165_86'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Helix</title>
  <desc>Helix's double-helix mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M12.968 4.97 4.364 0v3.55c0 .449.239.863.627 1.087l4.276 2.47zm5.339 3.083-3.7 2.138 4.86 2.807c.11-.19.17-.407.17-.633V9.552c0-.452-.241-.87-.633-1.096zm1.33 12.397c0-.449-.24-.863-.627-1.087l-4.253-2.456-3.7 2.137L19.637 24zm-13.92-4.49 3.7-2.137c-2.703-1.562-4.884-2.82-4.884-2.82a1.26 1.26 0 0 0-.17.632v2.813c0 .452.242.87.634 1.096zm-.287-1.252a.93.93 0 0 1 .343-.342l12.455-7.194-.01.007.786-.455c.392-.226.633-.643.633-1.096V2.815c0-.452-.241-.87-.633-1.096l-.765-.442a.944.944 0 0 1-.005 1.617l-.006.004-13.231 7.641a1.26 1.26 0 0 0-.633 1.096v2.813c0 .453.24.87.633 1.096l.72.416h.002a.944.944 0 0 1-.29-1.252m12.873-6.652a.945.945 0 0 1-.07 1.575l-.005.004-13.231 7.641a1.26 1.26 0 0 0-.633 1.096v2.813c0 .452.24.87.633 1.096l.765.442a.945.945 0 0 1 .01-1.62l12.456-7.194-.01.006.786-.454c.392-.226.633-.644.633-1.096V9.552c0-.453-.241-.87-.633-1.096l-.697-.403z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_86

install_new_file "icons/papercraft/hermes-desktop.svg.tpl" 644 <<'HEXCIRI_EOF_165_87'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Hermes</title>
  <desc>Hermes' portrait on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M34.2 15C26.5 16.6 19.6 22.2 16.3 29.5C14.1 34.6 13 84.1 15 93.5C16.6 101.1 21 106.8 28.4 110.5C34.1 113.3 34.4 113.3 35.4 111.5C36 110.5 38.1 107.8 40.1 105.6C43.4 101.9 46 97.9 46 96.6C46 96.3 44.8 96.7 43.4 97.5C40.2 99.1 36.9 98.2 35.5 95.2C35 94 33.7 92.7 32.7 92.4C30.3 91.6 27 88 27 86.1C27.1 84.8 27.3 84.8 28.1 86.3C30.6 90.6 37.7 90.4 40.1 85.9L41.3 83.7L38.5 85.8C35 88.6 31.6 88.6 29 85.8C26.9 83.5 26.4 78.5 28 76C28.7 74.9 29 75.2 29 77.6C29 83.6 34.2 85.1 36.5 79.7C39.1 73.5 40.3 57.9 38.4 56.1C37.5 55.2 37 55.1 37.4 55.7C38.7 58 36 57.1 33.5 54.4C31.6 52.3 31 50.6 31 47.1C31.1 43.2 33.7 34.5 33.9 37.5C34 38.1 35.7 38.4 37.8 38.3C43.4 37.9 44 37.7 44 37C44 36.7 45.6 36.6 47.5 36.8C49.8 37.1 51 36.8 51 36C51 35.1 51.4 35.1 52.3 35.7C52.9 36.3 55.1 36.8 57.1 36.8C59.2 36.9 61.4 37.1 62.1 37.2C63 37.4 63.5 36.7 63.4 35.4C63.4 33.8 63.9 33.4 65.7 33.8C67 34 68 33.8 68 33.2C68 32.6 68.3 31.4 68.6 30.6C69.4 28.5 65.3 29 64 31C63.5 31.8 62.8 32.1 62.4 31.7C62 31.3 61.2 31.8 60.5 32.7C59.6 33.9 57.4 34.4 51.4 34.5C47.1 34.7 43.4 34.9 43.3 35C42.5 35.8 40.2 35.4 38.4 34.3C37.3 33.6 35.9 33.3 35.4 33.7C34.9 34.1 36 32.8 37.9 30.8C42.1 26.2 51.7 21 56 21C60.5 21 65.6 23.7 69 27.9C72.2 31.7 73 34.1 70.5 32C69.2 30.9 69.1 31 69.6 32.4C69.9 33.3 70.8 34 71.6 34C72.3 34 73.2 35.6 73.6 37.5C73.9 39.4 74.6 41.3 75.1 41.6C75.6 41.9 75.9 41.6 75.8 40.9C75.6 40.2 76.4 39.4 77.4 39.2C78.9 38.9 79.1 39.2 78.6 40.6C78.1 42 78.2 42.2 79 41.4C79.8 40.6 79.8 39.5 79 37.5C77.7 34.1 78.2 33.5 81 35C82.8 36 83.1 35.9 82.5 34.9C81.9 34 82.6 33.8 85.3 34.3C88.5 34.8 89 34.6 89.8 32.2C90.7 29.5 90.8 29.6 93 34.5C94.2 37.2 96.7 46.2 98.6 54.4C100.4 62.5 102.4 70.8 103 72.9C104.5 78.3 104.2 87.7 102.4 91.1C100.1 95.6 101.4 95.7 104.1 91.3C105.8 88.7 106.5 86 106.5 82.7V77.9L107.8 81.1C110.1 86.6 108.6 90.7 101.9 97.2C98.7 100.5 96 102.6 96 102.1C96 101.5 94.6 99.5 92.9 97.5C89.5 93.6 90 92.7 93.7 96.2C95.6 98 96 98.1 95.4 96.7C95.1 95.7 93.4 94.2 91.8 93.4C90.1 92.5 89.1 92.3 89.4 92.9C89.9 93.6 89.1 93.8 87.1 93.4C80.7 92.1 74.1 97.7 71.4 106.8C70.6 109.3 70 111.7 70 112.2C70 112.6 76 113 83.3 113C98 113 102 111.8 107.6 106.2C114.3 99.6 114.5 98.5 114.8 67.1C115.2 29.3 113.9 24.1 101.8 17.5L96.5 14.5L67.5 14.3C51.6 14.2 36.6 14.5 34.2 15ZM80.5 20.7C82.7 21.9 85.4 23.8 86.4 24.9C88.8 27.5 89.4 30.4 87.5 29.6C86.7 29.3 85.8 29.9 85.5 31C84.5 34.3 77.5 33.5 76 29.9C73.8 24.7 67.6 20 62.7 20C59.5 20 58.9 19.7 60 18.9C62.5 17.2 76 18.4 80.5 20.7ZM53 43.8C53 44.5 53.5 46.1 54.1 47.2C56 50.8 50.3 51.9 46.2 48.7C45.3 48 45.1 48.1 45.5 49.2C45.9 50.3 45.3 51 43.6 51.4C40.3 52.2 40.3 53.6 43.5 54.4C46.6 55.2 46.6 56 43.9 59.4C41.1 63 41.7 69.1 45.5 75.6L48.2 80.2L53.6 79.6C58.7 79 58.9 79.1 60.7 82C63.3 86.5 64.4 85.2 65.2 76.4C65.5 72.1 66.3 66.1 66.9 63.1C69.2 51.6 68.5 50 60.9 50C57.5 50 56.8 49.6 55.1 46.2C54 44.2 53.1 43.1 53 43.8ZM59.8 52.6C62 54.1 62 54.3 60.4 56.1C58.2 58.6 57.6 58.5 54.5 55.4C50.4 51.3 54.7 49 59.8 52.6ZM46.7 68.7C47.3 68.3 48.6 68.7 49.6 69.5C51.4 70.8 51.3 70.9 48.5 70.7C45.5 70.5 44 69.4 44 67.5C44 66.9 44.4 67.1 44.9 67.9C45.4 68.6 46.2 69 46.7 68.7ZM57.6 55.6C57.2 56.6 57.5 57 58.2 56.8C59.7 56.3 60.5 54 59.2 54C58.7 54 57.9 54.7 57.6 55.6ZM77.6 53.9C77.3 54.4 78.1 54.7 79.5 54.7C80.9 54.7 81.7 54.4 81.4 53.9C81.1 53.4 80.3 53 79.5 53C78.7 53 77.9 53.4 77.6 53.9ZM42 56.9C42 57.5 42.4 58.2 43 58.5C43.6 58.8 43.7 58.4 43.4 57.6C42.7 55.8 42 55.5 42 56.9ZM72.4 74.4C71.4 77.6 71.5 77.8 73 77C74.2 76.4 74.6 75.3 74.3 73.5C73.6 70.4 73.7 70.3 72.4 74.4ZM98.1 76.8C98 80.3 97.5 84.1 96.9 85.3C95.9 87.4 96 87.4 97.9 85.1C100.1 82.6 100.6 76.3 99 72.5C98.4 71.1 98.1 72.4 98.1 76.8ZM72 80.5C71 81.7 71 82.4 71.8 83.2C73.3 84.7 76.1 82.4 75.3 80.4C74.6 78.6 73.6 78.6 72 80.5ZM62.8 87.9C62 88.9 60.7 89.9 60 90.2C59 90.5 59.1 91.4 60.4 93.8C62.3 97.4 63 97.6 66.8 95.5C72.5 92.4 72.5 92.4 68.9 89.1C64.9 85.5 64.9 85.5 62.8 87.9ZM67 93.2C67 93.6 66.3 93.6 65.3 93.3C64.2 92.9 63.9 93 64.4 93.8C64.8 94.5 64.7 95 64.3 95C63.8 95 62.9 94 62.1 92.9C60.9 90.9 61 90.8 62.8 91.2C64.4 91.6 64.7 91.4 64.3 90.1C64 88.9 64.2 89 65.4 90.4C66.3 91.5 67 92.7 67 93.2ZM42.2 91C41.5 92.1 39.9 93 38.4 93C37 93 36.1 93.4 36.5 94C38.1 96.5 44.8 92.9 43.8 90C43.7 89.5 42.9 89.9 42.2 91ZM74 94C67.7 95.9 61.6 100.3 56.9 106.1C51 113.5 51.1 113 55.8 113C59.2 112.9 59.8 112.5 63.9 106.4C66.3 102.9 68.4 100.1 68.6 100.2C68.7 100.4 68 103.2 66.9 106.4C65.9 109.7 65.2 112.5 65.5 112.8C66.9 114.3 68.9 111.4 70 106.2C70.9 101.9 72.2 99.1 74.5 96.6C78 92.8 77.9 92.7 74 94ZM50.4 104.5C47.8 107.1 47.3 112 49.6 112.7C50.5 113 55 104.6 55 102.6C55 101.2 52.7 102.2 50.4 104.5ZM51.5 109C50.6 110.8 49.6 112 49.4 111.7C49.1 111.5 49.7 109.9 50.7 108.2C53 104.2 53.6 104.9 51.5 109ZM39.5 111C38.5 112.1 38.2 113 38.8 113C39.4 113 40.4 112.1 41 111C41.6 109.9 41.9 109 41.7 109C41.5 109 40.5 109.9 39.5 111Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(53.0329 55.1387) scale(3.1514)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 2.5386)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_87

install_new_file "icons/papercraft/heroic.svg.tpl" 644 <<'HEXCIRI_EOF_165_88'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Heroic Games Launcher</title>
  <desc>Heroic's shield on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M11.999 0 11.997 0a.891.891 0 0 0-.36.075C8.964 1.253 6.29 2.434 3.618 3.613A.893.893 0 0 0 3.1 4.619l3.146 14.646c.043.197.15.375.307.504l4.88 4.027a.895.895 0 0 0 1.131.006l5-4.031a.895.895 0 0 0 .315-.516L20.9 4.614a.895.895 0 0 0-.515-1L12.358.074A.892.892 0 0 0 12 0zm0 .35v.003c.114 0 .228.023.334.07l7.42 3.27a.827.827 0 0 1 .476.924l-2.793 13.535a.83.83 0 0 1-.289.478l-4.623 3.725a.826.826 0 0 1-1.045-.006l-4.513-3.723a.829.829 0 0 1-.281-.465L3.775 4.622a.83.83 0 0 1 .476-.931L11.665.42a.832.832 0 0 1 .334-.07zm-.045 1.954L10.28 5.202h-.002l1.211 11.301.512.409.512-.409 1.117-11.3zM9.003 16.261l-.584 1.068.584 1.07 2.295-.38.47-.69-.47-.671zm5.996 0-2.295.397-.47.671.47.69 2.295.38.584-1.07zm-2.998 1.488-.51.444-.281 2.168.789.55.793-.55-.295-2.168z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_88

install_new_file "icons/papercraft/hexciri-models-deepseek-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_89'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.0542 -1.0777 26.1553 26.1553">
  <title>DeepSeek</title>
  <desc>DeepSeek's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22.5 6.094Q22.43 7.078 21.984 7.875Q21.562 8.648 20.672 9.164Q20.039 9.492 19.312 9.586Q19.078 9.586 19.102 9.797Q19.125 9.984 19.078 10.266Q19.055 10.547 19.008 10.781Q18.633 12.844 17.766 14.32Q16.898 15.82 16.148 16.664Q16.266 16.758 16.336 16.805Q16.383 16.828 16.5 16.852Q16.617 16.898 16.969 17.016Q17.297 17.156 18 17.484Q18.188 17.602 18.141 17.883Q18.094 18.188 17.625 18.328Q16.992 18.469 16.125 18.422Q15.117 18.375 14.578 18.094Q13.359 19.078 12.258 19.383Q11.18 19.688 10.195 19.711Q7.008 19.875 4.57 17.836Q2.203 15.891 1.641 12.891Q1.383 11.461 1.617 10.125Q1.875 8.789 2.742 7.57Q4.195 5.578 6.68 5.273Q7.945 5.133 9.188 5.367Q9.398 5.32 9.609 5.25Q10.266 4.992 10.828 4.828Q11.391 4.664 11.953 4.664Q12.516 4.664 12.656 4.805Q12.82 4.945 12.633 5.039Q12.539 5.062 12.352 5.203Q12.188 5.32 12.047 5.555Q11.93 5.766 11.953 6.047Q11.977 6.328 12.305 6.633Q12.609 6.82 12.891 7.055Q13.523 7.523 14.062 8.086Q14.625 8.648 15.164 9.188Q15.82 9.867 16.688 10.242Q16.922 10.336 16.969 10.102Q17.086 9.75 17.203 9.375Q17.273 9.211 17.086 9.094Q15.516 8.016 15.492 6.117Q15.469 5.273 15.867 4.523Q15.938 4.289 16.172 4.266Q16.383 4.336 16.43 4.594Q16.5 4.945 16.688 5.25Q17.039 5.672 17.531 5.836Q18.422 6.188 18.609 7.172Q19.43 6.375 20.508 6.445Q21.234 6.445 21.703 5.883Q21.773 5.836 21.82 5.766Q21.914 5.672 22.031 5.602Q22.125 5.508 22.289 5.578Q22.57 5.766 22.5 6.094ZM13.008 17.93Q13.758 18.023 14.297 17.93Q13.969 17.719 13.523 17.344Q12.258 16.219 11.344 14.789Q10.523 13.43 9.422 12.258Q7.43 10.266 4.641 9.844Q3.961 9.75 3.305 9.867Q2.836 9.914 2.883 10.383Q3 12.492 4.031 14.32Q5.109 16.172 6.914 17.203Q6.984 17.273 7.547 17.414Q8.086 17.578 8.578 17.344Q8.766 17.227 8.766 17.086Q8.766 16.945 8.672 16.828Q8.461 16.523 8.344 16.172Q8.273 15.961 8.297 15.75Q8.32 15.539 8.555 15.516Q8.812 15.469 9.539 15.914Q10.266 16.336 11.625 17.391Q12.258 17.859 13.008 17.93ZM12.586 11.953Q12.656 12.023 12.773 12.023Q13.031 12 13.055 11.766Q13.055 11.648 12.961 11.578Q12.938 11.531 12.867 11.508Q12.75 11.461 12.633 11.531Q12.516 11.625 12.516 11.766Q12.516 11.883 12.586 11.953ZM15.445 12.773Q15.305 12.352 15.047 12.023Q14.93 11.812 14.812 11.648Q14.695 11.508 14.461 11.227Q13.992 10.734 13.594 10.547Q13.078 10.289 12.586 10.523Q12.492 10.594 12.422 10.711Q12.375 10.781 12.398 10.875Q12.422 10.969 12.516 11.016Q12.609 11.086 12.727 11.086Q13.078 11.062 13.336 11.273Q13.641 11.484 13.547 11.906Q13.5 12.164 13.523 12.422Q13.594 12.656 13.711 12.797Q13.828 12.938 14.016 13.078Q14.32 13.312 14.719 13.289Q14.977 13.266 15.234 13.148Q15.539 13.031 15.445 12.773Z"/>
</svg>
HEXCIRI_EOF_165_89

install_new_file "icons/papercraft/hexciri-models-deepseek.svg.tpl" 644 <<'HEXCIRI_EOF_165_90'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>DeepSeek</title>
  <desc>DeepSeek's mark in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M22.5 6.094Q22.43 7.078 21.984 7.875Q21.562 8.648 20.672 9.164Q20.039 9.492 19.312 9.586Q19.078 9.586 19.102 9.797Q19.125 9.984 19.078 10.266Q19.055 10.547 19.008 10.781Q18.633 12.844 17.766 14.32Q16.898 15.82 16.148 16.664Q16.266 16.758 16.336 16.805Q16.383 16.828 16.5 16.852Q16.617 16.898 16.969 17.016Q17.297 17.156 18 17.484Q18.188 17.602 18.141 17.883Q18.094 18.188 17.625 18.328Q16.992 18.469 16.125 18.422Q15.117 18.375 14.578 18.094Q13.359 19.078 12.258 19.383Q11.18 19.688 10.195 19.711Q7.008 19.875 4.57 17.836Q2.203 15.891 1.641 12.891Q1.383 11.461 1.617 10.125Q1.875 8.789 2.742 7.57Q4.195 5.578 6.68 5.273Q7.945 5.133 9.188 5.367Q9.398 5.32 9.609 5.25Q10.266 4.992 10.828 4.828Q11.391 4.664 11.953 4.664Q12.516 4.664 12.656 4.805Q12.82 4.945 12.633 5.039Q12.539 5.062 12.352 5.203Q12.188 5.32 12.047 5.555Q11.93 5.766 11.953 6.047Q11.977 6.328 12.305 6.633Q12.609 6.82 12.891 7.055Q13.523 7.523 14.062 8.086Q14.625 8.648 15.164 9.188Q15.82 9.867 16.688 10.242Q16.922 10.336 16.969 10.102Q17.086 9.75 17.203 9.375Q17.273 9.211 17.086 9.094Q15.516 8.016 15.492 6.117Q15.469 5.273 15.867 4.523Q15.938 4.289 16.172 4.266Q16.383 4.336 16.43 4.594Q16.5 4.945 16.688 5.25Q17.039 5.672 17.531 5.836Q18.422 6.188 18.609 7.172Q19.43 6.375 20.508 6.445Q21.234 6.445 21.703 5.883Q21.773 5.836 21.82 5.766Q21.914 5.672 22.031 5.602Q22.125 5.508 22.289 5.578Q22.57 5.766 22.5 6.094ZM13.008 17.93Q13.758 18.023 14.297 17.93Q13.969 17.719 13.523 17.344Q12.258 16.219 11.344 14.789Q10.523 13.43 9.422 12.258Q7.43 10.266 4.641 9.844Q3.961 9.75 3.305 9.867Q2.836 9.914 2.883 10.383Q3 12.492 4.031 14.32Q5.109 16.172 6.914 17.203Q6.984 17.273 7.547 17.414Q8.086 17.578 8.578 17.344Q8.766 17.227 8.766 17.086Q8.766 16.945 8.672 16.828Q8.461 16.523 8.344 16.172Q8.273 15.961 8.297 15.75Q8.32 15.539 8.555 15.516Q8.812 15.469 9.539 15.914Q10.266 16.336 11.625 17.391Q12.258 17.859 13.008 17.93ZM12.586 11.953Q12.656 12.023 12.773 12.023Q13.031 12 13.055 11.766Q13.055 11.648 12.961 11.578Q12.938 11.531 12.867 11.508Q12.75 11.461 12.633 11.531Q12.516 11.625 12.516 11.766Q12.516 11.883 12.586 11.953ZM15.445 12.773Q15.305 12.352 15.047 12.023Q14.93 11.812 14.812 11.648Q14.695 11.508 14.461 11.227Q13.992 10.734 13.594 10.547Q13.078 10.289 12.586 10.523Q12.492 10.594 12.422 10.711Q12.375 10.781 12.398 10.875Q12.422 10.969 12.516 11.016Q12.609 11.086 12.727 11.086Q13.078 11.062 13.336 11.273Q13.641 11.484 13.547 11.906Q13.5 12.164 13.523 12.422Q13.594 12.656 13.711 12.797Q13.828 12.938 14.016 13.078Q14.32 13.312 14.719 13.289Q14.977 13.266 15.234 13.148Q15.539 13.031 15.445 12.773Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(127.4644 127.7149) scale(10.6904)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.7483)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_90

install_new_file "icons/papercraft/hexciri-models-local-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_91'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-5.3333 -5.3333 74.6667 74.6667">
  <title>Local Model</title>
  <desc>A processor chip on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="evenodd" d="M24 4h4v8h-4zM36 4h4v8h-4zM24 52h4v8h-4zM36 52h4v8h-4zM4 24h8v4H4zM4 36h8v4H4zM52 24h8v4h-8zM52 36h8v4h-8zM18 12h28a6 6 0 0 1 6 6v28a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6V18a6 6 0 0 1 6-6zM22 22v20h20V22z"/>
</svg>
HEXCIRI_EOF_165_91

install_new_file "icons/papercraft/hexciri-models-local.svg.tpl" 644 <<'HEXCIRI_EOF_165_92'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Local Model</title>
  <desc>A processor chip in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" fill-rule="evenodd" d="M24 4h4v8h-4zM36 4h4v8h-4zM24 52h4v8h-4zM36 52h4v8h-4zM4 24h8v4H4zM4 36h8v4H4zM52 24h8v4h-8zM52 36h8v4h-8zM18 12h28a6 6 0 0 1 6 6v28a6 6 0 0 1-6 6H18a6 6 0 0 1-6-6V18a6 6 0 0 1 6-6zM22 22v20h20V22z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(123.4286 123.4286) scale(4.1429)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 1.931)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_92

install_new_file "icons/papercraft/hexciri-models-nvidia-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_93'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.9126 -2.9126 29.8252 29.8252">
  <title>NVIDIA</title>
  <desc>NVIDIA's eye on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M8.948 8.798v-1.43a6.7 6.7 0 0 1 .424-.018c3.922-.124 6.493 3.374 6.493 3.374s-2.774 3.851-5.75 3.851c-.398 0-.787-.062-1.158-.185v-4.346c1.528.185 1.837.857 2.747 2.385l2.04-1.714s-1.492-1.952-4-1.952a6.016 6.016 0 0 0-.796.035m0-4.735v2.138l.424-.027c5.45-.185 9.01 4.47 9.01 4.47s-4.08 4.964-8.33 4.964c-.37 0-.733-.035-1.095-.097v1.325c.3.035.61.062.91.062 3.957 0 6.82-2.023 9.593-4.408.459.371 2.34 1.263 2.73 1.652-2.633 2.208-8.772 3.984-12.253 3.984-.335 0-.653-.018-.971-.053v1.864H24V4.063zm0 10.326v1.131c-3.657-.654-4.673-4.46-4.673-4.46s1.758-1.944 4.673-2.262v1.237H8.94c-1.528-.186-2.73 1.245-2.73 1.245s.68 2.412 2.739 3.11M2.456 10.9s2.164-3.197 6.5-3.533V6.201C4.153 6.59 0 10.653 0 10.653s2.35 6.802 8.948 7.42v-1.237c-4.84-.6-6.492-5.936-6.492-5.936z"/>
</svg>
HEXCIRI_EOF_165_93

install_new_file "icons/papercraft/hexciri-models-nvidia.svg.tpl" 644 <<'HEXCIRI_EOF_165_94'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>NVIDIA</title>
  <desc>NVIDIA's eye in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M8.948 8.798v-1.43a6.7 6.7 0 0 1 .424-.018c3.922-.124 6.493 3.374 6.493 3.374s-2.774 3.851-5.75 3.851c-.398 0-.787-.062-1.158-.185v-4.346c1.528.185 1.837.857 2.747 2.385l2.04-1.714s-1.492-1.952-4-1.952a6.016 6.016 0 0 0-.796.035m0-4.735v2.138l.424-.027c5.45-.185 9.01 4.47 9.01 4.47s-4.08 4.964-8.33 4.964c-.37 0-.733-.035-1.095-.097v1.325c.3.035.61.062.91.062 3.957 0 6.82-2.023 9.593-4.408.459.371 2.34 1.263 2.73 1.652-2.633 2.208-8.772 3.984-12.253 3.984-.335 0-.653-.018-.971-.053v1.864H24V4.063zm0 10.326v1.131c-3.657-.654-4.673-4.46-4.673-4.46s1.758-1.944 4.673-2.262v1.237H8.94c-1.528-.186-2.73 1.245-2.73 1.245s.68 2.412 2.739 3.11M2.456 10.9s2.164-3.197 6.5-3.533V6.201C4.153 6.59 0 10.653 0 10.653s2.35 6.802 8.948 7.42v-1.237c-4.84-.6-6.492-5.936-6.492-5.936z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(131 131) scale(10.4167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.768)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_94

install_new_file "icons/papercraft/hexciri-models-qwen-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_95'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.5075 -1.5075 27.0151 27.0151">
  <title>Qwen</title>
  <desc>Qwen's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22.43 14.719 21 17.203Q20.859 17.438 20.578 17.438H18L15.281 22.148Q15.141 22.383 14.859 22.406H12Q11.719 22.383 11.578 22.148L10.289 19.922H4.852Q4.57 19.922 4.43 19.664L3 17.203Q2.859 16.945 3 16.711L4.289 14.484L1.57 9.773Q1.43 9.516 1.57 9.281L3 6.797Q3.141 6.562 3.422 6.562H6L8.719 1.852Q8.859 1.617 9.141 1.594H12Q12.281 1.617 12.422 1.852L13.711 4.078H19.148Q19.43 4.078 19.57 4.336L21 6.797Q21.141 7.055 21 7.289L19.711 9.516L22.43 14.227Q22.57 14.484 22.43 14.719ZM6.422 6.797 7.992 9.516H19.148L20.578 7.055H9.141L10.57 4.57L9.141 2.109ZM11.859 16.711Q9.07 11.883 6.281 7.055H3.422L9.141 16.945H6.281L4.852 19.43H10.289ZM22.008 14.484 19.289 9.773H16.148Q13.359 14.602 10.57 19.43L12 21.891L17.719 12L19.148 14.484Z"/>
</svg>
HEXCIRI_EOF_165_95

install_new_file "icons/papercraft/hexciri-models-qwen.svg.tpl" 644 <<'HEXCIRI_EOF_165_96'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Qwen</title>
  <desc>Qwen's mark in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M22.43 14.719 21 17.203Q20.859 17.438 20.578 17.438H18L15.281 22.148Q15.141 22.383 14.859 22.406H12Q11.719 22.383 11.578 22.148L10.289 19.922H4.852Q4.57 19.922 4.43 19.664L3 17.203Q2.859 16.945 3 16.711L4.289 14.484L1.57 9.773Q1.43 9.516 1.57 9.281L3 6.797Q3.141 6.562 3.422 6.562H6L8.719 1.852Q8.859 1.617 9.141 1.594H12Q12.281 1.617 12.422 1.852L13.711 4.078H19.148Q19.43 4.078 19.57 4.336L21 6.797Q21.141 7.055 21 7.289L19.711 9.516L22.43 14.227Q22.57 14.484 22.43 14.719ZM6.422 6.797 7.992 9.516H19.148L20.578 7.055H9.141L10.57 4.57L9.141 2.109ZM11.859 16.711Q9.07 11.883 6.281 7.055H3.422L9.141 16.945H6.281L4.852 19.43H10.289ZM22.008 14.484 19.289 9.773H16.148Q13.359 14.602 10.57 19.43L12 21.891L17.719 12L19.148 14.484Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(124.5714 124.5714) scale(10.9524)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.7304)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_96

install_new_file "icons/papercraft/hexciri-models-tencent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_97'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.3118 -2.804 29.608 29.608">
  <title>Tencent</title>
  <desc>Tencent's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="evenodd" d="M9.976 1L24 9.8l-10.587.015L10.723 23H5.489L8.18 9.8H3.244L1 5.4h8.077L9.976 1z"/>
</svg>
HEXCIRI_EOF_165_97

install_new_file "icons/papercraft/hexciri-models-tencent.svg.tpl" 644 <<'HEXCIRI_EOF_165_98'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Tencent</title>
  <desc>Tencent's mark in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" fill-rule="evenodd" d="M9.976 1L24 9.8l-10.587.015L10.723 23H5.489L8.18 9.8H3.244L1 5.4h8.077L9.976 1z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(131.1629 136.0815) scale(10)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.8005)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_98

install_new_file "icons/papercraft/hexciri-models-thinkingmachines-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_99'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-5.9296 -5.9296 70.8593 70.8593">
  <title>Thinking Machines</title>
  <desc>Thinking Machines' mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M29.5 2A10.5 10.5 0 0 1 40 12.5V15A4 4 0 0 0 44 19H46.5A10.5 10.5 0 0 1 46.5 40H44A4 4 0 0 0 40 44V46.5A10.5 10.5 0 0 1 19 46.5V44A4 4 0 0 0 15 40H12.5A10.5 10.5 0 1 1 23 29.5V32A4 4 0 0 0 27 36H32A4 4 0 0 0 36 32V27A4 4 0 0 0 32 23H29.5A10.5 10.5 0 1 1 29.5 2Z"/>
</svg>
HEXCIRI_EOF_165_99

install_new_file "icons/papercraft/hexciri-models-thinkingmachines.svg.tpl" 644 <<'HEXCIRI_EOF_165_100'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Thinking Machines</title>
  <desc>Thinking Machines' mark in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M29.5 2A10.5 10.5 0 0 1 40 12.5V15A4 4 0 0 0 44 19H46.5A10.5 10.5 0 0 1 46.5 40H44A4 4 0 0 0 40 44V46.5A10.5 10.5 0 0 1 19 46.5V44A4 4 0 0 0 15 40H12.5A10.5 10.5 0 1 1 23 29.5V32A4 4 0 0 0 27 36H32A4 4 0 0 0 36 32V27A4 4 0 0 0 32 23H29.5A10.5 10.5 0 1 1 29.5 2Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(131.749 131.749) scale(4.2119)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 1.8994)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_100

install_new_file "icons/papercraft/hexciri-models-zai-logo.svg.tpl" 644 <<'HEXCIRI_EOF_165_101'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-3.4372 -3.4372 30.8744 30.8744">
  <title>Z.ai</title>
  <desc>Z.ai's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="evenodd" d="M12.105 2L9.927 4.953H.653L2.83 2h9.276zM23.254 19.048L21.078 22h-9.242l2.174-2.952h9.244zM24 2L9.264 22H0L14.736 2H24z"/>
</svg>
HEXCIRI_EOF_165_101

install_new_file "icons/papercraft/hexciri-models-zai.svg.tpl" 644 <<'HEXCIRI_EOF_165_102'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Z.ai</title>
  <desc>Z.ai's mark in a terminal window, as the coding agents, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" fill-rule="evenodd" d="M12.105 2L9.927 4.953H.653L2.83 2h9.276zM23.254 19.048L21.078 22h-9.242l2.174-2.952h9.244zM24 2L9.264 22H0L14.736 2H24z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The window; one hard shadow, as Hype's slides. -->
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="76" y="92" width="360" height="328" rx="22" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(140 140) scale(9.6667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.8276)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_102

install_new_file "icons/papercraft/kitty.svg.tpl" 644 <<'HEXCIRI_EOF_165_103'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Kitty</title>
  <desc>Kitty's cat head in a dark terminal window, as Foot and Ghostty, with hard shadows.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M5.064 1.943c-.288.001-.51.06-.623.193-.474.527.345 2.716 1.32 3.93q-.075.297-.11.605c-1.21-.952-2.846-1.38-4.253-.895 1.602.207 2.986.71 4.243 1.557q.02.258.076.508C4.017 6.708 1.682 6.372 0 7.438c1.753-.274 3.392-.043 4.953.555-.27.012-.519.081-.736.197-1.412-.247-2.828-.012-3.451.908a8 8 0 0 1 2.88-.382q-.047.07-.085.146h-.08c-.713 0-1.319.526-1.319 1.186 0 .923.95 1.427 1.82 1.11.528.765 1.662.818 2.084 0 .633-.027 1.66-.134 1.82-1.11a1 1 0 0 0 .01-.184h3.297c-.13-.264.053-.422.845-.422.79.027.95.158.846.422h3.23a.6.6 0 0 0 .002.184c.158.976 1.186 1.083 1.819 1.11.422.818 1.556.765 2.084 0 .87.317 1.82-.187 1.82-1.11 0-.66-.95-1.186-1.318-1.186h-.08q-.038-.076-.083-.146a8 8 0 0 1 2.877.382c-.623-.92-2.04-1.155-3.45-.908a1.7 1.7 0 0 0-.738-.197c1.56-.598 3.2-.829 4.953-.555-1.653-1.048-3.94-.74-5.63.346q.05-.249.07-.504c1.235-.815 2.595-1.3 4.162-1.504-1.38-.477-2.98-.074-4.182.84a5 5 0 0 0-.106-.55c.923-1.214 1.715-3.43 1.24-3.93-.474-.501-2.638.106-3.956.923a7.9 7.9 0 0 0-3.587-.843c-1.345 0-2.585.316-3.614.843-.989-.613-2.467-1.123-3.334-1.117m4.47 3.78A1.7 1.7 0 0 1 11.22 7.41a1.7 1.7 0 0 1-1.688 1.687 1.7 1.7 0 0 1-1.69-1.687 1.7 1.7 0 0 1 1.69-1.688m4.957 0a1.7 1.7 0 0 1 1.688 1.688c0 .923-.738 1.687-1.688 1.687a1.7 1.7 0 0 1-1.687-1.687 1.7 1.7 0 0 1 1.687-1.688M9.53 6.776c-.195 0-.35.37-.35.844 0 .475.155.844.35.844s.35-.37.35-.844c0-.475-.156-.844-.35-.844m4.902 0c-.195 0-.35.37-.35.844 0 .475.155.844.35.844s.35-.37.35-.844c0-.475-.156-.844-.35-.844m-6.109 3.589c-.167.525-.57.883-.973 1.055-.388.166-.75.18-1.063.2a2 2 0 0 1-.4.367v9.342a.73.73 0 0 0 .73.729h10.767a.73.73 0 0 0 .73-.729v-9.342q-.22-.15-.398-.367c-.314-.018-.676-.034-1.065-.2a1.73 1.73 0 0 1-.972-1.055Zm-.249 2.273a.44.44 0 0 1 .276.117l2.736 2.734a.44.44 0 0 1 0 .62L8.35 18.844c-.413.413-1.033-.207-.62-.62l2.428-2.425-2.428-2.426a.438.438 0 0 1 .344-.736m4.31 5.459h3.869c.556.027.556.848 0 .875h-3.87c-.556-.027-.556-.848 0-.875"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The terminal; one hard shadow, as Hype's slides. -->
    <rect x="84" y="84" width="344" height="344" rx="26" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="84" y="84" width="344" height="344" rx="26" fill="{{ icon_body }}" stroke="{{ icon_edge }}" stroke-width="3"/>
    <g transform="translate(132 132) scale(10.3333)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.7742)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_103

install_new_file "icons/papercraft/libreoffice-base.svg.tpl" 644 <<'HEXCIRI_EOF_165_104'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>LibreOffice Base</title>
  <desc>A pale document page with a stacked database cylinder in the main color and a top cap in the highlight, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The page; one hard shadow, as Hype's slides. -->
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_paper }}"/>
    <!-- Database cylinder; one hard shadow. -->
    <path d="M150 162A106 38 0 0 1 362 162V346A106 38 0 0 1 150 346Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <path d="M150 162A106 38 0 0 1 362 162V346A106 38 0 0 1 150 346Z" fill="url(#main)"/>
    <!-- Divider grooves between rows. -->
    <path d="M150 226A106 38 0 0 0 362 226" fill="none" stroke="{{ icon_paper }}" stroke-width="14"/>
    <path d="M150 288A106 38 0 0 0 362 288" fill="none" stroke="{{ icon_paper }}" stroke-width="14"/>
    <!-- Top cap in highlight. -->
    <ellipse cx="256" cy="162" rx="106" ry="38" fill="{{ icon_mark }}"/>
  </g>
</svg>
HEXCIRI_EOF_165_104

install_new_file "icons/papercraft/libreoffice-draw.svg.tpl" 644 <<'HEXCIRI_EOF_165_105'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>LibreOffice Draw</title>
  <desc>A pale document page with overlapping geometric shapes in the main color, highlight, and body tone, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The page; one hard shadow, as Hype's slides. -->
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_paper }}"/>
    <!-- Rounded square behind. -->
    <rect x="218" y="218" width="150" height="150" rx="18" fill="{{ icon_shadow }}" transform="translate(0 7)"/>
    <rect x="218" y="218" width="150" height="150" rx="18" fill="{{ icon_body }}"/>
    <!-- Circle in main color. -->
    <circle cx="212" cy="198" r="76" fill="{{ icon_shadow }}" transform="translate(0 7)"/>
    <circle cx="212" cy="198" r="76" fill="url(#main)"/>
    <!-- Triangle in highlight. -->
    <path d="M236 226L330 378H142Z" fill="{{ icon_shadow }}" stroke="{{ icon_shadow }}" stroke-width="18" stroke-linejoin="round" transform="translate(0 7)"/>
    <path d="M236 226L330 378H142Z" fill="{{ icon_mark }}" stroke="{{ icon_mark }}" stroke-width="18" stroke-linejoin="round"/>
  </g>
</svg>
HEXCIRI_EOF_165_105

install_new_file "icons/papercraft/libreoffice-math.svg.tpl" 644 <<'HEXCIRI_EOF_165_106'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>LibreOffice Math</title>
  <desc>A pale document page with a radical sign in the main color and a variable and formula bar in the highlight, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The page; one hard shadow, as Hype's slides. -->
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <rect x="100" y="76" width="312" height="360" rx="20" fill="{{ icon_paper }}"/>
    <!-- Square-root radical. -->
    <path d="M140 246L176 246L208 326L252 162H366" fill="none" stroke="{{ icon_shadow }}" stroke-width="28" stroke-linecap="round" stroke-linejoin="round" transform="translate(0 7)"/>
    <path d="M140 246L176 246L208 326L252 162H366" fill="none" stroke="url(#main)" stroke-width="28" stroke-linecap="round" stroke-linejoin="round"/>
    <!-- x inside the radical, in the highlight. -->
    <path d="M276 226L346 312M346 226L276 312" fill="none" stroke="{{ icon_shadow }}" stroke-width="26" stroke-linecap="round" transform="translate(0 7)"/>
    <path d="M276 226L346 312M346 226L276 312" fill="none" stroke="{{ icon_mark }}" stroke-width="26" stroke-linecap="round"/>
    <!-- Formula bars below. -->
    <rect x="148" y="366" width="216" height="16" rx="8" fill="{{ icon_ink }}" opacity=".55"/>
  </g>
</svg>
HEXCIRI_EOF_165_106

install_new_file "icons/papercraft/libreoffice-startcenter.svg.tpl" 644 <<'HEXCIRI_EOF_165_107'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>LibreOffice</title>
  <desc>A pale document page with a folded corner in the main color and a four-tile suite grid inside, each piece with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The page; one hard shadow, as Hype's slides. -->
    <path d="M120 76H326L412 162V416A20 20 0 0 1 392 436H120A20 20 0 0 1 100 416V96A20 20 0 0 1 120 76Z" fill="{{ icon_shadow }}" transform="translate(0 8)"/>
    <path d="M120 76H326L412 162V416A20 20 0 0 1 392 436H120A20 20 0 0 1 100 416V96A20 20 0 0 1 120 76Z" fill="{{ icon_paper }}"/>
    <!-- Folded corner. -->
    <path d="M326 76L412 162H346A20 20 0 0 1 326 142Z" fill="url(#main)"/>
    <!-- Suite tiles. -->
    <g fill="{{ icon_shadow }}" transform="translate(0 6)">
      <rect x="142" y="188" width="100" height="96" rx="16"/>
      <rect x="262" y="188" width="100" height="96" rx="16"/>
      <rect x="142" y="302" width="100" height="96" rx="16"/>
      <rect x="262" y="302" width="100" height="96" rx="16"/>
    </g>
    <rect x="142" y="188" width="100" height="96" rx="16" fill="url(#main)"/>
    <rect x="262" y="188" width="100" height="96" rx="16" fill="{{ icon_mark }}"/>
    <rect x="142" y="302" width="100" height="96" rx="16" fill="{{ icon_body }}"/>
    <rect x="262" y="302" width="100" height="96" rx="16" fill="{{ icon_ink }}"/>
  </g>
</svg>
HEXCIRI_EOF_165_107

install_new_file "icons/papercraft/lmstudio-bin.svg.tpl" 644 <<'HEXCIRI_EOF_165_108'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>LM Studio</title>
  <desc>LM Studio's mark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M17.602 1.5Q18.633 1.5 19.5 1.875Q20.391 2.273 21.07 2.93Q21.727 3.609 22.125 4.5Q22.5 5.367 22.5 6.398L22.5 17.602Q22.5 18.633 22.125 19.5Q21.727 20.391 21.07 21.07Q20.391 21.727 19.5 22.125Q18.633 22.5 17.602 22.5L6.398 22.5Q5.367 22.5 4.5 22.125Q3.609 21.727 2.93 21.07Q2.273 20.391 1.875 19.5Q1.5 18.633 1.5 17.602L1.5 6.398Q1.5 5.367 1.875 4.5Q2.273 3.609 2.93 2.93Q3.609 2.273 4.5 1.875Q5.367 1.5 6.398 1.5ZM6.398 3.258Q5.062 3.281 4.172 4.172Q3.281 5.062 3.258 6.398L3.258 17.602Q3.281 18.938 4.172 19.828Q5.062 20.719 6.398 20.742L17.602 20.742Q18.938 20.719 19.828 19.828Q20.719 18.938 20.742 17.602L20.742 6.398Q20.719 5.062 19.828 4.172Q18.938 3.281 17.602 3.258ZM15.141 5.695Q15.586 5.719 15.891 6Q16.195 6.305 16.195 6.75Q16.195 7.195 15.891 7.5Q15.586 7.781 15.141 7.805L6.047 7.805Q5.602 7.781 5.297 7.5Q5.016 7.195 4.992 6.75Q5.016 6.305 5.297 6Q5.602 5.719 6.047 5.695ZM17.953 9.211Q18.398 9.211 18.703 9.516Q18.984 9.797 19.008 10.242Q18.984 10.688 18.703 10.992Q18.398 11.297 17.953 11.297L8.859 11.297Q8.414 11.297 8.109 10.992Q7.805 10.688 7.805 10.242Q7.805 9.797 8.109 9.516Q8.414 9.211 8.859 9.211ZM15.141 12.703Q15.586 12.703 15.891 13.008Q16.195 13.312 16.195 13.758Q16.195 14.203 15.891 14.484Q15.586 14.789 15.141 14.789L6.047 14.789Q5.602 14.789 5.297 14.484Q5.016 14.203 4.992 13.758Q5.016 13.312 5.297 13.008Q5.602 12.703 6.047 12.703ZM17.953 16.195Q18.398 16.219 18.703 16.5Q18.984 16.805 19.008 17.25Q18.984 17.695 18.703 18Q18.398 18.281 17.953 18.305L8.859 18.305Q8.414 18.281 8.109 18Q7.805 17.695 7.805 17.25Q7.805 16.805 8.109 16.5Q8.414 16.219 8.859 16.195Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(59.4286 59.4286) scale(16.381)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.4884)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_108

install_new_file "icons/papercraft/microsoft-edge.svg.tpl" 644 <<'HEXCIRI_EOF_165_109'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft Edge</title>
  <desc>Microsoft Edge's wave on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M21.86 17.86q.14 0 .25.12.1.13.1.25t-.11.33l-.32.46-.43.53-.44.5q-.21.25-.38.42l-.22.23q-.58.53-1.34 1.04-.76.51-1.6.91-.86.4-1.74.64t-1.67.24q-.9 0-1.69-.28-.8-.28-1.48-.78-.68-.5-1.22-1.17-.53-.66-.92-1.44-.38-.77-.58-1.6-.2-.83-.2-1.67 0-1 .32-1.96.33-.97.87-1.8.14.95.55 1.77.41.82 1.02 1.5.6.68 1.38 1.21.78.54 1.64.9.86.36 1.77.56.92.2 1.8.2 1.12 0 2.18-.24 1.06-.23 2.06-.72l.2-.1.2-.05zm-15.5-1.27q0 1.1.27 2.15.27 1.06.78 2.03.51.96 1.24 1.77.74.82 1.66 1.4-1.47-.2-2.8-.74-1.33-.55-2.48-1.37-1.15-.83-2.08-1.9-.92-1.07-1.58-2.33T.36 14.94Q0 13.54 0 12.06q0-.81.32-1.49.31-.68.83-1.23.53-.55 1.2-.96.66-.4 1.35-.66.74-.27 1.5-.39.78-.12 1.55-.12.7 0 1.42.1.72.12 1.4.35.68.23 1.32.57.63.35 1.16.83-.35 0-.7.07-.33.07-.65.23v-.02q-.63.28-1.2.74-.57.46-1.05 1.04-.48.58-.87 1.26-.38.67-.65 1.39-.27.71-.42 1.44-.15.72-.15 1.38zM11.96.06q1.7 0 3.33.39 1.63.38 3.07 1.15 1.43.77 2.62 1.93 1.18 1.16 1.98 2.7.49.94.76 1.96.28 1 .28 2.08 0 .89-.23 1.7-.24.8-.69 1.48-.45.68-1.1 1.22-.64.53-1.45.88-.54.24-1.11.36-.58.13-1.16.13-.42 0-.97-.03-.54-.03-1.1-.12-.55-.1-1.05-.28-.5-.19-.84-.5-.12-.09-.23-.24-.1-.16-.1-.33 0-.15.16-.35.16-.2.35-.5.2-.28.36-.68.16-.4.16-.95 0-1.06-.4-1.96-.4-.91-1.06-1.64-.66-.74-1.52-1.28-.86-.55-1.79-.89-.84-.3-1.72-.44-.87-.14-1.76-.14-1.55 0-3.06.45T.94 7.55q.71-1.74 1.81-3.13 1.1-1.38 2.52-2.35Q6.68 1.1 8.37.58q1.7-.52 3.58-.52Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_109

install_new_file "icons/papercraft/microsoft-excel.svg.tpl" 644 <<'HEXCIRI_EOF_165_110'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft Excel</title>
  <desc>Microsoft Excel's sheet on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M23 1.5q.41 0 .7.3.3.29.3.7v19q0 .41-.3.7-.29.3-.7.3H7q-.41 0-.7-.3-.3-.29-.3-.7V18H1q-.41 0-.7-.3-.3-.29-.3-.7V7q0-.41.3-.7Q.58 6 1 6h5V2.5q0-.41.3-.7.29-.3.7-.3zM6 13.28l1.42 2.66h2.14l-2.38-3.87 2.34-3.8H7.46l-1.3 2.4-.05.08-.04.09-.64-1.28-.66-1.29H2.59l2.27 3.82-2.48 3.85h2.16zM14.25 21v-3H7.5v3zm0-4.5v-3.75H12v3.75zm0-5.25V7.5H12v3.75zm0-5.25V3H7.5v3zm8.25 15v-3h-6.75v3zm0-4.5v-3.75h-6.75v3.75zm0-5.25V7.5h-6.75v3.75zm0-5.25V3h-6.75v3Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(89 89) scale(13.9167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5749)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_110

install_new_file "icons/papercraft/microsoft-onedrive.svg.tpl" 644 <<'HEXCIRI_EOF_165_111'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft OneDrive</title>
  <desc>Microsoft OneDrive's cloud on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M19.453 9.95q.961.058 1.787.468.826.41 1.442 1.066.615.657.966 1.512.352.856.352 1.816 0 1.008-.387 1.893-.386.885-1.049 1.547-.662.662-1.546 1.049-.885.387-1.893.387H6q-1.242 0-2.332-.475-1.09-.475-1.904-1.29-.815-.814-1.29-1.903Q0 14.93 0 13.688q0-.985.31-1.887.311-.903.862-1.658.55-.756 1.324-1.325.774-.568 1.711-.861.434-.129.85-.187.416-.06.861-.082h.012q.515-.786 1.207-1.413.691-.627 1.5-1.066.808-.44 1.705-.668.896-.229 1.845-.229 1.278 0 2.456.417 1.177.416 2.144 1.16.967.744 1.658 1.78.692 1.038 1.008 2.28zm-7.265-4.137q-1.325 0-2.52.544-1.195.545-2.04 1.565.446.117.85.299.405.181.792.416l4.78 2.86 2.731-1.15q.27-.117.545-.204.276-.088.58-.147-.293-.937-.855-1.705-.563-.768-1.319-1.318-.755-.551-1.658-.856-.902-.304-1.886-.304zM2.414 16.395l9.914-4.184-3.832-2.297q-.586-.351-1.23-.539-.645-.188-1.325-.188-.914 0-1.722.364-.809.363-1.412.978-.604.616-.955 1.436-.352.82-.352 1.723 0 .703.234 1.423.235.721.68 1.284zm16.711 1.793q.563 0 1.078-.176.516-.176.961-.516l-7.23-4.324-10.301 4.336q.527.328 1.13.504.604.175 1.237.175zm3.012-1.852q.363-.727.363-1.523 0-.774-.293-1.407t-.791-1.072q-.498-.44-1.166-.68-.668-.24-1.406-.24-.422 0-.838.1t-.815.252q-.398.152-.785.334-.386.181-.761.345Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(80 80) scale(14.6667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5455)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_111

install_new_file "icons/papercraft/microsoft-outlook.svg.tpl" 644 <<'HEXCIRI_EOF_165_112'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft Outlook</title>
  <desc>Microsoft Outlook's envelope on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M7.88 12.04q0 .45-.11.87-.1.41-.33.74-.22.33-.58.52-.37.2-.87.2t-.85-.2q-.35-.21-.57-.55-.22-.33-.33-.75-.1-.42-.1-.86t.1-.87q.1-.43.34-.76.22-.34.59-.54.36-.2.87-.2t.86.2q.35.21.57.55.22.34.31.77.1.43.1.88zM24 12v9.38q0 .46-.33.8-.33.32-.8.32H7.13q-.46 0-.8-.33-.32-.33-.32-.8V18H1q-.41 0-.7-.3-.3-.29-.3-.7V7q0-.41.3-.7Q.58 6 1 6h6.5V2.55q0-.44.3-.75.3-.3.75-.3h12.9q.44 0 .75.3.3.3.3.75V10.85l1.24.72h.01q.1.07.18.18.07.12.07.25zm-6-8.25v3h3v-3zm0 4.5v3h3v-3zm0 4.5v1.83l3.05-1.83zm-5.25-9v3h3.75v-3zm0 4.5v3h3.75v-3zm0 4.5v2.03l2.41 1.5 1.34-.8v-2.73zM9 3.75V6h2l.13.01.12.04v-2.3zM5.98 15.98q.9 0 1.6-.3.7-.32 1.19-.86.48-.55.73-1.28.25-.74.25-1.61 0-.83-.25-1.55-.24-.71-.71-1.24t-1.15-.83q-.68-.3-1.55-.3-.92 0-1.64.3-.71.3-1.2.85-.5.54-.75 1.3-.25.74-.25 1.63 0 .85.26 1.56.26.72.74 1.23.48.52 1.17.81.69.3 1.56.3zM7.5 21h12.39L12 16.08V17q0 .41-.3.7-.29.3-.7.3H7.5zm15-.13v-7.24l-5.9 3.54Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(89 89) scale(13.9167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5749)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_112

install_new_file "icons/papercraft/microsoft-powerpoint.svg.tpl" 644 <<'HEXCIRI_EOF_165_113'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft PowerPoint</title>
  <desc>Microsoft PowerPoint's slide on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M13.5 1.5q1.453 0 2.795.375 1.342.375 2.508 1.06 1.166.686 2.12 1.641.956.955 1.641 2.121.686 1.166 1.061 2.508Q24 10.547 24 12q0 1.453-.375 2.795-.375 1.342-1.06 2.508-.686 1.166-1.641 2.12-.955.956-2.121 1.641-1.166.686-2.508 1.061-1.342.375-2.795.375-1.29 0-2.52-.305-1.23-.304-2.337-.884-1.108-.58-2.063-1.418-.955-.838-1.693-1.893H.997q-.411 0-.704-.293T0 17.004V6.996q0-.41.293-.703T.996 6h3.89q.739-1.055 1.694-1.893.955-.837 2.063-1.418 1.107-.58 2.337-.884Q12.21 1.5 13.5 1.5zm.75 1.535v8.215h8.215q-.14-1.64-.826-3.076-.686-1.436-1.782-2.531-1.095-1.096-2.537-1.782-1.441-.685-3.07-.826zm-5.262 7.57q0-.68-.228-1.166-.229-.486-.627-.79-.399-.305-.938-.446-.539-.14-1.172-.14H2.848v7.863h1.84v-2.742H5.93q.574 0 1.119-.17t.978-.493q.434-.322.698-.802.263-.48.263-1.114zM13.5 21q1.172 0 2.262-.287t2.056-.82q.967-.534 1.776-1.278.808-.744 1.418-1.664.61-.92.984-1.986.375-1.067.469-2.227h-9.703V3.035q-1.735.14-3.27.908T6.797 6h4.207q.41 0 .703.293t.293.703v10.008q0 .41-.293.703t-.703.293H6.797q.644.715 1.412 1.271.768.557 1.623.944.855.387 1.781.586Q12.54 21 13.5 21zM5.812 9.598q.575 0 .915.228.34.229.34.838 0 .27-.124.44-.123.17-.31.275-.188.105-.422.146-.234.041-.445.041H4.687V9.598Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(89 89) scale(13.9167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5749)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_113

install_new_file "icons/papercraft/microsoft-teams.svg.tpl" 644 <<'HEXCIRI_EOF_165_114'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft Teams</title>
  <desc>Microsoft Teams' mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M20.625 8.127q-.55 0-1.025-.205-.475-.205-.832-.563-.358-.357-.563-.832Q18 6.053 18 5.502q0-.54.205-1.02t.563-.837q.357-.358.832-.563.474-.205 1.025-.205.54 0 1.02.205t.837.563q.358.357.563.837.205.48.205 1.02 0 .55-.205 1.025-.205.475-.563.832-.357.358-.837.563-.48.205-1.02.205zm0-3.75q-.469 0-.797.328-.328.328-.328.797 0 .469.328.797.328.328.797.328.469 0 .797-.328.328-.328.328-.797 0-.469-.328-.797-.328-.328-.797-.328zM24 10.002v5.578q0 .774-.293 1.46-.293.685-.803 1.194-.51.51-1.195.803-.686.293-1.459.293-.445 0-.908-.105-.463-.106-.85-.329-.293.95-.855 1.729-.563.78-1.319 1.336-.756.557-1.67.861-.914.305-1.898.305-1.148 0-2.162-.398-1.014-.399-1.805-1.102-.79-.703-1.312-1.664t-.674-2.086h-5.8q-.411 0-.704-.293T0 16.881V6.873q0-.41.293-.703t.703-.293h8.59q-.34-.715-.34-1.5 0-.727.275-1.365.276-.639.75-1.114.475-.474 1.114-.75.638-.275 1.365-.275t1.365.275q.639.276 1.114.75.474.475.75 1.114.275.638.275 1.365t-.275 1.365q-.276.639-.75 1.113-.475.475-1.114.75-.638.276-1.365.276-.188 0-.375-.024-.188-.023-.375-.058v1.078h10.875q.469 0 .797.328.328.328.328.797zM12.75 2.373q-.41 0-.78.158-.368.158-.638.434-.27.275-.428.639-.158.363-.158.773 0 .41.158.78.159.368.428.638.27.27.639.428.369.158.779.158.41 0 .773-.158.364-.159.64-.428.274-.27.433-.639.158-.369.158-.779 0-.41-.158-.773-.159-.364-.434-.64-.275-.275-.639-.433-.363-.158-.773-.158zM6.937 9.814h2.25V7.94H2.814v1.875h2.25v6h1.875zm10.313 7.313v-6.75H12v6.504q0 .41-.293.703t-.703.293H8.309q.152.809.556 1.5.405.691.985 1.19.58.497 1.318.779.738.281 1.582.281.926 0 1.746-.352.82-.351 1.436-.966.615-.616.966-1.43.352-.815.352-1.752zm5.25-1.547v-5.203h-3.75v6.855q.305.305.691.452.387.146.809.146.469 0 .879-.176.41-.175.715-.48.304-.305.48-.715t.176-.879Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(87 87) scale(14.0833)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.568)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_114

install_new_file "icons/papercraft/microsoft-word.svg.tpl" 644 <<'HEXCIRI_EOF_165_115'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Microsoft Word</title>
  <desc>Microsoft Word's document on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M23.004 1.5q.41 0 .703.293t.293.703v19.008q0 .41-.293.703t-.703.293H6.996q-.41 0-.703-.293T6 21.504V18H.996q-.41 0-.703-.293T0 17.004V6.996q0-.41.293-.703T.996 6H6V2.496q0-.41.293-.703t.703-.293zM6.035 11.203l1.442 4.735h1.64l1.57-7.876H9.036l-.937 4.653-1.325-4.5H5.38l-1.406 4.523-.938-4.675H1.312l1.57 7.874h1.641zM22.5 21v-3h-15v3zm0-4.5v-3.75H12v3.75zm0-5.25V7.5H12v3.75zm0-5.25V3h-15v3Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(89 89) scale(13.9167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5749)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_115

install_new_file "icons/papercraft/minecraft-launcher.svg.tpl" 644 <<'HEXCIRI_EOF_165_116'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Minecraft</title>
  <desc>An isometric grass block seen from above: a grass top in the highlight, earth sides in the main color and shade, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <!-- The block; one hard shadow, as Hype's slides. -->
    <polygon points="256,82 406,168 406,342 256,428 106,342 106,168" fill="{{ icon_shadow }}" transform="translate(0 10)"/>
    <!-- Earth faces. -->
    <polygon points="106,168 256,254 256,428 106,342" fill="url(#main)"/>
    <polygon points="256,254 406,168 406,342 256,428" fill="url(#main)"/>
    <polygon points="256,254 406,168 406,342 256,428" fill="{{ icon_shadow }}" opacity=".32"/>
    <!-- Grass top and jagged overhang. -->
    <polygon points="256,82 406,168 256,254 106,168" fill="{{ icon_mark }}"/>
    <path d="M106 168L256 254V292L224 274V258L192 240V268L158 248V224L132 209V230L106 215Z" fill="{{ icon_mark }}" opacity=".88"/>
    <path d="M256 254L406 168V214L378 230V209L346 227V254L314 272V248L284 265V290L256 306Z" fill="{{ icon_mark }}" opacity=".68"/>
  </g>
</svg>
HEXCIRI_EOF_165_116

install_new_file "icons/papercraft/net.lutris.Lutris.svg.tpl" 644 <<'HEXCIRI_EOF_165_117'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Lutris</title>
  <desc>Lutris' otter on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="m21.231 18.89.001-.002c-1.293 3.243-5.218 5.232-9.447 5.105C5.3 23.993 0 18.48 0 11.906S5.276.001 11.785.001c1.793 0 3.493.406 5.015 1.13.081-.177.271-.544.451-.557.238-.017.374.137.526.309.154.172.46.429.46.429s1.393-.481 2.955.377c1.563.858 1.783 1.116 2.09 1.716.152.301.195.829.2 1.282a.796.796 0 0 0-.07-.003c-.496 0-.96.455-.96 1.08 0 .263.082.496.215.678l-.01.007a1.505 1.505 0 0 0-.132.01 18.704 18.704 0 0 0-.389-.142 2.53 2.53 0 0 1-.82-.472 1.402 1.402 0 0 0-1.196-2.112c-.383 0-.73.156-.982.41-.472-.271-1.174-.482-2.527-.565l-.407-.011c-2.282.012-3.611.279-5.979 1.301-.603.283-1.206.615-1.785 1.001-.423.3-.639.67-.709 1.137a1.326 1.326 0 0 0 1.23 1.373h.042c1.27.06 2.039 1.99 2.063 2.497.004.05.004.023.003.08-.032.727-.37 1.267-1.088 1.246a1.231 1.231 0 0 1-.976-.494c-.063-.077-.103-.172-.159-.254-.666-1.081-1.732-1.36-2.771-1.523-.438-.068-1.073-.122-1.31.25a8.28 8.28 0 0 0-.577 3.063c-.02 5.036 4.041 9.118 9.026 9.118 2.575 0 5.349-.952 6.993-2.7l-.035.03c-1.772 1.473-4.66 1.941-6.027 1.941-4.302 0-7.818-3.232-7.818-7.578 0-1.276.288-2.396.814-3.36.495.183.947.483 1.28 1.022a.24.24 0 0 0 .013.021c.064.092.111.197.182.284.424.524.881.658 1.342.68h.01c.43.013.768-.12 1.024-.342.347-.3.55-.79.577-1.382v-.014c.002-.085 0-.053-.004-.112-.024-.376-.333-1.318-.906-2.027-.266-.331-.587-.607-.95-.774l.12-.074c.756-.457 2.364-.977 4.592-.638 1.13.173 2.055.419 3.483.879 1.657.534 2.579 1.279 3.854 1.427.15.017.301.018.45.003.41 1.129.634 2.35.634 3.621 0 2.068-.59 3.995-1.611 5.62zm1.947-12.274s-.115.201-.364.322c-.103.05-.282-.075-.45.1-.359.726.516 1.332.923 1.315.408-.017.73-.432.712-.793-.017-.558-.82-.944-.82-.944zm.234-1.432c.255 0 .462.26.462.58 0 .32-.207.58-.462.58-.254 0-.46-.26-.46-.58 0-.32.206-.58.46-.58zm-3.292-.951c.492 0 .89.403.89.9a.895.895 0 0 1-.89.898.895.895 0 0 1-.89-.899c0-.496.399-.899.89-.899z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(83 83) scale(14.4167)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5549)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_117

install_new_file "icons/papercraft/openclaw.svg.tpl" 644 <<'HEXCIRI_EOF_165_118'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>OpenClaw</title>
  <desc>OpenClaw's lobster on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M12 3.258Q10.031 3.258 8.555 3.973Q7.078 4.688 6.094 5.871Q5.109 7.055 4.617 8.438Q4.125 9.82 4.125 11.133Q4.125 12.445 4.57 13.711Q5.016 14.977 5.766 16.055Q6.516 17.133 7.453 17.906Q8.391 18.68 9.375 19.008L9.375 20.742L11.133 20.742L11.133 19.008Q11.133 19.008 11.379 19.078Q11.625 19.148 12.035 19.16Q12.445 19.172 12.867 19.008L12.867 20.742L14.625 20.742L14.625 19.008Q15.609 18.68 16.547 17.906Q17.484 17.133 18.234 16.055Q18.984 14.977 19.43 13.711Q19.875 12.445 19.875 11.133Q19.875 9.82 19.383 8.438Q18.891 7.055 17.906 5.871Q16.922 4.688 15.445 3.973Q13.969 3.258 12 3.258ZM4.992 9.375Q3.68 8.93 2.953 9.258Q2.227 9.586 2.086 10.359Q1.945 11.133 2.367 12Q2.812 12.867 3.469 12.949Q4.125 13.031 4.781 12.516Q5.438 12 5.883 11.133Q6.258 10.195 5.953 9.785Q5.648 9.375 4.992 9.375ZM19.008 9.375Q18.352 9.375 18.047 9.785Q17.742 10.195 18.117 11.133Q18.562 12 19.219 12.516Q19.875 13.031 20.531 12.949Q21.188 12.867 21.633 12Q22.055 11.133 21.914 10.359Q21.773 9.586 21.047 9.258Q20.32 8.93 19.008 9.375ZM8.32 7.617Q8.32 7.195 8.625 6.891Q8.93 6.586 9.375 6.586Q9.82 6.586 10.125 6.891Q10.43 7.195 10.43 7.617Q10.43 8.062 10.125 8.367Q9.82 8.672 9.375 8.672Q8.93 8.672 8.625 8.367Q8.32 8.062 8.32 7.617ZM13.57 7.617Q13.57 7.195 13.875 6.891Q14.18 6.586 14.625 6.586Q15.07 6.586 15.375 6.891Q15.68 7.195 15.68 7.617Q15.68 8.062 15.375 8.367Q15.07 8.672 14.625 8.672Q14.18 8.672 13.875 8.367Q13.57 8.062 13.57 7.617Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(46.8732 46.8732) scale(17.4272)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.4591)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_118

install_new_file "icons/papercraft/org.ladybird.Ladybird.svg.tpl" 644 <<'HEXCIRI_EOF_165_119'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Ladybird</title>
  <desc>Ladybird's mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M298.51 512.00 C298.51 512.00 289.87 488.85 286.32 477.42 C282.77 465.99 279.69 454.52 277.23 443.44 C274.77 432.37 272.81 421.14 271.56 410.98 C270.32 400.81 269.73 391.14 269.76 382.44 C269.78 373.75 270.99 364.42 271.71 358.82 C272.42 353.22 273.09 352.01 274.04 348.82 C274.98 345.64 276.14 342.49 277.39 339.70 C278.65 336.90 280.00 334.42 281.55 332.06 C283.10 329.69 284.82 327.49 286.67 325.51 C288.53 323.53 290.56 321.74 292.68 320.20 C294.79 318.66 296.61 317.45 299.36 316.28 C302.12 315.11 305.82 313.80 309.20 313.17 C312.58 312.55 316.05 312.34 319.65 312.51 C323.24 312.68 326.92 313.23 330.76 314.19 C334.60 315.15 338.61 316.52 342.70 318.26 C346.80 320.01 350.95 322.12 355.31 324.66 C359.66 327.19 364.14 330.10 368.84 333.47 C373.54 336.83 378.35 340.55 383.51 344.84 C388.67 349.14 399.79 359.23 399.79 359.23 C399.79 359.23 410.06 350.63 415.32 346.77 C420.58 342.91 425.93 339.34 431.36 336.08 C436.79 332.83 442.43 329.83 447.90 327.26 C453.36 324.69 458.65 322.55 464.14 320.66 C469.63 318.76 475.28 317.16 480.86 315.91 C486.44 314.67 492.13 313.76 497.63 313.19 C503.13 312.62 508.33 312.38 513.85 312.47 C519.36 312.55 523.92 312.62 530.72 313.70 C537.52 314.78 546.68 316.50 554.65 318.96 C562.62 321.41 570.72 324.62 578.55 328.43 C586.37 332.24 593.99 336.66 601.60 341.79 C609.21 346.92 624.21 359.23 624.21 359.23 C624.21 359.23 646.79 339.96 653.91 334.37 C661.03 328.78 662.68 328.25 666.94 325.69 C671.21 323.14 675.50 320.87 679.51 319.05 C683.51 317.23 687.26 315.85 690.99 314.79 C694.72 313.73 698.38 313.02 701.90 312.69 C705.42 312.35 708.80 312.37 712.11 312.77 C715.42 313.17 719.02 314.15 721.75 315.08 C724.48 316.00 726.38 317.05 728.50 318.33 C730.63 319.61 732.63 321.10 734.50 322.76 C736.37 324.42 738.12 326.27 739.73 328.28 C741.33 330.29 742.31 330.99 744.13 334.82 C745.95 338.65 749.02 345.12 750.64 351.26 C752.26 357.39 753.39 363.18 753.85 371.62 C754.31 380.05 754.32 391.10 753.39 401.86 C752.47 412.62 750.74 424.22 748.32 436.17 C745.89 448.13 742.65 460.96 738.85 473.60 C735.04 486.24 725.49 512.00 725.49 512.00 C725.49 512.00 731.77 528.56 734.55 536.87 C737.32 545.18 739.90 553.68 742.13 561.87 C744.37 570.05 746.31 578.15 747.94 585.98 C749.56 593.81 750.90 601.50 751.90 608.86 C752.90 616.21 753.60 623.34 753.95 630.11 C754.31 636.88 754.34 643.43 754.03 649.48 C753.71 655.52 753.04 661.22 752.08 666.36 C751.11 671.51 750.17 675.61 748.24 680.34 C746.31 685.08 742.61 691.41 740.47 694.75 C738.34 698.10 737.23 698.70 735.42 700.41 C733.60 702.11 731.60 703.68 729.56 705.00 C727.52 706.33 725.42 707.44 723.17 708.37 C720.91 709.30 718.48 710.06 716.02 710.58 C713.57 711.11 711.02 711.42 708.43 711.51 C705.84 711.61 704.51 711.92 700.49 711.16 C696.46 710.40 689.98 709.16 684.28 706.95 C678.57 704.74 672.59 701.74 666.26 697.90 C659.94 694.05 653.36 689.42 646.35 683.90 C639.34 678.38 624.21 664.77 624.21 664.77 C624.21 664.77 614.97 672.54 610.25 676.07 C605.53 679.59 600.76 682.88 595.89 685.92 C591.03 688.96 586.06 691.78 581.06 694.32 C576.06 696.85 570.89 699.16 565.89 701.12 C560.89 703.09 556.03 704.70 551.05 706.10 C546.08 707.49 541.08 708.62 536.06 709.49 C531.03 710.35 525.96 710.94 520.90 711.26 C515.83 711.58 510.45 711.59 505.68 711.40 C500.91 711.22 496.86 710.82 492.28 710.16 C487.70 709.51 482.76 708.56 478.21 707.47 C473.67 706.39 469.48 705.17 465.01 703.64 C460.53 702.11 455.88 700.31 451.37 698.32 C446.86 696.33 442.36 694.10 437.95 691.69 C433.53 689.28 431.23 688.34 424.87 683.85 C418.52 679.37 399.79 664.77 399.79 664.77 C399.79 664.77 377.21 684.04 370.09 689.63 C362.97 695.22 361.32 695.75 357.06 698.31 C352.79 700.86 348.50 703.13 344.49 704.95 C340.49 706.77 336.74 708.15 333.01 709.21 C329.28 710.27 325.62 710.98 322.10 711.31 C318.58 711.65 315.20 711.63 311.89 711.23 C308.58 710.83 305.07 709.90 302.25 708.92 C299.43 707.94 297.24 706.76 294.97 705.34 C292.69 703.92 290.55 702.25 288.58 700.41 C286.62 698.56 284.84 696.56 283.16 694.27 C281.49 691.98 279.89 689.37 278.52 686.66 C277.15 683.95 275.99 681.17 274.93 678.02 C273.88 674.87 273.05 673.34 272.20 667.75 C271.34 662.15 269.95 653.14 269.79 644.43 C269.64 635.73 270.10 625.86 271.27 615.52 C272.44 605.18 274.37 593.72 276.83 582.39 C279.29 571.05 282.42 559.24 286.03 547.51 C289.65 535.78 298.51 512.00 298.51 512.00Z M319.33 466.20 C319.33 466.20 327.69 450.59 332.04 443.25 C336.38 435.90 340.76 428.97 345.39 422.11 C350.02 415.26 354.88 408.52 359.82 402.13 C364.76 395.75 375.04 383.80 375.04 383.80 C375.04 383.80 362.81 372.84 357.22 368.38 C351.63 363.92 346.40 360.13 341.50 357.04 C336.61 353.95 331.92 351.45 327.86 349.83 C323.80 348.21 319.42 347.64 317.13 347.31 C314.85 346.98 314.14 347.84 314.14 347.84 C314.14 347.84 311.92 349.54 311.92 349.54 C311.92 349.54 308.87 354.22 307.76 357.72 C306.64 361.22 305.75 365.77 305.23 370.54 C304.71 375.30 304.54 380.74 304.64 386.29 C304.73 391.84 305.13 397.61 305.82 403.83 C306.50 410.05 307.52 416.88 308.75 423.63 C309.99 430.38 311.48 437.23 313.24 444.33 C315.00 451.42 319.33 466.20 319.33 466.20Z M704.67 466.20 C704.67 466.20 709.00 451.42 710.76 444.33 C712.52 437.23 714.01 430.38 715.25 423.63 C716.48 416.88 717.50 410.05 718.18 403.83 C718.87 397.61 719.27 391.84 719.36 386.29 C719.46 380.74 719.29 375.30 718.77 370.54 C718.25 365.77 717.36 361.22 716.24 357.72 C715.13 354.22 712.08 349.54 712.08 349.54 C712.08 349.54 709.86 347.84 709.86 347.84 C709.86 347.84 709.15 346.98 706.87 347.31 C704.58 347.64 700.20 348.21 696.14 349.83 C692.08 351.45 687.39 353.95 682.50 357.04 C677.60 360.13 672.37 363.92 666.78 368.38 C661.19 372.84 648.96 383.80 648.96 383.80 C648.96 383.80 659.24 395.75 664.18 402.13 C669.12 408.52 673.98 415.26 678.61 422.11 C683.24 428.97 687.62 435.90 691.96 443.25 C696.31 450.59 704.67 466.20 704.67 466.20Z M624.17 408.36 C624.17 408.36 601.33 432.92 586.39 450.20 C571.46 467.47 534.57 512.00 534.57 512.00 C534.57 512.00 571.46 556.53 586.39 573.80 C601.33 591.08 624.17 615.64 624.17 615.64 C624.17 615.64 636.07 601.50 641.85 593.59 C647.63 585.68 653.48 576.94 658.86 568.17 C664.25 559.39 669.33 550.31 674.15 540.95 C678.97 531.59 687.80 512.00 687.80 512.00 C687.80 512.00 678.97 492.41 674.15 483.05 C669.33 473.69 664.25 464.61 658.86 455.83 C653.48 447.06 647.63 438.32 641.85 430.41 C636.07 422.50 624.17 408.36 624.17 408.36Z M599.39 383.85 C599.39 383.85 585.35 372.63 578.09 368.06 C570.84 363.48 563.18 359.48 555.88 356.41 C548.57 353.34 541.57 351.16 534.25 349.64 C526.94 348.13 519.42 347.31 512.00 347.31 C504.58 347.31 497.06 348.13 489.75 349.64 C482.43 351.16 475.43 353.34 468.12 356.41 C460.82 359.48 453.16 363.48 445.91 368.06 C438.65 372.63 424.61 383.85 424.61 383.85 C424.61 383.85 447.88 408.85 462.45 425.64 C477.01 442.43 512.00 484.59 512.00 484.59 C512.00 484.59 547.00 442.43 561.56 425.64 C576.13 408.84 599.39 383.85 599.39 383.85Z M399.83 408.36 C399.83 408.36 387.93 422.50 382.15 430.41 C376.37 438.32 370.52 447.06 365.14 455.83 C359.75 464.61 354.67 473.69 349.85 483.05 C345.03 492.41 336.20 512.00 336.20 512.00 C336.20 512.00 345.03 531.59 349.85 540.95 C354.67 550.31 359.75 559.39 365.14 568.17 C370.52 576.94 376.37 585.68 382.15 593.59 C387.93 601.50 399.83 615.64 399.83 615.64 C399.83 615.64 422.67 591.08 437.61 573.80 C452.54 556.53 489.43 512.00 489.43 512.00 C489.43 512.00 452.54 467.47 437.61 450.20 C422.67 432.92 399.83 408.36 399.83 408.36Z M319.33 557.80 C319.33 557.80 315.00 572.58 313.24 579.67 C311.48 586.77 309.99 593.62 308.75 600.37 C307.52 607.12 306.50 613.95 305.82 620.17 C305.13 626.39 304.73 632.16 304.64 637.71 C304.54 643.26 304.71 648.70 305.23 653.46 C305.75 658.23 306.64 662.78 307.76 666.28 C308.87 669.78 311.92 674.46 311.92 674.46 C311.92 674.46 314.14 676.16 314.14 676.16 C314.14 676.16 314.85 677.02 317.13 676.69 C319.42 676.36 323.80 675.79 327.86 674.17 C331.92 672.55 336.61 670.05 341.50 666.96 C346.40 663.87 351.63 660.08 357.22 655.62 C362.81 651.16 375.04 640.20 375.04 640.20 C375.04 640.20 364.76 628.25 359.82 621.87 C354.88 615.48 350.02 608.74 345.39 601.89 C340.76 595.03 336.38 588.10 332.04 580.75 C327.69 573.41 319.33 557.80 319.33 557.80Z M512.00 539.41 C512.00 539.41 477.00 581.57 462.44 598.36 C447.87 615.16 424.61 640.15 424.61 640.15 C424.61 640.15 438.65 651.37 445.91 655.94 C453.16 660.52 460.82 664.52 468.12 667.59 C475.43 670.66 482.43 672.84 489.75 674.36 C497.06 675.87 504.58 676.69 512.00 676.69 C519.42 676.69 526.94 675.87 534.25 674.36 C541.57 672.84 548.57 670.66 555.88 667.59 C563.18 664.52 570.84 660.52 578.09 655.94 C585.35 651.37 599.39 640.15 599.39 640.15 C599.39 640.15 576.12 615.15 561.55 598.36 C546.99 581.57 512.00 539.41 512.00 539.41Z M704.67 557.80 C704.67 557.80 696.31 573.41 691.96 580.75 C687.62 588.10 683.24 595.03 678.61 601.89 C673.98 608.74 669.12 615.48 664.18 621.87 C659.24 628.25 648.96 640.20 648.96 640.20 C648.96 640.20 661.19 651.16 666.78 655.62 C672.37 660.08 677.60 663.87 682.50 666.96 C687.39 670.05 692.08 672.55 696.14 674.17 C700.20 675.79 704.58 676.36 706.87 676.69 C709.15 677.02 709.86 676.16 709.86 676.16 C709.86 676.16 712.08 674.46 712.08 674.46 C712.08 674.46 715.13 669.78 716.24 666.28 C717.36 662.78 718.25 658.23 718.77 653.46 C719.29 648.70 719.46 643.26 719.36 637.71 C719.27 632.16 718.87 626.39 718.18 620.17 C717.50 613.95 716.48 607.12 715.25 600.37 C714.01 593.62 712.52 586.77 710.76 579.67 C709.00 572.58 704.67 557.80 704.67 557.80Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(-105.5093 -105.8551) scale(0.7062)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 11.328)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_119

install_new_file "icons/papercraft/perplexity.svg.tpl" 644 <<'HEXCIRI_EOF_165_120'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Perplexity</title>
  <desc>Perplexity's mark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M21.094 16.805L18.562 16.805L18.562 22.477L12.516 17.062L12.516 22.359L11.484 22.359L11.484 16.945L5.438 22.5L5.438 16.805L2.906 16.805L2.906 7.711L5.438 7.711L5.438 1.5L11.484 7.055L11.484 1.641L12.516 1.641L12.516 7.125L19.078 1.57L19.078 7.711L21.094 7.711ZM13.383 7.711L18.07 7.711L18.07 3.75ZM6.445 7.711L10.711 7.711L6.445 3.797ZM5.438 15.797L5.438 14.062L10.781 8.719L3.914 8.719L3.914 15.797ZM11.484 15.562L11.484 9.422L6.445 14.484L6.445 16.805L6.445 20.203ZM17.555 14.484L12.516 9.422L12.516 15.727L17.555 20.227ZM20.086 8.719L13.219 8.719L18.562 14.062L18.562 15.797L20.086 15.797Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(59.4286 59.4286) scale(16.381)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.4884)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_120

install_new_file "icons/papercraft/steam.svg.tpl" 644 <<'HEXCIRI_EOF_165_121'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Steam</title>
  <desc>Steam's piston arm on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M11.979 0C5.678 0 .511 4.86.022 11.037l6.432 2.658c.545-.371 1.203-.59 1.912-.59.063 0 .125.004.188.006l2.861-4.142V8.91c0-2.495 2.028-4.524 4.524-4.524 2.494 0 4.524 2.031 4.524 4.527s-2.03 4.525-4.524 4.525h-.105l-4.076 2.911c0 .052.004.105.004.159 0 1.875-1.515 3.396-3.39 3.396-1.635 0-3.016-1.173-3.331-2.727L.436 15.27C1.862 20.307 6.486 24 11.979 24c6.627 0 11.999-5.373 11.999-12S18.605 0 11.979 0zM7.54 18.21l-1.473-.61c.262.543.714.999 1.314 1.25 1.297.539 2.793-.076 3.332-1.375.263-.63.264-1.319.005-1.949s-.75-1.121-1.377-1.383c-.624-.26-1.29-.249-1.878-.03l1.523.63c.956.4 1.409 1.5 1.009 2.455-.397.957-1.497 1.41-2.454 1.012H7.54zm11.415-9.303c0-1.662-1.353-3.015-3.015-3.015-1.665 0-3.015 1.353-3.015 3.015 0 1.665 1.35 3.015 3.015 3.015 1.663 0 3.015-1.35 3.015-3.015zm-5.273-.005c0-1.252 1.013-2.266 2.265-2.266 1.249 0 2.266 1.014 2.266 2.266 0 1.251-1.017 2.265-2.266 2.265-1.253 0-2.265-1.014-2.265-2.265z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_121

install_new_file "icons/papercraft/sublime-text.svg.tpl" 644 <<'HEXCIRI_EOF_165_122'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Sublime Text</title>
  <desc>Sublime Text's S on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M20.953.004a.397.397 0 0 0-.18.017L3.225 5.585c-.175.055-.323.214-.402.398a.42.42 0 0 0-.06.22v5.726a.42.42 0 0 0 .06.22c.079.183.227.341.402.397l7.454 2.364-7.454 2.363c-.255.08-.463.374-.463.655v5.688c0 .282.208.444.463.363l17.55-5.565c.237-.075.426-.336.452-.6.003-.022.013-.04.013-.065V12.06c0-.281-.208-.575-.463-.656L13.4 9.065l7.375-2.339c.255-.08.462-.375.462-.656V.384c0-.211-.117-.355-.283-.38z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_122

install_new_file "icons/papercraft/t3code.svg.tpl" 644 <<'HEXCIRI_EOF_165_123'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>T3 Code</title>
  <desc>T3 Code's mark on its own, as ChatGPT's knot, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M1.5 3.539Q1.5 3.492 1.547 3.492Q1.57 3.492 1.57 3.492Q1.57 3.516 1.547 3.539Q1.5 3.586 1.5 3.539ZM2.672 8.531L7.781 8.531L12.914 8.531L12.914 9.656L12.914 10.758L11.039 10.758L9.164 10.758L9.164 15.539L9.164 20.32L7.805 20.32L6.445 20.32L6.445 15.539L6.445 10.758L4.547 10.758L2.672 10.758L2.672 9.656ZM13.734 8.531L17.859 8.531L21.984 8.531L21.984 9.422L21.961 10.312L21.516 10.828Q20.227 12.305 19.758 12.82Q19.312 13.359 19.383 13.336Q19.453 13.359 19.688 13.406Q21.047 13.688 21.82 14.672Q22.523 15.516 22.5 16.711Q22.5 17.32 22.336 17.812Q22.078 18.609 21.492 19.195Q20.414 20.273 18.492 20.461Q18.188 20.508 17.648 20.508Q17.109 20.508 16.781 20.461Q15.75 20.367 14.836 20.086Q13.945 19.781 13.289 19.359L13.148 19.242L13.664 18.234Q13.898 17.789 14.039 17.484Q14.18 17.203 14.203 17.18Q14.227 17.18 14.438 17.32Q15.516 18 16.898 18.188Q17.156 18.211 17.531 18.211Q17.906 18.211 18.141 18.188Q19.711 17.93 19.781 16.734Q19.781 16.172 19.383 15.773Q19.102 15.492 18.609 15.375Q18.375 15.305 18.047 15.281Q17.742 15.258 17.133 15.258L16.336 15.258L16.336 14.367L16.336 13.453L17.531 12.094Q18.047 11.531 18.375 11.133Q18.727 10.734 18.75 10.734Q18.703 10.711 18 10.711Q17.297 10.711 16.242 10.711L13.734 10.711L13.734 9.633Z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(74.2857 74.2857) scale(15.1429)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5283)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_123

install_new_file "icons/papercraft/vscode.svg.tpl" 644 <<'HEXCIRI_EOF_165_124'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Visual Studio Code</title>
  <desc>VS Code's ribbon on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M23.15 2.587L18.21.21a1.494 1.494 0 0 0-1.705.29l-9.46 8.63-4.12-3.128a.999.999 0 0 0-1.276.057L.327 7.261A1 1 0 0 0 .326 8.74L3.899 12 .326 15.26a1 1 0 0 0 .001 1.479L1.65 17.94a.999.999 0 0 0 1.276.057l4.12-3.128 9.46 8.63a1.492 1.492 0 0 0 1.704.29l4.942-2.377A1.5 1.5 0 0 0 24 20.06V3.939a1.5 1.5 0 0 0-.85-1.352zm-5.146 14.861L10.826 12l7.178-5.448v10.896z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(88 88) scale(14)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5714)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_124

install_new_file "icons/papercraft/windows.svg.tpl" 644 <<'HEXCIRI_EOF_165_125'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Windows</title>
  <desc>Windows' four panes on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M0,0H11.377V11.372H0ZM12.623,0H24V11.372H12.623ZM0,12.623H11.377V24H0Zm12.623,0H24V24H12.623"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(98 98) scale(13.1667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.6076)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_125

install_new_file "icons/papercraft/xbox-cloud-gaming.svg.tpl" 644 <<'HEXCIRI_EOF_165_126'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Xbox Cloud Gaming</title>
  <desc>Xbox's sphere on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M4.102 21.033C6.211 22.881 8.977 24 12 24c3.026 0 5.789-1.119 7.902-2.967 1.877-1.912-4.316-8.709-7.902-11.417-3.582 2.708-9.779 9.505-7.898 11.417zm11.16-14.406c2.5 2.961 7.484 10.313 6.076 12.912C23.002 17.48 24 14.861 24 12.004c0-3.34-1.365-6.362-3.57-8.536 0 0-.027-.022-.082-.042-.063-.022-.152-.045-.281-.045-.592 0-1.985.434-4.805 3.246zM3.654 3.426c-.057.02-.082.041-.086.042C1.365 5.642 0 8.664 0 12.004c0 2.854.998 5.473 2.661 7.533-1.401-2.605 3.579-9.951 6.08-12.91-2.82-2.813-4.216-3.245-4.806-3.245-.131 0-.223.021-.281.046v-.002zM12 3.551S9.055 1.828 6.755 1.746c-.903-.033-1.454.295-1.521.339C7.379.646 9.659 0 11.984 0H12c2.334 0 4.605.646 6.766 2.085-.068-.046-.615-.372-1.52-.339C14.946 1.828 12 3.545 12 3.545v.006z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(86 86) scale(14.1667)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5647)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_126

install_new_file "icons/papercraft/zed.svg.tpl" 644 <<'HEXCIRI_EOF_165_127'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Zed</title>
  <desc>Zed's mark on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M2.25 1.5a.75.75 0 0 0-.75.75v16.5H0V2.25A2.25 2.25 0 0 1 2.25 0h20.095c1.002 0 1.504 1.212.795 1.92L10.764 14.298h3.486V12.75h1.5v1.922a1.125 1.125 0 0 1-1.125 1.125H9.264l-2.578 2.578h11.689V9h1.5v9.375a1.5 1.5 0 0 1-1.5 1.5H5.185L2.562 22.5H21.75a.75.75 0 0 0 .75-.75V5.25H24v16.5A2.25 2.25 0 0 1 21.75 24H1.655C.653 24 .151 22.788.86 22.08L13.19 9.75H9.75v1.5h-1.5V9.375A1.125 1.125 0 0 1 9.375 8.25h5.314l2.625-2.625H5.625V15h-1.5V5.625a1.5 1.5 0 0 1 1.5-1.5h13.19L21.438 1.5z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(94 94) scale(13.5)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5926)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_127

install_new_file "icons/papercraft/zen-browser.svg.tpl" 644 <<'HEXCIRI_EOF_165_128'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Zen Browser</title>
  <desc>Zen Browser's rings on its own, in the theme's colors, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
    <path id="logo" d="M24 12c0 6.627-5.373 12-12 12S0 18.627 0 12 5.373 0 12 0s12 5.373 12 12zm-12 9.846c5.438 0 9.846-4.408 9.846-9.846S17.438 2.154 12 2.154 2.154 6.562 2.154 12 6.562 21.846 12 21.846zM20 12a8 8 0 1 1-16 0 8 8 0 0 1 16 0zm-8 6.462a6.462 6.462 0 1 0 0-12.924 6.462 6.462 0 0 0 0 12.924zm0-1.847a4.615 4.615 0 1 0 0-9.23 4.615 4.615 0 0 0 0 9.23zM15.692 12a3.692 3.692 0 1 1-7.384 0 3.692 3.692 0 0 1 7.384 0z"/>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(85 85) scale(14.25)">
      <use href="#logo" fill="{{ icon_shadow }}" transform="translate(0 0.5614)"/>
      <use href="#logo" fill="url(#main)"/>
    </g>
  </g>
</svg>
HEXCIRI_EOF_165_128

step "Staging shell icons (upstream, renamed)"
install_new_file "shell/plugins/agents/assets/thinkingmachines-light.svg" 644 <<'HEXCIRI_EOF_165_129'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 59 59"><title>Thinking Machines</title><path fill="#111" d="M29.5 2A10.5 10.5 0 0 1 40 12.5V15A4 4 0 0 0 44 19H46.5A10.5 10.5 0 0 1 46.5 40H44A4 4 0 0 0 40 44V46.5A10.5 10.5 0 0 1 19 46.5V44A4 4 0 0 0 15 40H12.5A10.5 10.5 0 1 1 23 29.5V32A4 4 0 0 0 27 36H32A4 4 0 0 0 36 32V27A4 4 0 0 0 32 23H29.5A10.5 10.5 0 1 1 29.5 2Z"/></svg>
HEXCIRI_EOF_165_129

install_new_file "shell/plugins/agents/assets/thinkingmachines.svg" 644 <<'HEXCIRI_EOF_165_130'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 59 59"><title>Thinking Machines</title><path fill="#fff" d="M29.5 2A10.5 10.5 0 0 1 40 12.5V15A4 4 0 0 0 44 19H46.5A10.5 10.5 0 0 1 46.5 40H44A4 4 0 0 0 40 44V46.5A10.5 10.5 0 0 1 19 46.5V44A4 4 0 0 0 15 40H12.5A10.5 10.5 0 1 1 23 29.5V32A4 4 0 0 0 27 36H32A4 4 0 0 0 36 32V27A4 4 0 0 0 32 23H29.5A10.5 10.5 0 1 1 29.5 2Z"/></svg>
HEXCIRI_EOF_165_130

# --- validation ---
_tpl_arcade=$(ls "$FORK_OUT/icons/arcade/"*.svg.tpl 2>/dev/null | wc -l)
_tpl_paper=$(ls "$FORK_OUT/icons/papercraft/"*.svg.tpl 2>/dev/null | wc -l)
[ "$_tpl_arcade" -ge "140" ] || die "expected at least 140 arcade templates, found $_tpl_arcade"
[ "$_tpl_paper" -ge "140" ] || die "expected at least 140 papercraft templates, found $_tpl_paper"
[ -f "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines.svg" ] || die "thinkingmachines.svg missing"
[ -f "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines-light.svg" ] || die "thinkingmachines-light.svg missing"
[ -f "$FORK_OUT/icons/arcade/hexciri-models-deepseek-logo.svg.tpl" ] || die "hexciri-models-deepseek-logo template missing"
if grep -rq 'omarchy' "$FORK_OUT/icons/arcade/hexciri-models-"*.svg.tpl "$FORK_OUT/shell/plugins/agents/assets/thinkingmachines"*.svg; then
  die "upstream 'omarchy' reference survived in a new icon"
fi
printf 'new icons patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 165: new icons (78 + 50 templates, thinkingmachines assets; models-launchers + theme-set-icons fallback hunks skipped, no fork target)"
