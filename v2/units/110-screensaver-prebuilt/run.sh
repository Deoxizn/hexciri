#!/usr/bin/env bash
# Unit 110-screensaver-prebuilt: prebuilt Hexciri screensaver 1.3.1 + ttfx 0.5.1 from the screensaver-v1.3.1 release (SHA-verified); any failure warns, installs nothing, exits 0 (legacy patch 110).
#
# Phase 4 shape: the legacy patch body below is verbatim from the
# patch (minus its env-default header, which the runner + unit-lib
# replace); run.sh runs as a subprocess of the runner, so the patch's
# `exit 0` fallback paths only exit the unit, never the run. The unit
# never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-110}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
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
