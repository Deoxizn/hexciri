import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("hexciri packages repo: INSTALLER_DIR is required")
path = os.path.join(installer_dir, "install.sh")

OLD = 'place_staged_system_file "etc/tmpfiles.d/hexciri-power-profiles.conf" "$_SYSROOT/etc/tmpfiles.d/hexciri-power-profiles.conf" 644 _POWER_CHANGED\n'
NEW = OLD + '''# Unit 206: reload running Hyprland sessions when hyprsm or hyprcalc is
# installed or removed, so the dynamic Activity/Calculator binds switch
# between btm/gnome-calculator and hyprsm/hyprcalc and revert on removal.
place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-package-keybinds.hook" 644
# Unit 206: optional [hexciri] package repository (hyprsm, hyprcalc). The
# packages are built by .github/workflows/packages.yml and published to the
# packages release; btm and gnome-calculator stay the defaults until a live
# test swaps them.
step "Adding Hexciri package repository to pacman.conf"
if grep -q '^\\[hexciri\\]' "${_SYSROOT}/etc/pacman.conf" 2>/dev/null; then
  info "Hexciri package repository already present in pacman.conf"
else
  if printf '\\n# Hexciri packages (hyprsm, hyprcalc)\\n[hexciri]\\nSigLevel = Optional\\nServer = https://github.com/Deoxizn/hexciri/releases/download/packages\\n' | sudo tee -a "${_SYSROOT}/etc/pacman.conf" >/dev/null; then
    info "Added [hexciri] package repository to pacman.conf (SigLevel = Optional)"
    if [ -z "$_SYSROOT" ]; then
      sudo pacman -Sy --noconfirm >/dev/null 2>&1 && info "Synced pacman databases (hyprsm and hyprcalc available)" || warn "could not sync pacman databases; run pacman -Sy before installing hyprsm or hyprcalc"
    fi
  else
    warn "could not add [hexciri] package repository to pacman.conf"
  fi
fi
'''

with open(path, encoding="utf-8") as f:
    s = f.read()
if NEW in s:
    print("hexciri packages repo placement: already present, skipping")
else:
    if s.count(OLD) != 1:
        sys.exit("hexciri packages repo placement: anchor occurs %d times, want 1" % s.count(OLD))
    with open(path, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: [hexciri] package repository in pacman.conf placement")
print("hexciri packages repo placement: done")
