#!/usr/bin/env bash
# Unit 185-background-gif-animated: GIF wallpapers animate in the shell
# background renderer instead of sitting on the first frame.
#
# Root cause: the shell draws stills only. BackgroundMedia.qml renders the
# persistent background layer with a plain Image, and plain Image decodes
# one static frame and stops. AnimatedImage is Image's QMovie-backed
# sibling (same import, same Status enum, same source/sourceSize/fillMode/
# asynchronous/cache API) and plays GIFs automatically. Only GIF paths
# take the animated component; stills keep the plain Image path.
# The oldFrame/incomingFrame in Background.qml are transient (visible only
# during the 840ms reveal), so the base layer is the only file that needs
# the animated path.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-185}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying GIF animated background path (unit 185)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# block01.py edits $INSTALLER_DIR/install.sh (CORE_PKGS): validate it
# parses after the blocks, same as unit 183.
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "bash -n failed on edited install.sh"
info "  patch 185: GIF wallpapers animate (BackgroundMedia AnimatedImage path, stills unchanged)"
