#!/usr/bin/env bash
# Unit 13-pkg-aur: AUR packages through pkg-aur-add (Heroic audit). (legacy patch 13).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-13}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying AUR packages through pkg-aur-add (unit 13)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# Every edited file must still parse. Missing files were warned and
# skipped above, so only check the ones that exist.
for _f in hexciri-install-gaming-heroic hexciri-install-service-1password hexciri-default-editor hexciri-install-editor-vscode hexciri-install-service-nordvpn hexciri-install-dictation-hex hexciri-install-ai-chatgpt hexciri-install-ai-claude hexciri-install-browser hexciri-install-dev-env hexciri-device-gpu-hybrid hexciri-install-gaming-xbox-controllers hexciri-install-service-dropbox hexciri-install-dictation-voxtype hexciri-install-gaming-retroarch hexciri-install-and-launch hexciri-install-app hexciri-install-font; do
  if [ -f "$FORK_OUT/bin/$_f" ]; then
    bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
for _f in hexciri-setup-security-sudoless-docker hexciri-launch-docker-tui; do
  if [ -f "$FORK_OUT/bin/$_f" ]; then
    bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
  fi
done
unset _f
info "  pkg-aur: AUR-only installers now use pkg-aur-add (Heroic + 31 more), generic installers fall back repo -> AUR"

# mise is gone from Hexciri (2026-12-21). The dev-env menu rows are removed by
# unit 02, and these installers have no remaining caller in the fork.
for _f in hexciri-install-dev-env hexciri-remove-dev-env hexciri-mise-install hexciri-mise-default-tools hexciri-install-hermes-cli hexciri-install-openclaw-cli hexciri-update-mise; do
  rm -f "$FORK_OUT/bin/$_f"
done
unset _f
info "  pkg-aur: removed the mise-based dev-env and mise helpers"
