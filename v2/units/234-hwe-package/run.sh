#!/usr/bin/env bash
# Unit 234-hwe-package: migrate manual HWE source installs to the packaged
# hwe in [hexciri]; late-machine fixture covers the manual-to-package path.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-234}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
HB="$FORK_OUT/bin/hexciri-hwe-migrate"
PKG_HELPER="$HEXCIRI_REPO_ROOT/packages/hwe/hwe-migrate-users"
step "Adding HWE package migration (unit 234)"
[ -f "$HB" ] || unit_die "$UNIT_ID" "bin/hexciri-hwe-migrate missing from the fork"
chmod +x "$HB"
bash -n "$HB" || unit_die "$UNIT_ID" "bash -n failed on hexciri-hwe-migrate"

for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  rm -f "$_PY_OUT"
done
unset _b

grep -qF 'step "Migrating a manual HWE install to the packaged hwe"' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the HWE migration step"
grep -qF 'HEXCIRI_PATH/bin/hexciri-hwe-migrate' "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "install.sh lost the HWE migration helper call"
bash -n "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "bash -n failed on edited install.sh"

[ -f "$HEXCIRI_REPO_ROOT/packages/hwe/PKGBUILD" ] || unit_die "$UNIT_ID" "packages/hwe/PKGBUILD missing"
[ -f "$HEXCIRI_REPO_ROOT/packages/hwe/hwe.install" ] || unit_die "$UNIT_ID" "packages/hwe/hwe.install missing"
[ -f "$PKG_HELPER" ] || unit_die "$UNIT_ID" "packages/hwe/hwe-migrate-users missing"
grep -qF 'meson setup build' "$HEXCIRI_REPO_ROOT/packages/hwe/PKGBUILD" || unit_die "$UNIT_ID" "hwe PKGBUILD is not a Meson build"
grep -qF "install='hwe.install'" "$HEXCIRI_REPO_ROOT/packages/hwe/PKGBUILD" || unit_die "$UNIT_ID" "hwe PKGBUILD lost install='hwe.install'"
grep -qF 'hwe-migrate-users' "$HEXCIRI_REPO_ROOT/packages/hwe/PKGBUILD" || unit_die "$UNIT_ID" "hwe PKGBUILD lost hwe-migrate-users"
grep -qF '/usr/lib/hwe/hwe-migrate-users' "$HEXCIRI_REPO_ROOT/packages/hwe/hwe.install" || unit_die "$UNIT_ID" "hwe.install does not call the migration helper"
grep -qF 'ExecStart=/usr/bin/hwed' "$HEXCIRI_REPO_ROOT/packages/hwe/PKGBUILD" || unit_die "$UNIT_ID" "hwe PKGBUILD does not point the packaged unit at /usr/bin/hwed"

# Late-machine fixture: a home that already has the manual source install and
# custom config, then the package install hook migrates it.
_fix=$(mktemp -d)
trap 'rm -rf "$_fix"' EXIT
_home="$_fix/home"
mkdir -p "$_home/.local/bin" "$_home/.config/systemd/user/graphical-session.target.wants" \
  "$_home/.config/hwe" "$_home/.local/lib/qt6/qml/Hwe/LockFeed" "$_fix/bin"
for _b in hwe hwed hwe-render hwe-idle; do printf '#!/bin/sh\n' > "$_home/.local/bin/$_b"; chmod +x "$_home/.local/bin/$_b"; done
cat > "$_home/.config/systemd/user/hwed.service" <<'UNIT'
[Service]
ExecStart=%h/.local/bin/hwed
UNIT
ln -s "$_home/.config/systemd/user/hwed.service" "$_home/.config/systemd/user/graphical-session.target.wants/hwed.service"
printf 'so\n' > "$_home/.local/lib/qt6/qml/Hwe/LockFeed/libhwe_lockfeed.so"
printf 'module Hwe.LockFeed\n' > "$_home/.local/lib/qt6/qml/Hwe/LockFeed/qmldir"
printf 'custom config\n' > "$_home/.config/hwe/config.toml"
_log="$_fix/pacman.log"
_marker="$_fix/hwe-installed"
cat > "$_fix/bin/pacman" <<'PAC'
#!/bin/bash
printf 'pacman %s\n' "$*" >> "$PACMAN_LOG"
case "${1:-}" in
  -Q) [[ ${2:-} == hwe && -e $HWE_PKG_MARKER ]] ;;
  -Slq) echo hwe ;;
  -Sy) exit 0 ;;
  *) exit 1 ;;
esac
PAC
chmod +x "$_fix/bin/pacman"
cat > "$_fix/bin/hexciri-pkg-add" <<'ADD'
#!/bin/bash
printf 'pkg-add %s\n' "$*" >> "$PACMAN_LOG"
touch "$HWE_PKG_MARKER"
HWE_MIGRATE_SKIP_SERVICE=1 "$HWE_MIGRATE_HELPER" --home "$HOME" --no-service
ADD
chmod +x "$_fix/bin/hexciri-pkg-add"
PACMAN_LOG="$_log" HWE_PKG_MARKER="$_marker" HWE_MIGRATE_HELPER="$PKG_HELPER" \
  HOME="$_home" PATH="$_fix/bin:$PATH" "$HB"
grep -q '^pkg-add hwe$' "$_log" || unit_die "$UNIT_ID" "late-machine helper did not install hwe from [hexciri]"
[[ -e $_marker ]] || unit_die "$UNIT_ID" "late-machine package marker missing"
for _b in hwe hwed hwe-render hwe-idle; do
  [[ ! -e $_home/.local/bin/$_b && ! -L $_home/.local/bin/$_b ]] || unit_die "$UNIT_ID" "late-machine shadow survived: ~/.local/bin/$_b"
done
[[ ! -e $_home/.config/systemd/user/hwed.service ]] || unit_die "$UNIT_ID" "late-machine local user unit survived"
[[ ! -L $_home/.config/systemd/user/graphical-session.target.wants/hwed.service ]] || unit_die "$UNIT_ID" "late-machine local wants link survived"
[[ ! -e $_home/.local/lib/qt6/qml/Hwe/LockFeed/libhwe_lockfeed.so ]] || unit_die "$UNIT_ID" "late-machine local QML plugin survived"
[[ $(< "$_home/.config/hwe/config.toml") == "custom config" ]] || unit_die "$UNIT_ID" "late-machine custom config was not preserved"

# Re-running the trigger after the package is installed does nothing.
: > "$_log"
PACMAN_LOG="$_log" HWE_PKG_MARKER="$_marker" HWE_MIGRATE_HELPER="$PKG_HELPER" \
  HOME="$_home" PATH="$_fix/bin:$PATH" "$HB"
if grep -q 'pkg-add' "$_log"; then unit_die "$UNIT_ID" "late-machine trigger reinstalled an already packaged hwe"; fi

# A fresh home with no manual HWE install never invokes pacman.
mkdir -p "$_fix/freshhome"
: > "$_log"
PACMAN_LOG="$_log" HWE_PKG_MARKER="$_fix/never" HWE_MIGRATE_HELPER="$PKG_HELPER" \
  HOME="$_fix/freshhome" PATH="$_fix/bin:$PATH" "$HB"
[[ ! -s $_log ]] || unit_die "$UNIT_ID" "fresh home triggered a package install"

info "  hwe package: PKGBUILD Meson build, packaged unit/hook and late-machine migration fixture passed"
