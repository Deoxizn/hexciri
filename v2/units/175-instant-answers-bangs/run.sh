#!/usr/bin/env bash
# Unit 175-instant-answers-bangs: Instant answers + bang searches in the dock app menu (folds in 176: bangs open in the default browser). (legacy patch 175 + 176).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-175}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0

# Companion engine files (repo v2/dock-search/ -> FORK_OUT dock dir).
# Byte-identical twins of Deoxizn/nyxiri-menu Answers.js + Bangs.js;
# refuses to clobber a differing installed copy (same as legacy).
step "Installing dock Answers.js + Bangs.js (twins of the nyxiri-menu copies)"
for _js in Answers.js Bangs.js; do
  _src="$HEXCIRI_REPO_ROOT/v2/dock-search/$_js"
  _dst="$FORK_OUT/shell/plugins/dock/$_js"
  [ -f "$_src" ] || die "v2/dock-search/$_js not in the installer tree ($HEXCIRI_REPO_ROOT), dock engine cannot be installed"
  if [ -f "$_dst" ]; then
    if cmp -s "$_src" "$_dst"; then
      printf '%s: already present, skipping\n' "shell/plugins/dock/$_js"
      continue
    fi
    die "shell/plugins/dock/$_js already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$_dst")"
  cp -a "$_src" "$_dst" || die "could not install shell/plugins/dock/$_js"
  chmod 644 "$_dst"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created shell/plugins/dock/%s\n' "$_js"
done
unset _js
step "Applying Instant answers + bang searches in the dock app menu (unit 175)"
for _b in "$UNIT_DIR"/edits/block0[0-3].py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b

# Menu files from enabled plugins (upstream #22733, 2026-12-11): expose
# { id, path, dir } to menu plugins through the shell API.
step "Exposing enabled plugin menu files to menu plugins"
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block05.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block05.py failed"; }
cat "$_PY_OUT"
CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"

# Syntax-check the installed engine files. They are JS, not bash, so
# bash -n would fail on them by construction and is deliberately not
# used here (patch 15's pattern).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/dock/Answers.js" || die "node --check failed on installed dock Answers.js"
  node --check "$FORK_OUT/shell/plugins/dock/Bangs.js" || die "node --check failed on installed dock Bangs.js"
else
  warn "node not found, skipping dock engine syntax check"
fi
printf 'instant answers + bangs patch: %d file edits applied\n' "$CHANGED"
info "  patch 175: instant answers + bang searches in the dock app menu, answer-provider plumbing in the shell, Super+Shift+S removed"

# Folded-in 176: AppGrid openBang() launches with xdg-open, not
# hexciri-launch-browser (the line block00 inserted above).
CHANGED176=0
step "Pointing dock bang searches at the default browser (xdg-open)"
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block04.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block04.py failed"; }
cat "$_PY_OUT"
CHANGED176=$((CHANGED176 + $(grep -c '^patched: ' "$_PY_OUT" || true)))
rm -f "$_PY_OUT"
printf 'default-browser bangs patch: %d file edits applied\n' "$CHANGED176"
info "  patch 176: bang searches open in the default browser (xdg-open), not hexciri-launch-browser"

# PluginShellApi additions: menu.width config section and sessionLocked.
_PY_OUT="$(mktemp)"
python3 "$UNIT_DIR/edits/block09.py" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/block09.py failed"; }
cat "$_PY_OUT"
rm -f "$_PY_OUT"
grep -q 'property var menuConfig' "$FORK_OUT/shell/services/PluginShellApi.qml" || die "PluginShellApi.qml lost menuConfig"
grep -q 'property bool sessionLocked' "$FORK_OUT/shell/services/PluginShellApi.qml" || die "PluginShellApi.qml lost sessionLocked"
