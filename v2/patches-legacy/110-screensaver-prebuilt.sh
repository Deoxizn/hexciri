#!/usr/bin/env bash

# Hexciri fork patch 110: prebuilt Hexciri screensaver + ttfx, with
# source-build fallback (patches 73/77).
#
# No usable prebuilt binary exists for the fork today: the upstream
# Omarchy repo binary is pure upstream (wrong branding, calls
# omarchy-* commands, lacks the per-monitor fix) and there are no
# GitHub release assets for omarchy-screensaver. So the fork publishes
# its own release on Deoxizn/hexciri, tag `screensaver-v1.3.1` (pinned
# to the version patch 73 builds), with four assets:
#   hexciri-screensaver          the renamed + per-monitor-patched binary
#   hexciri-screensaver.sha256   its sha256 (format: "<hash>  <name>")
#   ttfx                         ttfx 0.5.1 (provision-owner calls bare
#                                `ttfx`; upstream publishes no binary)
#   ttfx.sha256                  its sha256
# The ttfx asset is required, not optional: patch 73's already-current
# gate needs BOTH binaries present, so a screensaver-only download
# would still trigger the full cargo build on every update.
#
# This patch runs BEFORE patch 73 in MANIFEST order (its line sits
# above 73's, out of numeric order, deliberately: apply.sh reads
# MANIFEST top to bottom). On a successful download it installs both
# binaries + LICENSE/README and writes BOTH stamps patch 73/77 use
# (.hexciri-built "1.3.1 0.5.1" and .hexciri-per-monitor = sha256 of
# the installed binary), so patch 73 then no-ops its cargo build and
# still restores the System > Screensaver menu row, and patch 77 finds
# no source tree and skips with its usual "no source yet" warning.
# On ANY failure (no network, 404 because no release is published
# yet, checksum mismatch, verification failure) it warns, installs
# nothing, and exits 0: patches 73/77 then build from source exactly
# as they do today. A failed download never leaves a half-installed
# binary behind: verification runs on the downloaded copies in a temp
# dir before anything is installed.
#
# Idempotency: if both stamps are already valid (either a previous
# prebuilt install or a 73/77 source build), no download is attempted
# at all, so updates stay offline for the screensaver.
#
# Env overrides (sims/tests):
#   HEXCIRI_SCREENSAVER_PREBUILT_BASE_URL  release dir URL (default
#     https://github.com/Deoxizn/hexciri/releases/download/screensaver-v1.3.1;
#     point it at a file:// dir or local server to test the download path)
#   HEXCIRI_SCREENSAVER_PREBUILT=0        skip the download attempt
#   HEXCIRI_SCREENSAVER_SRC_DIR, HEXCIRI_SCREENSAVER_LIB_DIR,
#   HEXCIRI_SCREENSAVER_TTFX_BIN           same overrides as patch 73
#
# Standalone: bash v2/patches/110-screensaver-prebuilt.sh [FORK_OUT]
#   FORK_OUT is accepted but unused (no menu or install.sh edits).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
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
CHANGED=0

SS_VER="1.3.1"
TTFX_VER="0.5.1"
SS_TAG="screensaver-v${SS_VER}"
BASE_URL="${HEXCIRI_SCREENSAVER_PREBUILT_BASE_URL:-https://github.com/Deoxizn/hexciri/releases/download/${SS_TAG}}"
SRC_DIR="${HEXCIRI_SCREENSAVER_SRC_DIR:-${HOME:?HOME is not set}/.cache/hexciri/screensaver-src}"
LIB_DIR="${HEXCIRI_SCREENSAVER_LIB_DIR:-/usr/lib/hexciri-screensaver}"
TTFX_BIN="${HEXCIRI_SCREENSAVER_TTFX_BIN:-/usr/local/bin/ttfx}"
SS_BIN="$LIB_DIR/hexciri-screensaver"
STAMP="$SRC_DIR/.hexciri-built"
PM_STAMP="$SRC_DIR/.hexciri-per-monitor"

step "Trying the prebuilt Hexciri screensaver ($SS_VER + ttfx $TTFX_VER, release $SS_TAG)"

# --- Already current: both stamps valid, no download at all. ---
if [ "${HEXCIRI_SCREENSAVER_REBUILD:-0}" != "1" ] \
  && [ -f "$STAMP" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$SS_VER $TTFX_VER" ] \
  && [ -x "$SS_BIN" ] && [ -x "$TTFX_BIN" ] \
  && [ -f "$PM_STAMP" ] \
  && [ "$(cat "$PM_STAMP" 2>/dev/null)" = "$(sha256sum "$SS_BIN" | cut -d' ' -f1)" ]; then
  printf 'screensaver prebuilt: already current, skipping download\n' >>"$_patch_log"
  info "  patch 110: screensaver already current (screensaver $SS_VER, ttfx $TTFX_VER), download skipped"
  exit 0
fi

if [ "${HEXCIRI_SCREENSAVER_PREBUILT:-1}" = "0" ]; then
  printf 'screensaver prebuilt: disabled (HEXCIRI_SCREENSAVER_PREBUILT=0), leaving the source build to patches 73/77\n' >>"$_patch_log"
  info "  patch 110: prebuilt screensaver disabled, source build will run"
  exit 0
fi

TMP_DIR="$(mktemp -d /tmp/hexciri-screensaver-prebuilt.XXXXXX)"
trap 'rm -rf "$TMP_DIR" 2>/dev/null || true' EXIT

# --- Download both binaries + both checksums. Any failure here is
# "no release yet / offline": warn, install nothing, exit 0 so the
# source build in patches 73/77 runs. ---
DL_OK=1
for asset in hexciri-screensaver hexciri-screensaver.sha256 ttfx ttfx.sha256; do
  curl -fsSL --max-time 120 "$BASE_URL/$asset" -o "$TMP_DIR/$asset" 2>/tmp/hexciri-screensaver-prebuilt-curl.log || DL_OK=0
done
if [ "$DL_OK" = "0" ]; then
  warn "prebuilt screensaver download failed ($BASE_URL; no release published yet or no network -- see /tmp/hexciri-screensaver-prebuilt-curl.log), falling back to the source build in patches 73/77"
  printf 'screensaver prebuilt: %d edits applied (download failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"
  info "  patch 110: prebuilt download failed, falling back to source build"
  exit 0
fi

# --- Checksums before anything is trusted. A mismatch is a trust
# failure on the release itself: warn, install nothing, fall back. ---
if ! (cd "$TMP_DIR" && sha256sum -c hexciri-screensaver.sha256 >/dev/null 2>&1) \
  || ! (cd "$TMP_DIR" && sha256sum -c ttfx.sha256 >/dev/null 2>&1); then
  warn "prebuilt screensaver checksum mismatch, falling back to the source build in patches 73/77 (release assets do not match their .sha256 files)"
  printf 'screensaver prebuilt: %d edits applied (checksum mismatch, source build fallback)\n' "$CHANGED" >>"$_patch_log"
  info "  patch 110: prebuilt checksum mismatch, falling back to source build"
  exit 0
fi

# --- Verify the downloaded copies are the renamed fork builds, before
# installing them (same checks patch 73 runs after its build). ---
chmod +x "$TMP_DIR/hexciri-screensaver" "$TMP_DIR/ttfx"
if ! "$TMP_DIR/hexciri-screensaver" --help 2>&1 | grep -q "Hexciri screensaver"; then
  warn "downloaded screensaver --help does not name Hexciri (wrong binary in the release?), falling back to the source build in patches 73/77"
  printf 'screensaver prebuilt: %d edits applied (verification failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"
  info "  patch 110: prebuilt verification failed, falling back to source build"
  exit 0
fi
if ! "$TMP_DIR/hexciri-screensaver" --headless --frames 5 --effect print --cols 40 --rows 12 --seed 1 2>/dev/null | grep -q "frames=5"; then
  warn "downloaded screensaver headless render produced no frames, falling back to the source build in patches 73/77"
  printf 'screensaver prebuilt: %d edits applied (verification failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"
  info "  patch 110: prebuilt verification failed, falling back to source build"
  exit 0
fi
if ! "$TMP_DIR/ttfx" --version 2>&1 | grep -q "$TTFX_VER"; then
  warn "downloaded ttfx --version is not $TTFX_VER, falling back to the source build in patches 73/77"
  printf 'screensaver prebuilt: %d edits applied (verification failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"
  info "  patch 110: prebuilt verification failed, falling back to source build"
  exit 0
fi

# --- Install (sudo: /usr/lib and /usr/local are root-owned). ---
mkdir -p "$SRC_DIR"
sudo install -Dm755 "$TMP_DIR/hexciri-screensaver" "$SS_BIN" \
  || { warn "could not install $SS_BIN, falling back to the source build in patches 73/77"; printf 'screensaver prebuilt: %d edits applied (install failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"; exit 0; }
sudo install -Dm755 "$TMP_DIR/ttfx" "$TTFX_BIN" \
  || { warn "could not install $TTFX_BIN, falling back to the source build in patches 73/77"; printf 'screensaver prebuilt: %d edits applied (install failed, source build fallback)\n' "$CHANGED" >>"$_patch_log"; exit 0; }
# Completions, best effort (same files patch 73 writes from its build).
"$TMP_DIR/ttfx" --print-completion bash 2>/dev/null | sudo install -Dm644 /dev/stdin /usr/share/bash-completion/completions/ttfx 2>/dev/null || true
"$TMP_DIR/ttfx" --print-completion zsh 2>/dev/null | sudo install -Dm644 /dev/stdin /usr/share/zsh/site-functions/_ttfx 2>/dev/null || true
# LICENSE/README, best effort: fetched from the upstream v1.3.1 tag
# (patch 73 installs the same files from its extracted source). A
# failure here does not fail the install; patch 73 installs them with
# the same || true tolerance.
if curl -fsSL --max-time 30 "https://raw.githubusercontent.com/omacom/omarchy-screensaver/v${SS_VER}/LICENSE" -o "$TMP_DIR/LICENSE" 2>/dev/null \
  && curl -fsSL --max-time 30 "https://raw.githubusercontent.com/omacom/omarchy-screensaver/v${SS_VER}/README.md" -o "$TMP_DIR/README.md" 2>/dev/null; then
  sudo install -Dm644 "$TMP_DIR/LICENSE" /usr/share/licenses/hexciri-screensaver/LICENSE 2>/dev/null || true
  sudo install -Dm644 "$TMP_DIR/README.md" /usr/share/doc/hexciri-screensaver/README.md 2>/dev/null || true
  sudo install -Dm644 "$TMP_DIR/LICENSE" "$LIB_DIR/LICENSE" 2>/dev/null || true
  sudo install -Dm644 "$TMP_DIR/README.md" "$LIB_DIR/README.md" 2>/dev/null || true
else
  warn "could not fetch the screensaver LICENSE/README (offline?), continuing without them"
fi

# --- Both stamps, so patches 73/77 no-op their builds. ---
printf '%s %s\n' "$SS_VER" "$TTFX_VER" > "$STAMP"
sha256sum "$SS_BIN" | cut -d' ' -f1 > "$PM_STAMP"
CHANGED=1

printf 'screensaver prebuilt: downloaded + installed screensaver %s + ttfx %s from %s (no cargo build)\n' "$SS_VER" "$TTFX_VER" "$BASE_URL" >>"$_patch_log"
info "  patch 110: prebuilt screensaver $SS_VER + ttfx $TTFX_VER installed from $SS_TAG ($SS_BIN, $TTFX_BIN), no cargo build"
