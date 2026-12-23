#!/usr/bin/env bash
# Unit 179-greetd-login-screen: Omarchy 4.6 login screen staged (greetd greeter + Hexciri logo + theme colors) (legacy patch 179).
#
# Phase 4 shape: the staged files ship as files/ payloads (the runner's
# mirror subsumes the legacy install_new_file staging); the install.sh
# edits are folded into the committed install.sh, so run.sh only verifies
# their markers are present and never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-179}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# The install.sh edits are folded into the committed install.sh;
# verify every folded marker is present (fail-stop, like the
# legacy anchor die, if a later install.sh change drops one).
_m='Installing core Hyprland, uwsm, greetd, portals'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='hyprland uwsm greetd'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='step "Setting up the Hexiri uwsm session"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='The display manager is enabled by the greetd switch step'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='for svc in NetworkManager bluetooth power-profiles-daemon firewalld; do'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='power-profiles-daemon firewalld 2>/dev/null; then'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='info "Services enabled: NetworkManager, bluetooth, power-profiles-daemon, firewalld"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='place_staged_system_file "etc/pam.d/greetd-greeter"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='/etc/sudoers.d/hexciri-theme-splash'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='step "Switching the login screen from SDDM to greetd"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='"hexciri-theme-hook-splash.sh:92-hexciri-splash"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='"$HEXCIRI_REPO_ROOT/v2/hexciri-theme-hook-splash.sh"'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
_m='login colors: /var/lib/hexciri/login/colors written'
grep -qF "$_m" "$INSTALLER_DIR/install.sh" || unit_die "$UNIT_ID" "folded install.sh marker missing: $_m"
unset _m

# Restore the executable bits the git push drops (93/56 precedent).
chmod +x "$FORK_OUT/bin/hexciri-system-login"
chmod +x "$FORK_OUT/bin/hexciri-system-login-recover"
chmod +x "$FORK_OUT/bin/hexciri-system-wait-drm"
chmod +x "$FORK_OUT/bin/hexciri-theme-set-splash"
chmod +x "$FORK_OUT/bin/hexciri-theme-set-splash-colors"
chmod +x "$FORK_OUT/default/splash/greeter"
chmod +x "$FORK_OUT/default/splash/layouts"
chmod +x "$FORK_OUT/default/splash/login-session"

# Syntax + shape checks: bash -n on every new bash file, QML brace balance
# on the new QML files, and the key paths on the staged files.
for _f in "$FORK_OUT/default/splash/greeter" "$FORK_OUT/default/splash/layouts" \
  "$FORK_OUT/default/splash/login-session" "$FORK_OUT/bin/hexciri-system-login" \
  "$FORK_OUT/bin/hexciri-system-login-recover" "$FORK_OUT/bin/hexciri-system-wait-drm" \
  "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/bin/hexciri-theme-set-splash-colors"; do
  bash -n "$_f" || die "bash -n failed on patched $_f"
done
for _q in "$FORK_OUT/default/splash/ui/greeter.qml" "$FORK_OUT/default/splash/ui/Splash.qml" \
  "$FORK_OUT/default/splash/ui/Logo.qml" "$FORK_OUT/default/splash/ui/SplashColors.qml" \
  "$FORK_OUT/default/splash/ui/Password.qml" "$FORK_OUT/default/splash/ui/Layouts.qml" \
  "$FORK_OUT/default/splash/ui/Eye.qml" "$FORK_OUT/default/splash/ui/Lock.qml" \
  "$FORK_OUT/default/splash/ui/Keyboard.qml"; do
  _open=$(tr -cd '{' < "$_q" | wc -c)
  _close=$(tr -cd '}' < "$_q" | wc -c)
  [ "$_open" = "$_close" ] || die "unbalanced braces in $_q ($_open open, $_close close)"
done
grep -Fq 'splash=/usr/share/hexciri/default/splash' "$FORK_OUT/bin/hexciri-system-login" || die "hexciri-system-login does not point at /usr/share/hexciri/default/splash"
grep -Fq 'service = \"hexciri-login\"' "$FORK_OUT/bin/hexciri-system-login" || die "hexciri-system-login does not name the hexciri-login PAM service"
grep -q '/usr/share/hexciri/bin/hexciri-system-wait-drm' "$FORK_OUT/etc/systemd/system/greetd.service.d/10-hexciri-wait-drm.conf" || die "greetd wait-drm drop-in does not point at /usr/share/hexciri/bin/hexciri-system-wait-drm"
grep -q '/usr/share/hexciri/bin/hexciri-system-login-recover' "$FORK_OUT/etc/systemd/system/systemd-suspend.service.d/10-hexciri-login-recover.conf" || die "suspend login-recover drop-in does not point at /usr/share/hexciri/bin/hexciri-system-login-recover"
grep -q '/usr/share/hexciri/default/splash/login-session.env' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service does not point at /usr/share/hexciri/default/splash/login-session.env"
grep -q '/var/lib/hexciri/login/colors' "$FORK_OUT/default/splash/ui/greeter.qml" || die "greeter.qml does not read /var/lib/hexciri/login/colors"
grep -q '/usr/share/hexciri/bin/hexciri-theme-set-splash-colors' "$FORK_OUT/etc/sudoers.d/hexciri-theme-splash" || die "theme-splash sudoers rule does not name /usr/share/hexciri/bin/hexciri-theme-set-splash-colors"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]' "$FORK_OUT/default/splash" "$FORK_OUT/bin/hexciri-system-login" "$FORK_OUT/bin/hexciri-system-login-recover" "$FORK_OUT/bin/hexciri-system-wait-drm" "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/bin/hexciri-theme-set-splash-colors" "$FORK_OUT/etc/pam.d/greetd-greeter" "$FORK_OUT/etc/pam.d/hexciri-login" "$FORK_OUT/etc/systemd/system/greetd.service.d" "$FORK_OUT/etc/systemd/system/systemd-suspend.service.d" "$FORK_OUT/etc/systemd/system/systemd-hibernate.service.d" "$FORK_OUT/etc/systemd/system/systemd-suspend-then-hibernate.service.d" "$FORK_OUT/etc/systemd/system/systemd-hybrid-sleep.service.d" "$FORK_OUT/etc/sudoers.d/hexciri-theme-splash" 2>/dev/null | grep -v 'Omarchy 4.6\|upstream Omarchy\|from upstream\|omarchy-theme-color' | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged login-screen files"
fi
info "  greetd-login-screen: Omarchy 4.6 login screen staged (greetd greeter + Hexciri logo + theme colors; install.sh edits folded, verified present)"

# Anchor edits (block*.py), after the file payload is in place.
for _b in "$UNIT_DIR"/edits/block*.py; do
  [ -e "$_b" ] || continue
  python3 "$_b" "$FORK_OUT" || die "edits/$(basename "$_b") failed"
done
unset _b
