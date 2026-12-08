import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("boot-splash-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "install.sh")
layouts = os.path.join(FORK_OUT, "default/splash/layouts")
s = open(path).read()
lay = open(layouts).read()
seen = []


def _die(msg):
    sys.exit("boot-splash-edits: " + msg)


def edit(which, label, old, new, marker):
    if which == "install":
        text = s
    else:
        text = lay
    if marker in text:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if text.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {text.count(old)})")
    text = text.replace(old, new, 1)
    if which == "install":
        globals()["s"] = text
    else:
        globals()["lay"] = text
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# 1. Boot-splash packages: sway + seatd + adwaita-cursors, after the
# Quickshell test block, before the GPU detection section. Quickshell is
# installed just above; without sway/seatd the module's check() skips the
# splash and the boot stays on the console.
edit("install", "splash-packages",
     '  warn "quickshell binary not found after install. Fallback: yay -S quickshell-git"\nfi\n\n# --- GPU detection and drivers ---',
     '  warn "quickshell binary not found after install. Fallback: yay -S quickshell-git"\nfi\n\n# --- Boot splash (sway + seatd, Omarchy 4.6, patch 180) ---\n# The boot splash draws with sway + seatd + Quickshell in the initramfs\n# (dracut module 50hexciri-splash). Quickshell is installed above; sway\n# and seatd come here, plus the Adwaita cursor the splash draws the\n# pointer with. Without them the module\'s check() skips the splash and\n# the boot stays on the console.\nstep "Installing boot splash packages (sway, seatd, Adwaita cursor)"\nrun_pacman "Boot splash" -S --needed --noconfirm sway seatd adwaita-cursors || warn "Boot splash packages failed to install; the boot splash will be skipped (check() in 50hexciri-splash) until they are installed"\n\n# --- GPU detection and drivers ---',
     "Installing boot splash packages")

# 2. Place the staged system files (dracut conf, hold service, pacman hook),
# after patch 179's last login-screen placement.
edit("install", "place-staged-splash",
     'place_staged_system_file "etc/systemd/system/systemd-hybrid-sleep.service.d/10-hexciri-login-recover.conf" "$_SYSROOT/etc/systemd/system/systemd-hybrid-sleep.service.d/10-hexciri-login-recover.conf" 644 _SYSTEMD_CHANGED\n',
     'place_staged_system_file "etc/systemd/system/systemd-hybrid-sleep.service.d/10-hexciri-login-recover.conf" "$_SYSROOT/etc/systemd/system/systemd-hybrid-sleep.service.d/10-hexciri-login-recover.conf" 644 _SYSTEMD_CHANGED\n'
     '# Patch 180: Omarchy 4.6 boot splash (dracut). The dracut conf enables\n'
     '# the 50hexciri-splash module; the hold service keeps the splash\'s last\n'
     '# picture until a compositor takes the displays; the pacman hook\n'
     '# rebuilds the image when sway/seatd/quickshell/libwlroots upgrade.\n'
     'place_staged_system_file "etc/dracut.conf.d/hexciri-splash.conf" "$_SYSROOT/etc/dracut.conf.d/hexciri-splash.conf" 644\n'
     'place_staged_system_file "etc/systemd/system/hexciri-splash-hold.service" "$_SYSROOT/etc/systemd/system/hexciri-splash-hold.service" 644 _SYSTEMD_CHANGED\n'
     'place_staged_system_file "usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" "$_SYSROOT/usr/share/libalpm/hooks/90-hexciri-boot-splash.hook" 644\n',
     "hexciri-splash.conf")

# 3. The sudoers rule for the boot-image rebuild, visudo-checked like
# theme-splash above: the theme hook runs the sync helper in the background
# with sudo -n, where no terminal can carry a password prompt.
edit("install", "sudoers-boot-splash",
     '# Patch 170: disable the sudo first-time lecture (upstream #20531).\n# The fork carries no other etc/sudoers.d files from upstream (only\n',
     '# Patch 180: passwordless boot-image rebuild (boot splash).\n'
     '# Same visudo-checked pattern as theme-splash above. The theme hook runs\n'
     '# the sync helper in the background with sudo -n, where no terminal can\n'
     '# carry a password prompt.\n'
     'if [ -f "$FORK_OUT/etc/sudoers.d/hexciri-boot-splash" ]; then\n'
     '  TMP_SUDOERS="$(mktemp)"\n'
     '  cp -a "$FORK_OUT/etc/sudoers.d/hexciri-boot-splash" "$TMP_SUDOERS"\n'
     '  if visudo -cf "$TMP_SUDOERS" >/dev/null 2>&1; then\n'
     '    sudo install -Dm440 "$TMP_SUDOERS" /etc/sudoers.d/hexciri-boot-splash && info "Installed: /etc/sudoers.d/hexciri-boot-splash (passwordless boot-image rebuild)" || warn "could not install /etc/sudoers.d/hexciri-boot-splash, theme change will not rebuild the boot image"\n'
     '  else\n'
     '    warn "sudoers hexciri-boot-splash failed visudo -cf, NOT installed (theme change will not rebuild the boot image)"\n'
     '  fi\n'
     '  rm -f "$TMP_SUDOERS"\n'
     'else\n'
     '  warn "fork etc/sudoers.d/hexciri-boot-splash not found, theme change will not rebuild the boot image"\n'
     'fi\n'
     '# Patch 170: disable the sudo first-time lecture (upstream #20531).\n# The fork carries no other etc/sudoers.d files from upstream (only\n',
     "sudoers.d/hexciri-boot-splash")

# 4. The provision step, after the greetd switch step: append `splash` to
# /etc/kernel/cmdline once, regenerate the boot entries (reinstall-kernels)
# so the new command line and the rebuilt initramfs take effect, and
# otherwise run the hash-gated sync. Best-effort throughout: a failure
# warns, it never fails the update.
edit("install", "boot-splash-step",
     '  sudo systemctl enable greetd.service\n  info "Login screen set to greetd for ${USER:-the first account}; reboot to use it"\nfi\n# --- SDDM fingerprint (login unlock, 2026-11-23) ---\n',
     '  sudo systemctl enable greetd.service\n  info "Login screen set to greetd for ${USER:-the first account}; reboot to use it"\nfi\n'
     '# --- Boot splash (Omarchy 4.6, patch 180) ---\n'
     '# The boot splash runs when `splash` is on the kernel command line. The\n'
     '# command line lives in /etc/kernel/cmdline (kernel-install reads it when\n'
     '# it writes the boot entries); append `splash` there once, then rebuild\n'
     '# the initramfs (dracut, with the 50hexciri-splash module) and regenerate\n'
     '# the entries so the new command line takes effect. Later updates only\n'
     '# rebuild when the splash inputs changed (hexciri-boot-sync-dracut hashes\n'
     '# them). Best-effort throughout: a failure warns, it never fails the update.\n'
     '# Disable it with plymouth.enable=0 on the kernel command line.\n'
     '# Quiet boot (post-conversion fix): `quiet loglevel=3` rides the same\n'
     '# command line so boot shows the splash instead of the kernel log.\n'
     '# Same once-only appends below; kernel-install re-reads the file on\n'
     '# every kernel update, so quiet survives kernel updates.\n'
     'step "Setting up the boot splash (splash cmdline + initramfs rebuild)"\n'
     'if [ -x "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" ] && command -v dracut-rebuild >/dev/null 2>&1; then\n'
     '  _CMDLINE_FILE=/etc/kernel/cmdline\n'
     '  _CMDLINE_CHANGED=0\n'
     '  if [ -f "$_CMDLINE_FILE" ]; then\n'
     '    if ! grep -qE \'(^|[[:space:]])splash([[:space:]]|$|=1|=yes|=y|=true|=on)\' "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '      _CMDLINE_NOW=$(tr -s \' \\t\\n\' \' \' <"$_CMDLINE_FILE" 2>/dev/null | sed \'s/^ *//;s/ *$//\')\n'
     '      _CMDLINE_TMP=$(mktemp)\n'
     '      printf \'%s splash\\n\' "$_CMDLINE_NOW" >"$_CMDLINE_TMP"\n'
     '      if sudo install -m 644 "$_CMDLINE_TMP" "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '        _CMDLINE_CHANGED=1\n'
     '        info "  boot splash: added splash to /etc/kernel/cmdline"\n'
     '      else\n'
     '        warn "  boot splash: could not add splash to /etc/kernel/cmdline (add it by hand and run reinstall-kernels)"\n'
     '      fi\n'
     '      rm -f "$_CMDLINE_TMP"\n'
     '    fi\n'
     '    # Quiet boot: `quiet` hides most kernel messages, loglevel=3 hides\n'
     '    # warnings too, leaving only errors, so the splash stays up instead\n'
     '    # of the kernel log. Same once-only pattern as splash above.\n'
     '    if ! grep -qE \'(^|[[:space:]])quiet([[:space:]]|$)\' "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '      _CMDLINE_NOW=$(tr -s \' \\t\\n\' \' \' <"$_CMDLINE_FILE" 2>/dev/null | sed \'s/^ *//;s/ *$//\')\n'
     '      _CMDLINE_TMP=$(mktemp)\n'
     '      printf \'%s quiet\\n\' "$_CMDLINE_NOW" >"$_CMDLINE_TMP"\n'
     '      if sudo install -m 644 "$_CMDLINE_TMP" "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '        _CMDLINE_CHANGED=1\n'
     '        info "  boot splash: added quiet to /etc/kernel/cmdline"\n'
     '      else\n'
     '        warn "  boot splash: could not add quiet to /etc/kernel/cmdline (add it by hand and run reinstall-kernels)"\n'
     '      fi\n'
     '      rm -f "$_CMDLINE_TMP"\n'
     '    fi\n'
     '    # Any loglevel already set wins: only add loglevel=3 when no\n'
     '    # loglevel= is on the line at all (a later loglevel= would win\n'
     '    # over an earlier one, so appending blindly is still safe).\n'
     '    if ! grep -qE \'(^|[[:space:]])loglevel=[0-9]+([[:space:]]|$)\' "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '      _CMDLINE_NOW=$(tr -s \' \\t\\n\' \' \' <"$_CMDLINE_FILE" 2>/dev/null | sed \'s/^ *//;s/ *$//\')\n'
     '      _CMDLINE_TMP=$(mktemp)\n'
     '      printf \'%s loglevel=3\\n\' "$_CMDLINE_NOW" >"$_CMDLINE_TMP"\n'
     '      if sudo install -m 644 "$_CMDLINE_TMP" "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '        _CMDLINE_CHANGED=1\n'
     '        info "  boot splash: added loglevel=3 to /etc/kernel/cmdline"\n'
     '      else\n'
     '        warn "  boot splash: could not add loglevel=3 to /etc/kernel/cmdline (add it by hand and run reinstall-kernels)"\n'
     '      fi\n'
     '      rm -f "$_CMDLINE_TMP"\n'
     '    fi\n'
     '  else\n'
     '    # No cmdline file: kernel-install falls back to /proc/cmdline, so seed\n'
     '    # the file from the running command line plus splash, quiet, loglevel=3.\n'
     '    _CMDLINE_SEED=$(tr \'\\0\' \' \' </proc/cmdline 2>/dev/null | sed \'s/ *$//\')\n'
     '    _CMDLINE_TMP=$(mktemp)\n'
     '    printf \'%s splash quiet loglevel=3\\n\' "$_CMDLINE_SEED" >"$_CMDLINE_TMP"\n'
     '    if sudo install -m 644 "$_CMDLINE_TMP" "$_CMDLINE_FILE" 2>/dev/null; then\n'
     '      _CMDLINE_CHANGED=1\n'
     '      info "  boot splash: wrote /etc/kernel/cmdline from the running command line + splash, quiet, loglevel=3"\n'
     '    else\n'
     '      warn "  boot splash: could not write /etc/kernel/cmdline (add splash by hand and run reinstall-kernels)"\n'
     '    fi\n'
     '    rm -f "$_CMDLINE_TMP"\n'
     '  fi\n'
     '  if [ "$_CMDLINE_CHANGED" = 1 ]; then\n'
     '    # New command line: regenerate the entries (which rebuilds the\n'
     '    # initramfs too) so the splash is in the image and the entries.\n'
     '    if sudo reinstall-kernels >/dev/null 2>&1; then\n'
     '      info "  boot splash: boot entries regenerated (splash cmdline + initramfs)"\n'
     '    elif sudo dracut-rebuild >/dev/null 2>&1; then\n'
     '      info "  boot splash: initramfs rebuilt (dracut-rebuild); run reinstall-kernels by hand for the new cmdline"\n'
     '    else\n'
     '      warn "  boot splash: reinstall-kernels and dracut-rebuild both failed; run one by hand and reboot"\n'
     '    fi\n'
     '    sudo "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" --record 2>/dev/null || true\n'
     '  else\n'
     '    # Command line already has splash: rebuild only if the splash inputs changed.\n'
     '    sudo "$HEXCIRI_PATH/bin/hexciri-boot-sync-dracut" 2>/dev/null || warn "  boot splash: initramfs sync failed (run hexciri-boot-sync-dracut by hand)"\n'
     '  fi\n'
     'else\n'
     '  warn "  boot splash: dracut or hexciri-boot-sync-dracut missing; the boot splash is not built (install dracut and re-run)"\n'
     'fi\n'
     '# --- SDDM fingerprint (login unlock, 2026-11-23) ---\n',
     "Setting up the boot splash")

# 5. The staged layouts file (from patch 179): one stale comment still names
# the mkinitcpio hook config. The list is inline below.
edit("layouts", "layouts-comment",
     '# The list in etc/mkinitcpio.conf.d/omarchy_hooks.conf. Serbian Latin (rs with\n',
     '# The list is inline below. Serbian Latin (rs with\n',
     "The list is inline below.")

if not seen:
    _die("no install.sh edits applied or present")
for which, content, target in (("install", s, path), ("layouts", lay, layouts)):
    tmp = target + ".tmp180"
    open(tmp, "w").write(content)
    os.replace(tmp, target)
print("patch 180: install.sh edits applied")
