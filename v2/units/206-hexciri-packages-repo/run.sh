#!/usr/bin/env bash
# Unit 206-hexciri-packages-repo: add the optional [hexciri] package repository
# to /etc/pacman.conf (SigLevel Optional) for hyprsm and hyprcalc, and install
# the alpm hook that reloads Hyprland's keybinds when either package changes.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-206}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Adding [hexciri] package repository to pacman.conf (unit 206)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b
chmod +x "$FORK_OUT/bin/hexciri-pkg-keybinds-reload"
bash -n "$FORK_OUT/bin/hexciri-pkg-keybinds-reload" || unit_die "$UNIT_ID" "bash -n failed on hexciri-pkg-keybinds-reload"
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "bash -n failed on edited install.sh"
grep -qF 'step "Adding Hexciri package repository to pacman.conf"' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the packages repo step"
grep -qF 'Hexciri package repository already before [extra] in pacman.conf' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the ordered repo check"
grep -qF '!placed && /^\[extra\]/' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost insertion before [extra]"
grep -qF '[hexciri]' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the [hexciri] repo section"
if grep -qF '| sudo tee -a "${_SYSROOT}/etc/pacman.conf"' "$INSTALLER_DIR/install.sh"; then
  unit_die "$UNIT_ID" "install.sh still appends [hexciri] after [extra]"
fi
grep -qF 'SigLevel = Optional' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost SigLevel = Optional"
grep -qF 'Server = https://github.com/Deoxizn/hexciri/releases/download/packages' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the packages release server URL"
grep -qF 'place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook"' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the package keybind hook placement"
grep -qF 'Target = hyprsm' "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook" || unit_die "$UNIT_ID" "package hook lost hyprsm target"
grep -qF 'Target = hyprcalc' "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook" || unit_die "$UNIT_ID" "package hook lost hyprcalc target"
grep -qF 'Exec = /usr/share/hexciri/bin/hexciri-pkg-keybinds-reload' "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook" || unit_die "$UNIT_ID" "package hook lost its Exec path"

# Fixture: the reload helper calls hyprctl --instance <sig> reload for every
# running Hyprland session.
_fixture=$(mktemp -d)
trap 'rm -rf "$_fixture"' EXIT
mkdir -p "$_fixture/run/4242/hypr/sigA"
cat > "$_fixture/hyprctl" <<'EOF'
#!/bin/bash
printf '%s|%s\n' "$XDG_RUNTIME_DIR" "$*" >> "$HYPRCTL_LOG"
EOF
chmod +x "$_fixture/hyprctl"
HYPRCTL="$_fixture/hyprctl" HYPRCTL_LOG="$_fixture/log" HEXCIRI_HYPRLAND_RUN_ROOT="$_fixture/run" \
  "$FORK_OUT/bin/hexciri-pkg-keybinds-reload"
grep -qF "$_fixture/run/4242|--instance sigA reload" "$_fixture/log" || unit_die "$UNIT_ID" "keybind reload helper did not reload the running Hyprland instance"

info "  patch 206: [hexciri] package repository placed before [extra] in pacman.conf (SigLevel Optional; keybinds reload on hyprsm/hyprcalc install/remove)"
