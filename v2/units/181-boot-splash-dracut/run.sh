#!/usr/bin/env bash
# Unit 181-boot-splash-dracut: Omarchy 4.6 boot splash, remade for dracut (patch 181). (legacy patch 181).
#
# Phase 4 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires env + argv and
# the validations. The python blocks run against the REAL install.sh:
# the 181/183 install.sh edits are NOT folded into the committed
# install.sh at 8c84a279 (all eight markers absent; five of the eight
# anchors present), so the blocks must apply them at runtime like the
# legacy patches did. On re-run the already-present guards skip; if
# the fold lands later, the blocks skip and no unit change is needed.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-181}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying boot splash (dracut) (unit 181)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" FORK_OUT="$FORK_OUT" python3 "$_b" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
info "  boot-splash-dracut: install.sh edits applied (splash packages, placement, sudoers, provision step)"
chmod +x "$FORK_OUT/default/splash/session"
chmod +x "$FORK_OUT/default/splash/stop"
chmod +x "$FORK_OUT/default/splash/ui-launch"
chmod +x "$FORK_OUT/default/splash/answer"
chmod +x "$FORK_OUT/default/splash/plymouth"
chmod +x "$FORK_OUT/default/splash/power-button"
chmod +x "$FORK_OUT/default/splash/hold"
chmod +x "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh"
chmod +x "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"
chmod +x "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh"
chmod +x "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh"
chmod +x "$FORK_OUT/bin/hexciri-boot-sync-dracut"

# Syntax + shape checks: bash -n on every new bash/sh file, QML brace balance
# on shell.qml, and the key paths on the staged files.
for _f in "$FORK_OUT/default/splash/session" "$FORK_OUT/default/splash/stop" \
  "$FORK_OUT/default/splash/ui-launch" "$FORK_OUT/default/splash/answer" \
  "$FORK_OUT/default/splash/plymouth" "$FORK_OUT/default/splash/power-button" \
  "$FORK_OUT/default/splash/hold" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" \
  "$FORK_OUT/bin/hexciri-boot-sync-dracut"; do
  bash -n "$_f" || die "bash -n failed on patched $_f"
done
for _q in "$FORK_OUT/default/splash/ui/shell.qml"; do
  _open=$(tr -cd '{' < "$_q" | wc -c)
  _close=$(tr -cd '}' < "$_q" | wc -c)
  [ "$_open" = "$_close" ] || die "unbalanced braces in $_q ($_open open, $_close close)"
done
# The dracut hooks are sourced by the init: no `exit` in them (an exit would
# end the init itself); early bails use `return`.
if grep -n '^[[:space:]]*exit' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" 2>/dev/null; then
  die "a dracut hook uses exit (must use return; hooks are sourced by the init)"
fi
grep -Fq '/usr/lib/hexciri-splash/session' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" || die "start hook does not run /usr/lib/hexciri-splash/session"
grep -Fq '/usr/share/hexciri/default/splash/stop' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" || die "late hook stop unit does not point at /usr/share/hexciri/default/splash/stop"
grep -Fq 'local source=/usr/share/hexciri/default/splash' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" || die "module-setup.sh does not read /usr/share/hexciri/default/splash"
grep -Fq '"$source/layouts"' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" || die "module-setup.sh does not read the layouts script"
grep -Fq '/var/lib/hexciri/login/colors' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" || die "module-setup.sh does not bake in /var/lib/hexciri/login/colors"
grep -Fq 'hexciri_splash_fix_runpath' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" || die "module-setup.sh does not rewrite \$ORIGIN RUNPATHs"
grep -Fq '"$moddir/runpath-fix.py"' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" || die "module-setup.sh does not call runpath-fix.py"
python3 -c "compile(open('$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/runpath-fix.py').read(), 'runpath-fix.py', 'exec')" || die "py_compile failed on runpath-fix.py"
grep -Fq 'add_dracutmodules+=" hexciri-splash "' "$FORK_OUT/etc/dracut.conf.d/hexciri-splash.conf" || die "dracut conf does not enable the hexciri-splash module"
grep -Fq '/usr/share/hexciri/bin/hexciri-boot-sync-dracut' "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" || die "pacman hook does not run /usr/share/hexciri/bin/hexciri-boot-sync-dracut"
grep -Fq '/usr/share/hexciri/bin/hexciri-boot-sync-dracut' "$FORK_OUT/etc/sudoers.d/hexciri-boot-splash" || die "boot-splash sudoers rule does not name /usr/share/hexciri/bin/hexciri-boot-sync-dracut"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]\|OMARCHY_' "$FORK_OUT/default/splash/session" "$FORK_OUT/default/splash/stop" "$FORK_OUT/default/splash/ui-launch" "$FORK_OUT/default/splash/answer" "$FORK_OUT/default/splash/plymouth" "$FORK_OUT/default/splash/power-button" "$FORK_OUT/default/splash/hold" "$FORK_OUT/default/splash/sway.conf" "$FORK_OUT/default/splash/ui/shell.qml" "$FORK_OUT/etc/systemd/system/hexciri-splash-hold.service" "$FORK_OUT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash" "$FORK_OUT/bin/hexciri-boot-sync-dracut" "$FORK_OUT/etc/dracut.conf.d/hexciri-splash.conf" "$FORK_OUT/etc/sudoers.d/hexciri-boot-splash" 2>/dev/null | grep -v 'upstream Omarchy\|Omarchy 4.6\|Omarchy\x27s' | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged boot-splash files"
fi
info "  boot-splash-dracut: Omarchy 4.6 boot splash staged (dracut module + Hexciri logo + theme colors; installer edits next)"
