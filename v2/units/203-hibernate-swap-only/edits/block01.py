import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


edit('bin/hexciri-hibernation-available',
     'if [[ $SLEEP_STATES != *" disk "* ]]; then\n  exit 1\nfi\n\n# Sum all swap sizes (excluding zram)\nSWAPSIZE_KB=$(awk \'!/Filename|zram/ {sum += $3} END {print sum+0}\' "$SWAPS_PATH")\n',
     'if [[ $SLEEP_STATES != *" disk "* ]]; then\n  exit 1\nfi\n\n# logind cannot hibernate again until this boot\'s kernel guard expires.\n[[ ! -e ${HEXCIRI_HIBERNATION_PAUSE_FILE:-/run/systemd/sleep.conf.d/90-hexciri-kernel-upgrade.conf} ]] || exit 1\n\n# Sum all swap sizes (excluding zram)\nSWAPSIZE_KB=$(awk \'!/Filename|zram/ {sum += $3} END {print sum+0}\' "$SWAPS_PATH")\n',
     'bin/hexciri-hibernation-available hunk 1')

edit('bin/hexciri-hibernation-setup',
     '  [[ $suffix =~ ^[[:alnum:]]{6}$ ]]\n}\n\n# The swapfile holds the hibernation image and nothing else. Swapping to it is\n# what freezes the desktop when memory runs out: pressure never holds long\n# enough for systemd-oomd while every app waits on the disk. So it is noauto in\n',
     '  [[ $suffix =~ ^[[:alnum:]]{6}$ ]]\n}\n\ninstall_kernel_guard() {\n  local hook=90-hexciri-hibernation-kernel.hook\n  sudo mkdir -p /etc/pacman.d/hooks &&\n    install_root_file "$HEXCIRI_PATH/default/libalpm/hooks/$hook" "/etc/pacman.d/hooks/$hook" 0644 &&\n    sudo /usr/share/hexciri/bin/hexciri-hibernation-kernel-guard --check-installed\n}\n\n# The swapfile holds the hibernation image and nothing else. Swapping to it is\n# what freezes the desktop when memory runs out: pressure never holds long\n# enough for systemd-oomd while every app waits on the disk. So it is noauto in\n',
     'bin/hexciri-hibernation-setup hunk 2')

edit('bin/hexciri-hibernation-setup',
     '\n# Check if hibernation is already configured\nif [[ -f $MKINITCPIO_CONF ]] && grep -q "^HOOKS+=(resume)$" "$MKINITCPIO_CONF"; then\n  # Fix empty resume_offset if btrfs map-swapfile failed during initial setup\n  if [[ -f $RESUME_DROP_IN ]] && grep -q \'resume_offset="$\' "$RESUME_DROP_IN" && [[ -f $SWAP_FILE ]]; then\n    RESUME_OFFSET=$(sudo btrfs inspect-internal map-swapfile -r "$SWAP_FILE" 2>/dev/null)\n',
     '\n# Check if hibernation is already configured\nif [[ -f $MKINITCPIO_CONF ]] && grep -q "^HOOKS+=(resume)$" "$MKINITCPIO_CONF"; then\n  install_kernel_guard || exit 1\n\n  # Fix empty resume_offset if btrfs map-swapfile failed during initial setup\n  if [[ -f $RESUME_DROP_IN ]] && grep -q \'resume_offset="$\' "$RESUME_DROP_IN" && [[ -f $SWAP_FILE ]]; then\n    RESUME_OFFSET=$(sudo btrfs inspect-internal map-swapfile -r "$SWAP_FILE" 2>/dev/null)\n',
     'bin/hexciri-hibernation-setup hunk 3')

edit('bin/hexciri-hibernation-setup',
     '  echo "Enabling swap on $SWAP_FILE"\n  sudo swapon -p 0 "$SWAP_FILE"\nfi\n\nif ! use_swapfile_only_for_hibernation; then\n  echo "Could not set the swapfile aside for hibernation" >&2\n',
     '  echo "Enabling swap on $SWAP_FILE"\n  sudo swapon -p 0 "$SWAP_FILE"\nfi\n\ninstall_kernel_guard || exit 1\n\nif ! use_swapfile_only_for_hibernation; then\n  echo "Could not set the swapfile aside for hibernation" >&2\n',
     'bin/hexciri-hibernation-setup hunk 4')

edit('bin/hexciri-hibernation-remove',
     '\nMKINITCPIO_CONF="/etc/mkinitcpio.conf.d/omarchy_resume.conf"\n\n# Check if hibernation is configured\nif [[ ! -f $MKINITCPIO_CONF ]] || ! grep -q "^HOOKS+=(resume)$" "$MKINITCPIO_CONF"; then\n  echo "Hibernation is not set up"\n  exit 0\nfi\n',
     '\nMKINITCPIO_CONF="/etc/mkinitcpio.conf.d/omarchy_resume.conf"\n\nKERNEL_HOOK="/etc/pacman.d/hooks/90-hexciri-hibernation-kernel.hook"\nKERNEL_PAUSE="/run/systemd/sleep.conf.d/90-hexciri-kernel-upgrade.conf"\n\n# Check if hibernation is configured\nif { [[ ! -f $MKINITCPIO_CONF ]] || ! grep -q "^HOOKS+=(resume)$" "$MKINITCPIO_CONF"; } &&\n  [[ ! -e $KERNEL_HOOK && ! -e $KERNEL_PAUSE ]]; then\n  echo "Hibernation is not set up"\n  exit 0\nfi\n',
     'bin/hexciri-hibernation-remove hunk 5')

edit('bin/hexciri-hibernation-remove',
     'echo "Removing resume hook"\nsudo rm "$MKINITCPIO_CONF"\n\necho "Regenerating initramfs..."\nsudo limine-mkinitcpio\n\n',
     'echo "Removing resume hook"\nsudo rm "$MKINITCPIO_CONF"\n\n# Keep the kernel pause in place if removing the resume configuration fails.\nsudo rm -f -- "$KERNEL_HOOK" "$KERNEL_PAUSE" || exit 1\n\necho "Regenerating initramfs..."\nsudo limine-mkinitcpio\n\n',
     'bin/hexciri-hibernation-remove hunk 6')

print("hibernation kernel guard: %d edits applied" % changed)
