import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "install.sh")
s = open(path).read()
seen = []


def _die(msg):
    sys.exit("plymouth-shutdown-edits: " + msg)


def edit(label, old, new, marker):
    global s
    if marker in s:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if s.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {s.count(old)})")
    s = s.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# 1. Fresh installs: plymouth joins CORE_PKGS. The boot splash is the
# dracut one (181); this package is shutdown only.
edit("core-plymouth",
     """  polkit rtkit gnome-keyring libsecret
""",
     """  polkit rtkit gnome-keyring libsecret
  plymouth # Plymouth shutdown splash (patch 183): plymouthd + the hexciri theme for the shutdown screen; the boot splash is the dracut one (181), this package is shutdown only.
""",
     "plymouth # Plymouth shutdown splash")

# 2. Plymouth leaves the banned-subset list: the shutdown splash installs
# the package and stages default/plymouth/ plus its units.
edit("unban-plymouth",
     """  for banned in apps limine snapper plymouth docker; do
""",
     """  # Patch 183: plymouth left the banned list: the shutdown splash installs
  # the plymouth package and stages default/plymouth/ plus its units.
  for banned in apps limine snapper docker; do
""",
     "plymouth left the banned list")

# 3. Place the staged system files (plymouthd.conf, hold service, four
# plymouth-*.service overrides, three drop-ins, four dracut-module
# files), after patch 181's last boot-splash placement.
edit("place-staged-plymouth",
     """place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" 644
""",
     """place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" 644
# Patch 183: Plymouth shutdown splash. plymouthd.conf names the hexciri
# theme; the hold service keeps sessions alive until Plymouth takes over;
# the four plymouth-*.service files are full overrides (handoff first,
# then plymouthd on tty63); the drop-ins pull the hold service in from
# greetd, user managers and login sessions. The four dracut-module files
# are placed here too: patch 181 staged them but nothing ever copied
# FORK_OUT/usr/lib/dracut/ to the live system, so the module (and the
# boot mask its start hook gains) never landed.
place_staged_system_file "etc/plymouth/plymouthd.conf" "$_SYSROOT/etc/plymouth/plymouthd.conf" 644
place_staged_system_file "etc/systemd/system/hexciri-shutdown-splash.service" "$_SYSROOT/etc/systemd/system/hexciri-shutdown-splash.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-reboot.service" "$_SYSROOT/etc/systemd/system/plymouth-reboot.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-poweroff.service" "$_SYSROOT/etc/systemd/system/plymouth-poweroff.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-halt.service" "$_SYSROOT/etc/systemd/system/plymouth-halt.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/plymouth-kexec.service" "$_SYSROOT/etc/systemd/system/plymouth-kexec.service" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/greetd.service.d/20-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/greetd.service.d/20-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/user@.service.d/30-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/user@.service.d/30-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "etc/systemd/system/session-.scope.d/10-hexciri-shutdown-splash.conf" "$_SYSROOT/etc/systemd/system/session-.scope.d/10-hexciri-shutdown-splash.conf" 644 _SYSTEMD_CHANGED
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-late.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-emergency.sh" 755
""",
     "hexciri-shutdown-splash.service")

# 4. The provision step, inside the fork+placement guard (so it runs on a
# patch-only `hexciri update`, where --re-apply skips system provisioning
# and the post-placement provision region): install plymouth if missing,
# copy the theme to /usr/share/plymouth/themes/hexciri/, render the
# shutdown icon once, and run the hash-gated initramfs sync so the
# dracut module + boot mask land in the image. Best-effort throughout:
# a failure warns, it never fails the update.
edit("shutdown-splash-step",
     """fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)
""",
     """# --- Plymouth shutdown splash (Omarchy 4.6, patch 183) ---
# Inside the fork+placement guard on purpose: a patch-only `hexciri
# update` runs --re-apply, which skips system provisioning (CORE_PKGS)
# and the post-placement provision region, so the package, the theme
# copy, the icon render and the initramfs sync would never run on the
# update that delivers this patch. Everything here is best-effort and
# idempotent: --needed skips an installed plymouth, the theme copy
# replaces the same files, the icon render no-ops when colors + icon
# are current, and the sync rebuilds only when its input hash changed.
# A failure warns, it never fails the update.
step "Setting up the Plymouth shutdown splash (plymouth + theme + icon)"
if [ -x /usr/bin/plymouthd ]; then
  info "  shutdown splash: plymouth already installed"
elif sudo pacman -S --needed --noconfirm plymouth >/dev/null 2>&1; then
  info "  shutdown splash: plymouth installed"
else
  warn "  shutdown splash: could not install plymouth (install by hand: sudo pacman -S plymouth); the shutdown screen stays black until it is installed"
fi
if [ -d "$HEXCIRI_PATH/default/plymouth" ] && [ -x /usr/bin/plymouthd ]; then
  if sudo rm -rf /usr/share/plymouth/themes/hexciri && sudo cp -a "$HEXCIRI_PATH/default/plymouth" /usr/share/plymouth/themes/hexciri; then
    info "  shutdown splash: theme installed to /usr/share/plymouth/themes/hexciri"
  else
    warn "  shutdown splash: could not install the plymouth theme (copy by hand: sudo cp -a $HEXCIRI_PATH/default/plymouth /usr/share/plymouth/themes/hexciri)"
  fi
else
  warn "  shutdown splash: theme source $HEXCIRI_PATH/default/plymouth missing or plymouth not installed, theme not installed"
fi
if [ -x "$HEXCIRI_PATH/bin/hexciri-theme-set-splash" ]; then
  "$HEXCIRI_PATH/bin/hexciri-theme-set-splash" 2>/dev/null && info "  shutdown splash: shutdown icon rendered to /var/lib/hexciri/login/shutdown.png" || info "  shutdown splash: could not render the shutdown icon (next theme change retries)"
fi
if [ -x "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" ] && command -v dracut-rebuild >/dev/null 2>&1; then
  sudo "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" 2>/dev/null && info "  shutdown splash: initramfs in sync (dracut module + boot mask)" || warn "  shutdown splash: initramfs sync failed (run hexciri-boot-sync-dracut by hand)"
fi

fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)
""",
     "Setting up the Plymouth shutdown splash")

if not seen:
    _die("no install.sh edits applied or present")
tmp = path + ".tmp183"
open(tmp, "w").write(s)
os.replace(tmp, path)
print("patch 183: install.sh edits applied")
