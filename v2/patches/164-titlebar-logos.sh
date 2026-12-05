#!/usr/bin/env bash
# Hexciri fork patch 164: titlebar-logos.
#
# What upstream does:
# - adfa71d (#20764): titlebar logos. A titlebar shows the icon its
#   window's desktop entry names in X-Omarchy-Titlebar-Icon in place of
#   its Icon=, when the entry has one and that icon is installed
#   (hexciri-hyprland-titlebars reads it). An agent launcher's icon is
#   its logo in a terminal window, so each agent .desktop names its
#   -logo icon; a set draws such an icon as it does any other, in a
#   file named after it (omarchy-agent-claude-logo.svg.tpl). Herdr
#   names herdr-app; foot names omarchy-terminal-logo.
# - 08e3e3d (#21079): size titlebar logos to match Herdr. Normalises
#   every -logo viewBox (arcade: 102 102 308 308 -> per-file values;
#   papercraft: 0 0 24 24 -> per-file values), shortens the arcade
#   comment, adds the terminal logo pair and the foot.desktop line.
#
# Fork evaluation:
# - PORTED: all 42 -logo templates from #20764 in their #21079-final
#   form (21 arcade + 21 papercraft), renamed omarchy- -> hexciri-,
#   plus the 2 terminal-logo templates from #21079 and the
#   foot.desktop X-Hexciri-Titlebar-Icon=hexciri-terminal-logo line
#   (the key itself is renamed per the fork's X-Hexciri-* convention,
#   cf. X-Hexciri-Dock-Click).
# - SKIPPED: the agent .desktop X-Titlebar-Icon hunks (#20764 adds the
#   line to 20 default/applications/omarchy-agent-*.desktop files plus
#   applications/omarchy-agent.desktop and Herdr.desktop). The fork
#   does not ship agent launchers: default/applications/ is not in
#   the FORK_OUT copy subset (only battlenet.desktop), and
#   applications/ ships only the browser, terminal and foot entries,
#   so those hunks have no target. The -logo icon files are still
#   ported: they render into the icon theme and are live the moment
#   an entry names them (foot's terminal-logo is live now).
#   Herdr.desktop is not shipped either. docs/theming.md and
#   migrations/ are skipped throughout (not in FORK_OUT).
#
# Standalone: bash v2/patches/164-titlebar-logos.sh [FORK_OUT]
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
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "164-titlebar-logos.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "164-titlebar-logos.sh: $1" >&2; exit 1; }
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
install_new_file "icons/arcade/hexciri-agent-agy-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_01'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="109 109 294 294" shape-rendering="crispEdges">
  <title>Antigravity</title>
  <desc>Antigravity's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h84v28h-84zM200 172h112v28h-112zM200 200h112v28h-112zM172 228h168v28h-168zM172 256h56v28h-56zM284 256h56v28h-56zM172 284h28v28h-28zM312 284h28v28h-28zM144 312h56v28h-56zM312 312h56v28h-56zM144 340h28v28h-28zM340 340h28v28h-28z"/>
</svg>
HEXCIRI_EOF_164_01

install_new_file "icons/arcade/hexciri-agent-amp-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_02'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="60 60 392 392" shape-rendering="crispEdges">
  <title>Amp</title>
  <desc>Amp's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h224v28h-224zM116 144h280v28h-280zM116 172h280v28h-280zM116 200h28v28h-28zM200 200h28v28h-28zM312 200h28v28h-28zM116 228h56v28h-56zM200 228h28v28h-28zM256 228h28v28h-28zM312 228h28v28h-28zM116 256h28v28h-28zM200 256h28v28h-28zM256 256h28v28h-28zM312 256h28v28h-28zM368 256h28v28h-28zM116 284h224v28h-224zM368 284h28v28h-28zM116 312h280v28h-280zM116 340h280v28h-280zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_164_02

install_new_file "icons/arcade/hexciri-agent-claude-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_03'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Claude Code</title>
  <desc>Claude's spark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM144 144h28v28h-28zM228 144h56v28h-56zM340 144h28v28h-28zM172 172h28v28h-28zM228 172h56v28h-56zM312 172h28v28h-28zM200 200h112v28h-112zM116 228h280v28h-280zM116 256h280v28h-280zM200 284h112v28h-112zM172 312h28v28h-28zM228 312h56v28h-56zM312 312h28v28h-28zM144 340h28v28h-28zM228 340h56v28h-56zM340 340h28v28h-28zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_03

install_new_file "icons/arcade/hexciri-agent-codex-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_04'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 88 364 364" shape-rendering="crispEdges">
  <title>Codex</title>
  <desc>Codex's cloud in pixels, on its own, its prompt cut out to the titlebar, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 144h56v28h-56zM284 144h56v28h-56zM144 172h224v28h-224zM116 200h280v28h-280zM116 228h56v28h-56zM200 228h196v28h-196zM116 256h84v28h-84zM228 256h168v28h-168zM116 284h56v28h-56zM200 284h56v28h-56zM340 284h56v28h-56zM116 312h280v28h-280zM144 340h224v28h-224zM172 368h56v28h-56zM284 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_04

install_new_file "icons/arcade/hexciri-agent-copilot-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_05'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>GitHub Copilot</title>
  <desc>GitHub Copilot's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 116h168v28h-168zM144 144h224v28h-224zM144 172h28v28h-28zM228 172h56v28h-56zM340 172h28v28h-28zM144 200h28v28h-28zM228 200h56v28h-56zM340 200h28v28h-28zM144 228h224v28h-224zM116 256h280v28h-280zM116 284h84v28h-84zM228 284h56v28h-56zM312 284h84v28h-84zM116 312h84v28h-84zM228 312h56v28h-56zM312 312h84v28h-84zM116 340h280v28h-280zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_164_05

install_new_file "icons/arcade/hexciri-agent-crush-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_06'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Crush</title>
  <desc>Crush's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 144h84v28h-84zM284 144h84v28h-84zM116 172h280v28h-280zM116 200h84v28h-84zM228 200h56v28h-56zM312 200h84v28h-84zM116 228h280v28h-280zM116 256h112v28h-112zM284 256h112v28h-112zM144 284h224v28h-224zM172 312h168v28h-168zM200 340h112v28h-112z"/>
</svg>
HEXCIRI_EOF_164_06

install_new_file "icons/arcade/hexciri-agent-cursor-agent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_07'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Cursor CLI</title>
  <desc>Cursor CLI's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM172 144h168v28h-168zM144 172h224v28h-224zM144 200h56v28h-56zM340 200h28v28h-28zM144 228h84v28h-84zM340 228h28v28h-28zM144 256h112v28h-112zM312 256h56v28h-56zM144 284h112v28h-112zM312 284h56v28h-56zM144 312h112v28h-112zM284 312h84v28h-84zM172 340h84v28h-84zM284 340h56v28h-56zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_07

install_new_file "icons/arcade/hexciri-agent-devin-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_08'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Devin CLI</title>
  <desc>Devin CLI's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 116h56v28h-56zM144 144h112v28h-112zM144 172h112v28h-112zM144 200h224v28h-224zM172 228h28v28h-28zM256 228h112v28h-112zM172 256h28v28h-28zM256 256h112v28h-112zM144 284h224v28h-224zM144 312h112v28h-112zM144 340h112v28h-112zM172 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_08

install_new_file "icons/arcade/hexciri-agent-dsh-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_09'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>DeepSeek Harness</title>
  <desc>DeepSeek Harness's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h28v28h-28zM144 172h112v28h-112zM312 172h84v28h-84zM116 200h168v28h-168zM312 200h56v28h-56zM116 228h28v28h-28zM200 228h140v28h-140zM116 256h28v28h-28zM228 256h112v28h-112zM116 284h56v28h-56zM256 284h84v28h-84zM144 312h196v28h-196zM200 340h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_09

install_new_file "icons/arcade/hexciri-agent-freebuff-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_10'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="60 60 392 392" shape-rendering="crispEdges">
  <title>Freebuff</title>
  <desc>Freebuff's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h224v28h-224zM116 144h280v28h-280zM116 172h280v28h-280zM116 200h84v28h-84zM312 200h84v28h-84zM116 228h84v28h-84zM284 228h112v28h-112zM116 256h84v28h-84zM256 256h140v28h-140zM116 284h84v28h-84zM256 284h140v28h-140zM116 312h280v28h-280zM116 340h280v28h-280zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_164_10

install_new_file "icons/arcade/hexciri-agent-grok-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_11'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Grok Build</title>
  <desc>Grok's mark in pixels, on its own, the ring cut by its slash, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M368 116h28v28h-28zM200 144h112v28h-112zM340 144h28v28h-28zM172 172h112v28h-112zM312 172h28v28h-28zM144 200h56v28h-56zM284 200h28v28h-28zM340 200h28v28h-28zM144 228h56v28h-56zM256 228h28v28h-28zM312 228h56v28h-56zM144 256h56v28h-56zM228 256h28v28h-28zM312 256h56v28h-56zM144 284h28v28h-28zM200 284h28v28h-28zM312 284h56v28h-56zM172 312h28v28h-28zM228 312h112v28h-112zM144 340h28v28h-28zM200 340h112v28h-112zM116 368h28v28h-28z"/>
</svg>
HEXCIRI_EOF_164_11

install_new_file "icons/arcade/hexciri-agent-kilo-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_12'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="60 60 392 392" shape-rendering="crispEdges">
  <title>Kilo</title>
  <desc>Kilo's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 116h280v28h-280zM116 144h28v28h-28zM368 144h28v28h-28zM116 172h28v28h-28zM172 172h28v28h-28zM228 172h84v28h-84zM368 172h28v28h-28zM116 200h28v28h-28zM172 200h56v28h-56zM284 200h28v28h-28zM368 200h28v28h-28zM116 228h28v28h-28zM172 228h28v28h-28zM284 228h56v28h-56zM368 228h28v28h-28zM116 256h28v28h-28zM172 256h28v28h-28zM284 256h28v28h-28zM368 256h28v28h-28zM116 284h28v28h-28zM172 284h28v28h-28zM256 284h28v28h-28zM312 284h28v28h-28zM368 284h28v28h-28zM116 312h28v28h-28zM172 312h140v28h-140zM368 312h28v28h-28zM116 340h28v28h-28zM368 340h28v28h-28zM116 368h280v28h-280z"/>
</svg>
HEXCIRI_EOF_164_12

install_new_file "icons/arcade/hexciri-agent-kimi-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_13'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Kimi</title>
  <desc>Kimi's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M340 116h56v28h-56zM340 144h56v28h-56zM116 172h56v28h-56zM256 172h56v28h-56zM116 200h56v28h-56zM228 200h56v28h-56zM116 228h56v28h-56zM200 228h56v28h-56zM116 256h112v28h-112zM116 284h140v28h-140zM116 312h56v28h-56zM200 312h84v28h-84zM116 340h56v28h-56zM256 340h84v28h-84zM116 368h56v28h-56zM284 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_13

install_new_file "icons/arcade/hexciri-agent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_14'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="39 25 434 434" shape-rendering="crispEdges">
  <title>Agent</title>
  <desc>The agents panel's robot in pixels, on its own, its eyes cut out to the titlebar, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v252h-56zM144 172h84v56h-84zM284 172h84v56h-84zM116 200h28v140h-28zM368 200h28v140h-28zM88 228h28v84h-28zM144 228h28v28h-28zM200 228h28v28h-28zM284 228h28v28h-28zM340 228h28v28h-28zM396 228h28v84h-28zM172 256h28v112h-28zM312 256h28v112h-28zM144 284h28v84h-28zM200 284h28v84h-28zM284 284h28v84h-28zM340 284h28v84h-28z"/>
</svg>
HEXCIRI_EOF_164_14

install_new_file "icons/arcade/hexciri-agent-mcode-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_15'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>MiniMax Code</title>
  <desc>MiniMax Code's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 144h28v28h-28zM284 144h56v28h-56zM200 172h28v28h-28zM284 172h56v28h-56zM144 200h84v28h-84zM284 200h112v28h-112zM144 228h84v28h-84zM284 228h112v28h-112zM116 256h112v28h-112zM284 256h112v28h-112zM172 284h56v28h-56zM284 284h84v28h-84zM172 312h56v28h-56zM284 312h56v28h-56zM256 340h28v28h-28z"/>
</svg>
HEXCIRI_EOF_164_15

install_new_file "icons/arcade/hexciri-agent-muse-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_16'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="81 81 350 350" shape-rendering="crispEdges">
  <title>Muse Code</title>
  <desc>Muse Code's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 172h112v28h-112zM284 172h84v28h-84zM116 200h56v28h-56zM228 200h56v28h-56zM340 200h56v28h-56zM116 228h28v28h-28zM228 228h56v28h-56zM368 228h28v28h-28zM116 256h28v28h-28zM200 256h112v28h-112zM368 256h28v28h-28zM116 284h28v28h-28zM200 284h28v28h-28zM284 284h28v28h-28zM368 284h28v28h-28zM116 312h84v28h-84zM312 312h84v28h-84z"/>
</svg>
HEXCIRI_EOF_164_16

install_new_file "icons/arcade/hexciri-agent-omp-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_17'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Oh My Pi</title>
  <desc>Oh My Pi's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 116h280v28h-280zM116 144h280v28h-280zM144 172h84v28h-84zM256 172h56v28h-56zM144 200h84v28h-84zM256 200h56v28h-56zM144 228h84v28h-84zM256 228h56v28h-56zM144 256h84v28h-84zM256 256h56v28h-56zM144 284h84v28h-84zM256 284h56v28h-56zM172 312h28v28h-28zM256 312h56v28h-56zM256 340h56v28h-56zM256 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_17

install_new_file "icons/arcade/hexciri-agent-opencode-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_18'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="67 67 378 378" shape-rendering="crispEdges">
  <title>OpenCode</title>
  <desc>OpenCode's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M144 116h224v28h-224zM144 144h224v28h-224zM144 172h56v28h-56zM312 172h56v28h-56zM144 200h56v28h-56zM312 200h56v28h-56zM144 228h56v28h-56zM312 228h56v28h-56zM144 256h56v28h-56zM312 256h56v28h-56zM144 284h56v28h-56zM312 284h56v28h-56zM144 312h56v28h-56zM312 312h56v28h-56zM144 340h224v28h-224zM144 368h224v28h-224z"/>
</svg>
HEXCIRI_EOF_164_18

install_new_file "icons/arcade/hexciri-agent-ori-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_19'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="81 81 350 350" shape-rendering="crispEdges">
  <title>Ori</title>
  <desc>Ori's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M172 172h196v28h-196zM144 200h56v28h-56zM256 200h140v28h-140zM116 228h56v28h-56zM256 228h112v28h-112zM116 256h56v28h-56zM256 256h84v28h-84zM144 284h56v28h-56zM256 284h112v28h-112zM172 312h196v28h-196z"/>
</svg>
HEXCIRI_EOF_164_19

install_new_file "icons/arcade/hexciri-agent-pi-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_20'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="60 60 392 392" shape-rendering="crispEdges">
  <title>Pi</title>
  <desc>Pi's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M116 116h224v28h-224zM116 144h224v28h-224zM116 172h224v28h-224zM116 200h84v28h-84zM256 200h84v28h-84zM116 228h84v28h-84zM256 228h84v28h-84zM116 256h140v28h-140zM312 256h84v28h-84zM116 284h140v28h-140zM312 284h84v28h-84zM116 312h140v28h-140zM312 312h84v28h-84zM116 340h84v28h-84zM312 340h84v28h-84zM116 368h84v28h-84zM312 368h84v28h-84z"/>
</svg>
HEXCIRI_EOF_164_20

install_new_file "icons/arcade/hexciri-agent-qwen-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_21'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="74 74 364 364" shape-rendering="crispEdges">
  <title>Qwen Code</title>
  <desc>Qwen Code's mark in pixels, on its own, for the titlebar of the terminal it runs in.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M228 116h56v28h-56zM200 144h112v28h-112zM116 172h280v28h-280zM144 200h224v28h-224zM172 228h56v28h-56zM284 228h56v28h-56zM172 256h56v28h-56zM284 256h56v28h-56zM144 284h224v28h-224zM116 312h280v28h-280zM200 340h112v28h-112zM228 368h56v28h-56z"/>
</svg>
HEXCIRI_EOF_164_21

install_new_file "icons/arcade/hexciri-terminal-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_22'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="53 95 350 350" shape-rendering="crispEdges">
  <title>Terminal</title>
  <desc>The terminal prompt and cursor in pixels, on their own, for the titlebar of a terminal window.</desc>
  <!-- The pixels of the framed icon, on its grid of 28 unit pixels. -->
  <path fill="{{ icon_main }}" stroke="{{ icon_main }}" d="M88 172h56v28h-56zM116 200h56v28h-56zM144 228h56v28h-56zM172 256h56v28h-56zM144 284h56v28h-56zM116 312h56v28h-56zM88 340h56v28h-56z"/>
  <path fill="{{ icon_mark }}" stroke="{{ icon_mark }}" d="M228 340h140v28h-140z"/>
</svg>
HEXCIRI_EOF_164_22

step "Staging papercraft icons (upstream, renamed)"
install_new_file "icons/papercraft/hexciri-agent-agy-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_23'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-0.31 -0.57 24.72 24.72">
  <title>Antigravity</title>
  <desc>Antigravity's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M17.414 17.836Q16.523 16.523 15.844 15.305Q15.188 14.086 14.344 13.289Q13.477 12.492 12.07 12.469Q10.641 12.492 9.797 13.289Q8.953 14.086 8.297 15.305Q7.617 16.523 6.727 17.836Q5.836 19.148 4.312 20.227Q3.891 20.531 3.445 20.602Q3 20.672 2.695 20.531Q2.414 20.367 2.461 19.992Q2.508 19.617 3.094 19.031Q3.938 18.211 4.523 17.109Q5.133 16.008 5.602 14.719Q6.047 13.43 6.445 12.07Q6.82 10.711 7.195 9.398Q7.547 8.086 7.992 6.914Q8.414 5.766 8.977 4.875Q9.539 3.984 10.289 3.492Q11.039 2.977 12.07 2.977Q13.078 2.977 13.852 3.492Q14.602 3.984 15.164 4.875Q15.727 5.766 16.148 6.914Q16.57 8.086 16.945 9.398Q17.32 10.711 17.695 12.07Q18.07 13.43 18.539 14.719Q18.984 16.008 19.594 17.109Q20.203 18.211 21.023 19.031Q21.562 19.57 21.609 19.945Q21.656 20.32 21.375 20.484Q21.094 20.648 20.672 20.578Q20.25 20.531 19.828 20.227Q18.305 19.148 17.414 17.836Z"/>
</svg>
HEXCIRI_EOF_164_23

install_new_file "icons/papercraft/hexciri-agent-amp-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_24'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.61 -2.61 29.22 29.22">
  <title>Amp</title>
  <desc>Amp's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M6.211 1.5H17.789Q19.781 1.547 21.117 2.883Q22.453 4.219 22.5 6.211V17.789Q22.453 19.781 21.117 21.117Q19.781 22.453 17.789 22.5H6.211Q4.219 22.453 2.883 21.117Q1.547 19.781 1.5 17.789V6.211Q1.547 4.219 2.883 2.883Q4.219 1.547 6.211 1.5ZM17.555 8.859Q16.406 8.859 15.68 9.516L15.773 9H14.977L13.969 15.914L13.945 16.008H14.742L14.766 15.938L15.164 13.195Q15.445 13.734 15.961 14.016Q16.57 14.344 17.391 14.344Q18.586 14.32 19.359 13.523Q20.109 12.75 20.133 11.461Q20.109 10.266 19.383 9.562Q18.633 8.883 17.555 8.859ZM6.562 8.883Q5.367 8.883 4.617 9.68Q3.844 10.477 3.82 11.742Q3.844 12.961 4.57 13.641Q5.32 14.344 6.422 14.344Q7.547 14.344 8.273 13.688L8.203 14.203H9V14.133L9.75 9H8.953V9.07L8.812 10.031Q8.508 9.492 8.016 9.211Q7.383 8.859 6.562 8.883ZM10.57 14.133 11.32 9H10.547L10.523 9.07L9.773 14.203H10.57ZM12 14.133 12.75 9H11.953V9.07L11.203 14.203H12ZM14.18 9H13.383L13.359 9.07L12.633 14.203H13.406L13.43 14.133ZM6.633 9.562Q7.5 9.562 8.039 10.102Q8.555 10.617 8.578 11.508Q8.555 12.422 8.016 13.031Q7.477 13.641 6.562 13.664Q5.602 13.641 5.109 13.078Q4.641 12.516 4.641 11.719Q4.641 10.781 5.18 10.195Q5.719 9.586 6.633 9.562ZM17.391 9.539Q18.375 9.586 18.844 10.148Q19.312 10.711 19.312 11.508Q19.312 12.422 18.773 13.031Q18.234 13.641 17.32 13.641Q16.453 13.641 15.938 13.102Q15.398 12.586 15.375 11.719Q15.398 10.781 15.938 10.172Q16.477 9.562 17.391 9.539Z"/>
</svg>
HEXCIRI_EOF_164_24

install_new_file "icons/papercraft/hexciri-agent-claude-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_25'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-36.66 -36.66 329.33 329.33">
  <title>Claude Code</title>
  <desc>Claude's spark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="nonzero" d="m50.228 170.321 50.357-28.257.843-2.463-.843-1.361h-2.462l-8.426-.518-28.775-.778-24.952-1.037-24.175-1.296-6.092-1.297L0 125.796l.583-3.759 5.12-3.434 7.324.648 16.202 1.101 24.304 1.685 17.629 1.037 26.118 2.722h4.148l.583-1.685-1.426-1.037-1.101-1.037-25.147-17.045-27.22-18.017-14.258-10.37-7.713-5.25-3.888-4.925-1.685-10.758 7-7.713 9.397.649 2.398.648 9.527 7.323 20.35 15.75L94.817 91.9l3.889 3.24 1.555-1.102.195-.777-1.75-2.917-14.453-26.118-15.425-26.572-6.87-11.018-1.814-6.61c-.648-2.723-1.102-4.991-1.102-7.778l7.972-10.823L71.42 0 82.05 1.426l4.472 3.888 6.61 15.101 10.694 23.786 16.591 32.34 4.861 9.592 2.592 8.879.973 2.722h1.685v-1.556l1.36-18.211 2.528-22.36 2.463-28.776.843-8.1 4.018-9.722 7.971-5.25 6.222 2.981 5.12 7.324-.713 4.73-3.046 19.768-5.962 30.98-3.889 20.739h2.268l2.593-2.593 10.499-13.934 17.628-22.036 7.778-8.749 9.073-9.657 5.833-4.601h11.018l8.1 12.055-3.628 12.443-11.342 14.388-9.398 12.184-13.48 18.147-8.426 14.518.778 1.166 2.01-.194 30.46-6.481 16.462-2.982 19.637-3.37 8.88 4.148.971 4.213-3.5 8.62-20.998 5.184-24.628 4.926-36.682 8.685-.454.324.519.648 16.526 1.555 7.065.389h17.304l32.21 2.398 8.426 5.574 5.055 6.805-.843 5.184-12.962 6.611-17.498-4.148-40.83-9.721-14-3.5h-1.944v1.167l11.666 11.406 21.387 19.314 26.767 24.887 1.36 6.157-3.434 4.86-3.63-.518-23.526-17.693-9.073-7.972-20.545-17.304h-1.36v1.814l4.73 6.935 25.017 37.59 1.296 11.536-1.814 3.76-6.481 2.268-7.13-1.297-14.647-20.544-15.1-23.138-12.185-20.739-1.49.843-7.194 77.448-3.37 3.953-7.778 2.981-6.48-4.925-3.436-7.972 3.435-15.749 4.148-20.544 3.37-16.333 3.046-20.285 1.815-6.74-.13-.454-1.49.194-15.295 20.999-23.267 31.433-18.406 19.702-4.407 1.75-7.648-3.954.713-7.064 4.277-6.286 25.47-32.405 15.36-20.092 9.917-11.6-.065-1.686h-.583L44.07 198.125l-12.055 1.555-5.185-4.86.648-7.972 2.463-2.593 20.35-13.999-.064.065Z"/>
</svg>
HEXCIRI_EOF_164_25

install_new_file "icons/papercraft/hexciri-agent-codex-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_26'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-3.44 -3.44 30.87 30.87">
  <title>Codex</title>
  <desc>Codex's cloud on its own, its prompt cut out to the titlebar, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="evenodd" d="M8.086.457a6.105 6.105 0 013.046-.415c1.333.153 2.521.72 3.564 1.7a.117.117 0 00.107.029c1.408-.346 2.762-.224 4.061.366l.063.03.154.076c1.357.703 2.33 1.77 2.918 3.198.278.679.418 1.388.421 2.126a5.655 5.655 0 01-.18 1.631.167.167 0 00.04.155 5.982 5.982 0 011.578 2.891c.385 1.901-.01 3.615-1.183 5.14l-.182.22a6.063 6.063 0 01-2.934 1.851.162.162 0 00-.108.102c-.255.736-.511 1.364-.987 1.992-1.199 1.582-2.962 2.462-4.948 2.451-1.583-.008-2.986-.587-4.21-1.736a.145.145 0 00-.14-.032c-.518.167-1.04.191-1.604.185a5.924 5.924 0 01-2.595-.622 6.058 6.058 0 01-2.146-1.781c-.203-.269-.404-.522-.551-.821a7.74 7.74 0 01-.495-1.283 6.11 6.11 0 01-.017-3.064.166.166 0 00.008-.074.115.115 0 00-.037-.064 5.958 5.958 0 01-1.38-2.202 5.196 5.196 0 01-.333-1.589 6.915 6.915 0 01.188-2.132c.45-1.484 1.309-2.648 2.577-3.493.282-.188.55-.334.802-.438.286-.12.573-.22.861-.304a.129.129 0 00.087-.087A6.016 6.016 0 015.635 2.31C6.315 1.464 7.132.846 8.086.457zm-.804 7.85a.848.848 0 00-1.473.842l1.694 2.965-1.688 2.848a.849.849 0 001.46.864l1.94-3.272a.849.849 0 00.007-.854l-1.94-3.393zm5.446 6.24a.849.849 0 000 1.695h4.848a.849.849 0 000-1.696h-4.848z"/>
</svg>
HEXCIRI_EOF_164_26

install_new_file "icons/papercraft/hexciri-agent-copilot-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_27'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-3.44 -3.44 30.87 30.87">
  <title>GitHub Copilot</title>
  <desc>GitHub Copilot's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M23.922 16.997C23.061 18.492 18.063 22.02 12 22.02 5.937 22.02.939 18.492.078 16.997A.641.641 0 0 1 0 16.741v-2.869a.883.883 0 0 1 .053-.22c.372-.935 1.347-2.292 2.605-2.656.167-.429.414-1.055.644-1.517a10.098 10.098 0 0 1-.052-1.086c0-1.331.282-2.499 1.132-3.368.397-.406.89-.717 1.474-.952C7.255 2.937 9.248 1.98 11.978 1.98c2.731 0 4.767.957 6.166 2.093.584.235 1.077.546 1.474.952.85.869 1.132 2.037 1.132 3.368 0 .368-.014.733-.052 1.086.23.462.477 1.088.644 1.517 1.258.364 2.233 1.721 2.605 2.656a.841.841 0 0 1 .053.22v2.869a.641.641 0 0 1-.078.256Zm-11.75-5.992h-.344a4.359 4.359 0 0 1-.355.508c-.77.947-1.918 1.492-3.508 1.492-1.725 0-2.989-.359-3.782-1.259a2.137 2.137 0 0 1-.085-.104L4 11.746v6.585c1.435.779 4.514 2.179 8 2.179 3.486 0 6.565-1.4 8-2.179v-6.585l-.098-.104s-.033.045-.085.104c-.793.9-2.057 1.259-3.782 1.259-1.59 0-2.738-.545-3.508-1.492a4.359 4.359 0 0 1-.355-.508Zm2.328 3.25c.549 0 1 .451 1 1v2c0 .549-.451 1-1 1-.549 0-1-.451-1-1v-2c0-.549.451-1 1-1Zm-5 0c.549 0 1 .451 1 1v2c0 .549-.451 1-1 1-.549 0-1-.451-1-1v-2c0-.549.451-1 1-1Zm3.313-6.185c.136 1.057.403 1.913.878 2.497.442.544 1.134.938 2.344.938 1.573 0 2.292-.337 2.657-.751.384-.435.558-1.15.558-2.361 0-1.14-.243-1.847-.705-2.319-.477-.488-1.319-.862-2.824-1.025-1.487-.161-2.192.138-2.533.529-.269.307-.437.808-.438 1.578v.021c0 .265.021.562.063.893Zm-1.626 0c.042-.331.063-.628.063-.894v-.02c-.001-.77-.169-1.271-.438-1.578-.341-.391-1.046-.69-2.533-.529-1.505.163-2.347.537-2.824 1.025-.462.472-.705 1.179-.705 2.319 0 1.211.175 1.926.558 2.361.365.414 1.084.751 2.657.751 1.21 0 1.902-.394 2.344-.938.475-.584.742-1.44.878-2.497Z"/>
</svg>
HEXCIRI_EOF_164_27

install_new_file "icons/papercraft/hexciri-agent-crush-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_28'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Crush</title>
  <desc>Crush's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M12.984 6.023V4.5H14.062V3.047H19.336V4.5H20.977V6.023H22.5V13.547H20.977V15.844H19.336V17.812H17.086V18.891H15.258V19.805H13.828V20.953H10.172V19.805H8.742V18.891H6.914V17.812H4.664V15.844H3.023V13.547H1.5V6.023H3.023V4.5H4.664V3.047H9.938V4.5H11.016V6.023ZM14.109 12.188H15.023V9.75H14.109ZM8.977 12.188H9.891V9.75H8.977ZM11.25 13.148H12.75V12.258H11.25Z"/>
</svg>
HEXCIRI_EOF_164_28

install_new_file "icons/papercraft/hexciri-agent-cursor-agent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_29'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Cursor CLI</title>
  <desc>Cursor CLI's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M12.445 1.617 20.836 6.469Q21.188 6.68 21.211 7.102V16.898Q21.188 17.297 20.836 17.531L12.445 22.383Q12 22.617 11.555 22.383L3.164 17.531Q2.812 17.32 2.789 16.898V7.102Q2.812 6.68 3.164 6.469L11.555 1.617Q12 1.383 12.445 1.617ZM3.773 7.242 11.742 11.836Q12 12 12 12.305V21.492Q12.07 21.68 12.211 21.562L20.32 7.5Q20.391 7.336 20.32 7.195Q20.227 7.055 20.062 7.055H3.82Q3.656 7.102 3.773 7.242Z"/>
</svg>
HEXCIRI_EOF_164_29

install_new_file "icons/papercraft/hexciri-agent-devin-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_30'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Devin CLI</title>
  <desc>Devin CLI's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M11.484 10.102Q10.969 9.797 10.383 9.797Q9.797 9.797 9.281 10.102L7.523 11.109Q7.43 11.156 7.336 11.203Q7.312 11.203 7.312 11.203Q7.219 11.227 7.125 11.227H7.102Q7.102 11.227 7.102 11.227Q7.008 11.227 6.914 11.203Q6.914 11.203 6.891 11.203Q6.797 11.18 6.727 11.156Q6.727 11.156 6.703 11.156L3.188 9.117Q2.789 8.883 2.766 8.414V4.336Q2.789 3.867 3.188 3.633L6.703 1.617Q7.102 1.383 7.5 1.617L11.039 3.633Q11.039 3.633 11.039 3.633Q11.133 3.68 11.203 3.75Q11.203 3.75 11.203 3.773Q11.273 3.844 11.32 3.914Q11.32 3.914 11.32 3.938Q11.367 4.031 11.391 4.102Q11.391 4.125 11.414 4.148Q11.414 4.242 11.438 4.336V6.375Q11.438 6.961 11.719 7.477Q12.023 7.969 12.539 8.273Q13.055 8.578 13.641 8.578Q14.203 8.578 14.742 8.273L16.5 7.266Q16.57 7.219 16.664 7.172Q16.688 7.172 16.711 7.172Q16.805 7.148 16.898 7.148H16.922Q16.992 7.148 17.086 7.148Q17.109 7.148 17.109 7.148Q17.203 7.195 17.297 7.219Q17.297 7.219 17.32 7.219L20.836 9.258Q21.211 9.492 21.234 9.961V14.039Q21.234 14.484 20.836 14.742L17.32 16.758Q17.297 16.758 17.297 16.758Q17.203 16.805 17.109 16.828Q17.109 16.828 17.086 16.828Q16.992 16.852 16.922 16.852Q16.922 16.852 16.898 16.852Q16.805 16.852 16.711 16.828Q16.688 16.828 16.688 16.805Q16.594 16.781 16.5 16.734L14.742 15.727Q14.227 15.422 13.641 15.422Q13.055 15.422 12.539 15.727Q12.023 16.031 11.742 16.523Q11.438 17.039 11.438 17.625V19.664Q11.438 19.758 11.414 19.852Q11.414 19.875 11.414 19.875Q11.367 19.969 11.344 20.062Q11.344 20.062 11.32 20.086Q11.273 20.156 11.203 20.227Q11.203 20.227 11.203 20.25Q11.133 20.32 11.039 20.344Q11.039 20.344 11.039 20.344L7.5 22.383Q7.312 22.5 7.102 22.5Q6.891 22.5 6.68 22.383L3.164 20.344Q2.789 20.109 2.766 19.641V15.586Q2.766 15.117 3.164 14.883L6.68 12.844Q6.703 12.844 6.703 12.844Q6.797 12.797 6.891 12.773Q6.891 12.773 6.914 12.773Q7.008 12.75 7.078 12.75H7.102Q7.195 12.75 7.289 12.797Q7.312 12.797 7.336 12.797Q7.43 12.82 7.5 12.867L9.258 13.875Q9.797 14.18 10.359 14.18Q10.945 14.18 11.461 13.875Q11.977 13.594 12.281 13.078Q12.562 12.562 12.562 11.977Q12.562 11.391 12.281 10.875Q11.977 10.383 11.461 10.078V10.055Z"/>
</svg>
HEXCIRI_EOF_164_30

install_new_file "icons/papercraft/hexciri-agent-dsh-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_31'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.05 -1.08 26.16 26.16">
  <title>DeepSeek Harness</title>
  <desc>DeepSeek Harness's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22.5 6.094Q22.43 7.078 21.984 7.875Q21.562 8.648 20.672 9.164Q20.039 9.492 19.312 9.586Q19.078 9.586 19.102 9.797Q19.125 9.984 19.078 10.266Q19.055 10.547 19.008 10.781Q18.633 12.844 17.766 14.32Q16.898 15.82 16.148 16.664Q16.266 16.758 16.336 16.805Q16.383 16.828 16.5 16.852Q16.617 16.898 16.969 17.016Q17.297 17.156 18 17.484Q18.188 17.602 18.141 17.883Q18.094 18.188 17.625 18.328Q16.992 18.469 16.125 18.422Q15.117 18.375 14.578 18.094Q13.359 19.078 12.258 19.383Q11.18 19.688 10.195 19.711Q7.008 19.875 4.57 17.836Q2.203 15.891 1.641 12.891Q1.383 11.461 1.617 10.125Q1.875 8.789 2.742 7.57Q4.195 5.578 6.68 5.273Q7.945 5.133 9.188 5.367Q9.398 5.32 9.609 5.25Q10.266 4.992 10.828 4.828Q11.391 4.664 11.953 4.664Q12.516 4.664 12.656 4.805Q12.82 4.945 12.633 5.039Q12.539 5.062 12.352 5.203Q12.188 5.32 12.047 5.555Q11.93 5.766 11.953 6.047Q11.977 6.328 12.305 6.633Q12.609 6.82 12.891 7.055Q13.523 7.523 14.062 8.086Q14.625 8.648 15.164 9.188Q15.82 9.867 16.688 10.242Q16.922 10.336 16.969 10.102Q17.086 9.75 17.203 9.375Q17.273 9.211 17.086 9.094Q15.516 8.016 15.492 6.117Q15.469 5.273 15.867 4.523Q15.938 4.289 16.172 4.266Q16.383 4.336 16.43 4.594Q16.5 4.945 16.688 5.25Q17.039 5.672 17.531 5.836Q18.422 6.188 18.609 7.172Q19.43 6.375 20.508 6.445Q21.234 6.445 21.703 5.883Q21.773 5.836 21.82 5.766Q21.914 5.672 22.031 5.602Q22.125 5.508 22.289 5.578Q22.57 5.766 22.5 6.094ZM13.008 17.93Q13.758 18.023 14.297 17.93Q13.969 17.719 13.523 17.344Q12.258 16.219 11.344 14.789Q10.523 13.43 9.422 12.258Q7.43 10.266 4.641 9.844Q3.961 9.75 3.305 9.867Q2.836 9.914 2.883 10.383Q3 12.492 4.031 14.32Q5.109 16.172 6.914 17.203Q6.984 17.273 7.547 17.414Q8.086 17.578 8.578 17.344Q8.766 17.227 8.766 17.086Q8.766 16.945 8.672 16.828Q8.461 16.523 8.344 16.172Q8.273 15.961 8.297 15.75Q8.32 15.539 8.555 15.516Q8.812 15.469 9.539 15.914Q10.266 16.336 11.625 17.391Q12.258 17.859 13.008 17.93ZM12.586 11.953Q12.656 12.023 12.773 12.023Q13.031 12 13.055 11.766Q13.055 11.648 12.961 11.578Q12.938 11.531 12.867 11.508Q12.75 11.461 12.633 11.531Q12.516 11.625 12.516 11.766Q12.516 11.883 12.586 11.953ZM15.445 12.773Q15.305 12.352 15.047 12.023Q14.93 11.812 14.812 11.648Q14.695 11.508 14.461 11.227Q13.992 10.734 13.594 10.547Q13.078 10.289 12.586 10.523Q12.492 10.594 12.422 10.711Q12.375 10.781 12.398 10.875Q12.422 10.969 12.516 11.016Q12.609 11.086 12.727 11.086Q13.078 11.062 13.336 11.273Q13.641 11.484 13.547 11.906Q13.5 12.164 13.523 12.422Q13.594 12.656 13.711 12.797Q13.828 12.938 14.016 13.078Q14.32 13.312 14.719 13.289Q14.977 13.266 15.234 13.148Q15.539 13.031 15.445 12.773Z"/>
</svg>
HEXCIRI_EOF_164_31

install_new_file "icons/papercraft/hexciri-agent-freebuff-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_32'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.61 -2.61 29.22 29.22">
  <title>Freebuff</title>
  <desc>Freebuff's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M5.414 1.5H18.586Q20.25 1.547 21.352 2.648Q22.453 3.75 22.5 5.414V18.586Q22.453 20.25 21.352 21.352Q20.25 22.453 18.586 22.5H5.414Q3.75 22.453 2.648 21.352Q1.547 20.25 1.5 18.586V5.414Q1.547 3.75 2.648 2.648Q3.75 1.547 5.414 1.5ZM6.844 17.156H9.422V9.422H17.156V6.844H6.844ZM10.195 17.156H12.773V12.75H15.328V10.172H10.195Z"/>
</svg>
HEXCIRI_EOF_164_32

install_new_file "icons/papercraft/hexciri-agent-grok-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_33'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-3.44 -3.41 30.87 30.87">
  <title>Grok Build</title>
  <desc>Grok's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" fill-rule="evenodd" d="M9.27 15.29l7.978-5.897c.391-.29.95-.177 1.137.272.98 2.369.542 5.215-1.41 7.169-1.951 1.954-4.667 2.382-7.149 1.406l-2.711 1.257c3.889 2.661 8.611 2.003 11.562-.953 2.341-2.344 3.066-5.539 2.388-8.42l.006.007c-.983-4.232.242-5.924 2.75-9.383.06-.082.12-.164.179-.248l-3.301 3.305v-.01L9.267 15.292M7.623 16.723c-2.792-2.67-2.31-6.801.071-9.184 1.761-1.763 4.647-2.483 7.166-1.425l2.705-1.25a7.808 7.808 0 00-1.829-1A8.975 8.975 0 005.984 5.83c-2.533 2.536-3.33 6.436-1.962 9.764 1.022 2.487-.653 4.246-2.34 6.022-.599.63-1.199 1.259-1.682 1.925l7.62-6.815"/>
</svg>
HEXCIRI_EOF_164_33

install_new_file "icons/papercraft/hexciri-agent-kilo-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_34'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.61 -2.61 29.22 29.22">
  <title>Kilo</title>
  <desc>Kilo's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22.5 1.5V22.5H1.5V1.5ZM20.953 3.047H3.047V20.953H20.953ZM14.344 14.648H12.773V17.109L13.828 18.164H16.289V16.594H14.344ZM17.836 14.156 16.781 13.102H14.344V14.648H16.289V16.594H17.836ZM11.227 12.773H9.656V14.344H11.227ZM6.164 16.781 7.219 17.836H11.227V16.289H7.711V12.773H6.164ZM16.078 9.656V7.219L15.023 6.164H12.773V7.711H14.508V9.656H12.773V11.227H17.836V9.656ZM7.711 6.164H6.164V11.227H7.711V9.469H9.656V11.227H11.227V9.469L9.656 7.922H7.711ZM11.227 6.164H9.656V7.922H11.227Z"/>
</svg>
HEXCIRI_EOF_164_34

install_new_file "icons/papercraft/hexciri-agent-kimi-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_35'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Kimi</title>
  <desc>Kimi's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M19.172 2.391Q18.609 2.93 18.586 3.773V5.484Q18.609 5.695 18.82 5.719H20.555Q21.375 5.695 21.938 5.156Q22.477 4.594 22.5 3.773Q22.477 2.93 21.938 2.391Q21.375 1.828 20.555 1.805Q19.711 1.828 19.172 2.391ZM9.75 13.594 15.469 17.742Q16.406 18.375 17.531 18.562Q17.695 18.586 17.695 18.797V21.914Q17.672 22.148 17.508 22.148Q15.586 21.914 13.992 20.836L7.383 15.984Q7.266 15.914 7.172 16.008L4.711 18.469Q4.641 18.539 4.641 18.633V21.961Q4.617 22.172 4.43 22.195H1.688Q1.523 22.172 1.5 21.961V5.719Q1.523 5.484 1.688 5.461H4.43Q4.617 5.484 4.641 5.719V13.242Q4.688 13.57 4.945 13.43L12.891 5.531Q12.984 5.461 13.031 5.461H16.992Q17.133 5.484 17.18 5.625Q17.227 5.766 17.133 5.883L9.727 13.219Q9.586 13.43 9.75 13.594Z"/>
</svg>
HEXCIRI_EOF_164_35

install_new_file "icons/papercraft/hexciri-agent-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_36'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.17 -2.17 28.34 28.34">
  <title>Agent</title>
  <desc>The agents panel's robot (Material Design Icons' robot-excited) on its own, its eyes cut out to the titlebar, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22 14H21C21 10.13 17.87 7 14 7H13V5.73C13.6 5.39 14 4.74 14 4C14 2.9 13.11 2 12 2S10 2.9 10 4C10 4.74 10.4 5.39 11 5.73V7H10C6.13 7 3 10.13 3 14H2C1.45 14 1 14.45 1 15V18C1 18.55 1.45 19 2 19H3V20C3 21.11 3.9 22 5 22H19C20.11 22 21 21.11 21 20V19H22C22.55 19 23 18.55 23 18V15C23 14.45 22.55 14 22 14M8.68 17.04L7.5 15.86L6.32 17.04L5.14 15.86L7.5 13.5L9.86 15.86L8.68 17.04M17.68 17.04L16.5 15.86L15.32 17.04L14.14 15.86L16.5 13.5L18.86 15.86L17.68 17.04Z"/>
</svg>
HEXCIRI_EOF_164_36

install_new_file "icons/papercraft/hexciri-agent-mcode-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_37'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>MiniMax Code</title>
  <desc>MiniMax Code's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M11.508 15.234Q11.508 15.539 11.742 15.703Q12 15.844 12.258 15.703Q12.492 15.539 12.492 15.234V4.922Q12.469 4.195 11.977 3.703Q11.484 3.211 10.758 3.188Q10.008 3.211 9.516 3.703Q9.023 4.195 9 4.922V17.391Q8.977 17.695 8.766 17.906Q8.555 18.117 8.25 18.117Q7.945 18.117 7.734 17.906Q7.523 17.695 7.5 17.391V9.398Q7.453 8.672 6.961 8.18Q6.492 7.711 5.742 7.688Q5.016 7.711 4.523 8.18Q4.031 8.672 4.008 9.398V12.773Q3.984 13.102 3.773 13.289Q3.562 13.5 3.258 13.5Q2.93 13.5 2.719 13.289Q2.508 13.102 2.508 12.773V11.555Q2.438 11.109 1.992 11.086Q1.547 11.109 1.5 11.555V12.773Q1.523 13.5 2.016 13.992Q2.508 14.484 3.258 14.484Q3.984 14.484 4.477 13.992Q4.969 13.5 4.992 12.773V9.398Q4.992 8.953 5.367 8.719Q5.742 8.508 6.141 8.719Q6.516 8.953 6.492 9.398V17.391Q6.539 18.117 7.031 18.609Q7.523 19.078 8.25 19.102Q8.977 19.078 9.469 18.609Q9.961 18.117 10.008 17.391V4.922Q9.984 4.477 10.359 4.242Q10.758 4.031 11.133 4.242Q11.508 4.477 11.508 4.922ZM21.984 8.156Q22.477 8.648 22.5 9.398V15.234Q22.43 15.68 22.008 15.703Q21.562 15.68 21.516 15.234V9.398Q21.492 8.977 21.117 8.742Q20.742 8.531 20.367 8.742Q20.016 8.977 19.992 9.398V16.078Q19.969 16.805 19.477 17.273Q18.984 17.742 18.258 17.766Q17.531 17.742 17.039 17.273Q16.547 16.805 16.5 16.078V4.922Q16.477 4.617 16.266 4.406Q16.055 4.219 15.75 4.195Q15.445 4.219 15.234 4.406Q15.023 4.617 15 4.922V19.078Q14.977 19.805 14.484 20.297Q13.992 20.789 13.242 20.812Q12.516 20.789 12.023 20.297Q11.531 19.805 11.508 19.078V17.32Q11.484 17.016 11.742 16.875Q12 16.711 12.258 16.875Q12.516 17.016 12.492 17.32V19.078Q12.516 19.383 12.727 19.594Q12.938 19.781 13.242 19.805Q13.57 19.781 13.781 19.594Q13.992 19.383 13.992 19.078V4.922Q14.039 4.195 14.531 3.727Q15.023 3.234 15.75 3.211Q16.477 3.234 16.969 3.727Q17.461 4.195 17.508 4.922V16.078Q17.531 16.383 17.742 16.57Q17.953 16.781 18.258 16.781Q18.562 16.781 18.773 16.57Q18.984 16.383 19.008 16.078V9.398Q19.031 8.648 19.523 8.156Q20.016 7.664 20.742 7.641Q21.492 7.664 21.984 8.156Z"/>
</svg>
HEXCIRI_EOF_164_37

install_new_file "icons/papercraft/hexciri-agent-muse-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_38'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1 -1 26.1 26.1">
  <title>Muse Code</title>
  <desc>Muse Code's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M10.57 6.164Q11.391 6.82 12.281 7.969Q13.031 6.938 13.875 6.164Q15.164 5.039 16.547 5.016Q18.938 5.062 20.672 7.594Q21.586 8.977 22.055 10.641Q22.5 12.305 22.5 14.109Q22.477 16.195 21.75 17.391Q21.469 17.883 21.047 18.234Q20.297 18.938 18.891 18.984Q18.188 18.984 17.555 18.773Q16.898 18.539 16.219 17.906Q15.68 17.391 15.094 16.617Q14.531 15.82 14.062 15L12.164 11.859Q12.094 11.719 12 11.602L11.836 11.883L11.18 13.055Q10.688 13.922 10.359 14.508Q10.008 15.094 9.773 15.492Q9.516 15.891 9.305 16.195Q9.094 16.5 8.859 16.828Q7.992 17.977 7.172 18.492Q6.352 18.984 5.391 18.984Q4.219 18.961 3.469 18.516Q2.695 18.047 2.25 17.297Q2.062 16.969 1.922 16.617Q1.781 16.242 1.688 15.867Q1.5 15.07 1.5 14.133Q1.5 12.445 1.945 10.781Q2.414 9.117 3.281 7.758Q4.078 6.516 5.156 5.789Q6.258 5.039 7.547 5.016Q9.023 4.969 10.57 6.164ZM16.453 6.82Q15.633 6.82 14.93 7.406Q14.227 7.992 13.5 9.094Q13.406 9.234 13.312 9.375Q13.898 10.242 14.414 11.109L14.953 12.023Q15.938 13.641 16.523 14.531Q17.109 15.445 17.438 15.82Q17.836 16.336 18.188 16.523Q18.516 16.711 18.891 16.711Q19.828 16.688 20.18 15.938Q20.531 15.211 20.508 14.18Q20.508 12.703 20.156 11.227Q19.805 9.75 19.055 8.578Q17.977 6.891 16.43 6.82ZM6.562 7.547Q5.812 7.969 5.227 8.906Q4.547 9.938 4.148 11.344Q3.773 12.75 3.773 14.227Q3.797 15.445 4.172 16.008Q4.664 16.734 5.391 16.711Q5.812 16.734 6.305 16.453Q6.797 16.172 7.57 15.117Q8.203 14.227 8.859 13.172Q9.539 12.117 10.031 11.32L10.945 9.961Q10.266 9.023 9.844 8.578Q9.469 8.109 8.906 7.734Q8.344 7.336 7.523 7.312Q7.008 7.312 6.562 7.547Z"/>
</svg>
HEXCIRI_EOF_164_38

install_new_file "icons/papercraft/hexciri-agent-omp-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_39'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Oh My Pi</title>
  <desc>Oh My Pi's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M2.555 1.5H21.445V5.695H16.195V22.5H12V5.695H8.859V17.25H4.641V5.695H2.555Z"/>
</svg>
HEXCIRI_EOF_164_39

install_new_file "icons/papercraft/hexciri-agent-opencode-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_40'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.15 -2.15 28.29 28.29">
  <title>OpenCode</title>
  <desc>OpenCode's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M16.195 5.695H7.805V18.305H16.195ZM20.391 22.5H3.609V1.5H20.391Z"/>
</svg>
HEXCIRI_EOF_164_40

install_new_file "icons/papercraft/hexciri-agent-ori-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_41'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0.2 0.06 23.83 23.83">
  <title>Ori</title>
  <desc>Ori's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M17.391 5.227Q19.125 5.25 20.273 6.398Q21.422 7.547 21.445 9.281Q21.422 10.992 20.273 12.141Q19.125 13.289 17.391 13.336L21.422 17.344Q21.797 17.766 21.609 18.234Q21.398 18.703 20.859 18.727H9.305Q7.875 18.727 6.656 18.211Q5.438 17.672 4.523 16.758Q3.586 15.82 3.07 14.602Q2.555 13.383 2.531 11.977Q2.555 10.57 3.07 9.352Q3.586 8.133 4.523 7.195Q5.438 6.281 6.656 5.742Q7.875 5.227 9.305 5.227ZM9.305 7.922Q7.57 7.969 6.422 9.117Q5.273 10.242 5.25 11.977Q5.273 13.688 6.422 14.836Q7.57 15.984 9.305 16.031Q11.016 15.984 12.164 14.836Q13.312 13.688 13.336 11.977Q13.312 10.242 12.164 9.117Q11.016 7.969 9.305 7.922Z"/>
</svg>
HEXCIRI_EOF_164_41

install_new_file "icons/papercraft/hexciri-agent-pi-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_42'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-2.61 -2.61 29.22 29.22">
  <title>Pi</title>
  <desc>Pi's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M1.5 1.5H17.25V12H12V17.25H6.75V22.5H1.5ZM6.75 6.75V12H12V6.75ZM17.25 12H22.5V22.5H17.25Z"/>
</svg>
HEXCIRI_EOF_164_42

install_new_file "icons/papercraft/hexciri-agent-qwen-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_43'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="-1.51 -1.51 27 27">
  <title>Qwen Code</title>
  <desc>Qwen Code's mark on its own, for the titlebar of the terminal it runs in.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path fill="url(#main)" d="M22.43 14.719 21 17.203Q20.859 17.438 20.578 17.438H18L15.281 22.148Q15.141 22.383 14.859 22.406H12Q11.719 22.383 11.578 22.148L10.289 19.922H4.852Q4.57 19.922 4.43 19.664L3 17.203Q2.859 16.945 3 16.711L4.289 14.484L1.57 9.773Q1.43 9.516 1.57 9.281L3 6.797Q3.141 6.562 3.422 6.562H6L8.719 1.852Q8.859 1.617 9.141 1.594H12Q12.281 1.617 12.422 1.852L13.711 4.078H19.148Q19.43 4.078 19.57 4.336L21 6.797Q21.141 7.055 21 7.289L19.711 9.516L22.43 14.227Q22.57 14.484 22.43 14.719ZM6.422 6.797 7.992 9.516H19.148L20.578 7.055H9.141L10.57 4.57L9.141 2.109ZM11.859 16.711Q9.07 11.883 6.281 7.055H3.422L9.141 16.945H6.281L4.852 19.43H10.289ZM22.008 14.484 19.289 9.773H16.148Q13.359 14.602 10.57 19.43L12 21.891L17.719 12L19.148 14.484Z"/>
</svg>
HEXCIRI_EOF_164_43

install_new_file "icons/papercraft/hexciri-terminal-logo.svg.tpl" 644 <<'HEXCIRI_EOF_164_44'
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="85.52 108.52 287 287">
  <title>Terminal</title>
  <desc>The terminal prompt and cursor on their own, for the titlebar of a terminal window.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <path d="M140 176L234 252L140 328" fill="none" stroke="url(#main)" stroke-width="44" stroke-linecap="round" stroke-linejoin="round"/>
  <rect x="300" y="186" width="40" height="132" rx="20" fill="{{ icon_mark }}"/>
</svg>
HEXCIRI_EOF_164_44

# --- foot.desktop: name the terminal logo for titlebars ---
step "Naming hexciri-terminal-logo in foot.desktop (upstream #21079)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 163 python edit failed"; }
import sys

root = sys.argv[1]
changed = []

OLD_FOOT_ICON = """Icon=foot
"""

NEW_FOOT_ICON = """Icon=foot
X-Hexciri-Titlebar-Icon=hexciri-terminal-logo
"""

REPLACEMENTS = [
    ("applications/foot.desktop",
     OLD_FOOT_ICON, NEW_FOOT_ICON,
     "foot.desktop: X-Hexciri-Titlebar-Icon=hexciri-terminal-logo"),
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
print("foot.desktop edit: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
_logo_arcade=$(ls "$FORK_OUT/icons/arcade/"*-logo.svg.tpl 2>/dev/null | wc -l)
_logo_paper=$(ls "$FORK_OUT/icons/papercraft/"*-logo.svg.tpl 2>/dev/null | wc -l)
[ "$_logo_arcade" = "22" ] || die "expected 22 arcade -logo templates, found $_logo_arcade"
[ "$_logo_paper" = "22" ] || die "expected 22 papercraft -logo templates, found $_logo_paper"
grep -q 'X-Hexciri-Titlebar-Icon=hexciri-terminal-logo' "$FORK_OUT/applications/foot.desktop" || die "foot.desktop lost the titlebar-logo line"
if grep -rq 'omarchy' "$FORK_OUT/icons/arcade/"*-logo.svg.tpl "$FORK_OUT/icons/papercraft/"*-logo.svg.tpl; then
  die "upstream 'omarchy' reference survived in a -logo template"
fi
printf 'titlebar logos patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 164: titlebar logos (21 agent -logo pairs + terminal-logo pair, foot.desktop line; agent .desktop hunks skipped, no fork target)"
