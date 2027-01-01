#!/usr/bin/env bash
# Unit 183-boot-splash-plymouth-shutdown: Omarchy 4.6 Plymouth shutdown splash (patch 183). (legacy patch 183).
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
UNIT_ID="${UNIT_ID:-183}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
step "Applying Plymouth shutdown splash (unit 183)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  INSTALLER_DIR="$INSTALLER_DIR" FORK_OUT="$FORK_OUT" python3 "$_b" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
for _f in "$FORK_OUT/bin/hexciri-theme-set-splash-colors" "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"; do
  bash -n "$_f" || die "bash -n failed on edited $_f"
done
info "  plymouth-shutdown: staged-file edits applied (shutdown icon publish + caller check + boot mask)"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
grep -Fq 'runpath-fix.py' "$INSTALLER_DIR/install.sh" || die "install.sh has no runpath-fix.py placement"
info "  plymouth-shutdown: install.sh edits applied (CORE_PKGS, banned list, placement, provision step)"
chmod +x "$FORK_OUT/default/splash/shutdown-handoff"
chmod +x "$FORK_OUT/bin/hexciri-theme-set-splash-icon"

# Syntax + shape checks: bash -n on every new/edited bash file, a
# compile + trial render of the icon renderer, PNG dimensions on the
# staged images, and the key paths on the staged files.
for _f in "$FORK_OUT/default/splash/shutdown-handoff" \
  "$FORK_OUT/bin/hexciri-theme-set-splash-colors" \
  "$FORK_OUT/bin/hexciri-theme-set-splash" \
  "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"; do
  bash -n "$_f" || die "bash -n failed on patched $_f"
done
python3 -c "compile(open('$FORK_OUT/bin/hexciri-theme-set-splash-icon').read(), 'hexciri-theme-set-splash-icon', 'exec')" || die "py_compile failed on hexciri-theme-set-splash-icon"
_TMP_ICON="$(mktemp)"
"$FORK_OUT/bin/hexciri-theme-set-splash-icon" a8cd76 "$_TMP_ICON" /nonexistent-default-logo.txt || die "shutdown icon render failed"
python3 - "$_TMP_ICON" <<'PY' || die "shutdown icon is not a 456x72 PNG"
import struct
import sys
data = open(sys.argv[1], 'rb').read()
assert data[:8] == b'\x89PNG\r\n\x1a\n', "not a PNG"
w, h = struct.unpack(">II", data[16:24])
assert (w, h) == (456, 72), "icon is %sx%s, expected 456x72" % (w, h)
PY
rm -f "$_TMP_ICON"
python3 - "$FORK_OUT/default/plymouth" <<'PY' || die "staged plymouth PNGs have wrong dimensions"
import os
import struct
import sys
expected = {
    "logo.png": (912, 144),
    "shutdown.png": (3840, 2160),
    "lock.png": (84, 96),
    "entry.png": (286, 48),
    "bullet.png": (14, 14),
    "progress_box.png": (300, 10),
    "progress_bar.png": (300, 10),
}
for name, (ew, eh) in expected.items():
    data = open(os.path.join(sys.argv[1], name), 'rb').read()
    assert data[:8] == b'\x89PNG\r\n\x1a\n', f"{name} is not a PNG"
    w, h = struct.unpack(">II", data[16:24])
    assert (w, h) == (ew, eh), f"{name} is {w}x{h}, expected {ew}x{eh}"
PY
grep -Fq '/usr/share/hexciri/default/splash/shutdown-handoff' "$FORK_OUT/etc/systemd/system/hexciri-shutdown-splash.service" || die "hold service does not point at /usr/share/hexciri/default/splash/shutdown-handoff"
grep -Fq '/usr/share/hexciri/default/splash/shutdown-handoff' "$FORK_OUT/etc/systemd/system/plymouth-reboot.service" || die "plymouth-reboot override does not point at the handoff"
grep -Fq 'Theme=hexciri' "$FORK_OUT/etc/plymouth/plymouthd.conf" || die "plymouthd.conf does not name Theme=hexciri"
grep -Fq '/var/lib/hexciri/login/shutdown.png' "$FORK_OUT/default/plymouth/hexciri.script" || die "hexciri.script does not read /var/lib/hexciri/login/shutdown.png"
grep -Fq 'publish_shutdown_icon' "$FORK_OUT/bin/hexciri-theme-set-splash-colors" || die "splash-colors writer has no publish_shutdown_icon"
grep -Fq 'SHUTDOWN_ICON' "$FORK_OUT/bin/hexciri-theme-set-splash" || die "splash caller has no SHUTDOWN_ICON check"
grep -Fq '"update.boot-logo":' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "hexciri-menu.jsonc missing update.boot-logo row"
grep -Fq 'plymouth-start.service' "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" || die "dracut start hook has no plymouth-start mask"
grep -Fq 'ImageDir=/usr/share/plymouth/themes/hexciri' "$FORK_OUT/default/plymouth/hexciri.plymouth" || die "hexciri.plymouth does not name the hexciri theme dir"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]' "$FORK_OUT/default/plymouth" "$FORK_OUT/default/splash/shutdown-handoff" "$FORK_OUT/bin/hexciri-theme-set-splash-icon" "$FORK_OUT/etc/plymouth" "$FORK_OUT/etc/systemd/system/hexciri-shutdown-splash.service" "$FORK_OUT/etc/systemd/system/plymouth-reboot.service" "$FORK_OUT/etc/systemd/system/plymouth-poweroff.service" "$FORK_OUT/etc/systemd/system/plymouth-halt.service" "$FORK_OUT/etc/systemd/system/plymouth-kexec.service" "$FORK_OUT/etc/systemd/system/greetd.service.d" "$FORK_OUT/etc/systemd/system/user@.service.d" "$FORK_OUT/etc/systemd/system/session-.scope.d" "$FORK_OUT/bin/hexciri-theme-set-splash" "$FORK_OUT/bin/hexciri-theme-set-splash-colors" "$FORK_OUT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" 2>/dev/null | grep -v 'Omarchy 4.6\|upstream Omarchy\|from upstream\|omarchy-theme-color' | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged shutdown-splash files"
fi
info "  plymouth-shutdown: Omarchy 4.6 Plymouth shutdown splash staged (theme + units + handoff + shutdown icon; installer edits next)"
