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
# test swaps them. Put [hexciri] before [extra]: pacman picks a package from
# the first repository that lists its name, even when a later one has a newer
# version.
step "Adding Hexciri package repository to pacman.conf"
_hexciri_pacman_conf="${_SYSROOT}/etc/pacman.conf"
if [ -f "$_hexciri_pacman_conf" ] && awk '
  /^\\[hexciri\\]/ { found = 1; exit 0 }
  /^\\[extra\\]/ { exit 1 }
  END { if (!found) exit 1 }
' "$_hexciri_pacman_conf" 2>/dev/null; then
  info "Hexciri package repository already before [extra] in pacman.conf"
else
  if [ -f "$_hexciri_pacman_conf" ] && grep -q '^\\[hexciri\\]' "$_hexciri_pacman_conf" 2>/dev/null; then
    _hexciri_action="Moved"
  else
    _hexciri_action="Added"
  fi
  _hexciri_conf_tmp=$(mktemp) || _hexciri_conf_tmp=""
  if [ -n "$_hexciri_conf_tmp" ] && awk '
    BEGIN { placed = 0; skip = 0 }
    /^\\[hexciri\\]/ { skip = 1; next }
    skip && /^\\[/ { skip = 0 }
    skip { next }
    /^# Hexciri packages \\(hyprsm, hyprcalc\\)$/ { next }
    !placed && /^\\[extra\\]/ {
      print "# Hexciri packages (hyprsm, hyprcalc)"
      print "[hexciri]"
      print "SigLevel = Optional"
      print "Server = https://github.com/Deoxizn/hexciri/releases/download/packages"
      print ""
      placed = 1
    }
    { print }
    END {
      if (!placed) {
        print ""
        print "# Hexciri packages (hyprsm, hyprcalc)"
        print "[hexciri]"
        print "SigLevel = Optional"
        print "Server = https://github.com/Deoxizn/hexciri/releases/download/packages"
      }
    }
  ' "$_hexciri_pacman_conf" > "$_hexciri_conf_tmp" && sudo tee "$_hexciri_pacman_conf" < "$_hexciri_conf_tmp" >/dev/null; then
    info "${_hexciri_action} [hexciri] package repository before [extra] in pacman.conf (SigLevel = Optional)"
    if [ -z "$_SYSROOT" ]; then
      sudo pacman -Sy --noconfirm >/dev/null 2>&1 && info "Synced pacman databases (hyprsm and hyprcalc available)" || warn "could not sync pacman databases; run pacman -Sy before installing hyprsm or hyprcalc"
    fi
  else
    warn "could not add [hexciri] package repository to pacman.conf"
  fi
  [ -z "$_hexciri_conf_tmp" ] || rm -f "$_hexciri_conf_tmp"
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
