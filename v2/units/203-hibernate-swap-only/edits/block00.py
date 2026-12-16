"""Keep the hibernation swapfile for hibernating only (upstream #22995).

The swapfile holds the hibernation image and nothing else. Leaving it on at
boot lets the desktop swap to disk under memory pressure, which freezes it
before systemd-oomd can act. It becomes noauto in fstab and
hexciri-hibernate-swap.service turns it on only around hibernate.
"""
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


SETUP = "bin/hexciri-hibernation-setup"
REMOVE = "bin/hexciri-hibernation-remove"
AVAILABLE = "bin/hexciri-hibernation-available"
ENCRYPTED = "bin/hexciri-hibernation-encrypted"

edit(SETUP,
     """# The device resume= names for the filesystem holding the swapfile. A kernel name
""",
     """# The swapfile holds the hibernation image and nothing else. Swapping to it is
# what freezes the desktop when memory runs out: pressure never holds long
# enough for systemd-oomd while every app waits on the disk. So it is noauto in
# fstab, and hexciri-hibernate-swap.service turns it on only to hibernate.
# The fstab entry changes last, so a failed install leaves the swapfile in use
# at boot rather than a machine that can no longer hibernate.
use_swapfile_only_for_hibernation() {
  local fstab

  sudo systemctl enable hexciri-hibernate-swap.service || return 1

  fstab=$(awk -v file="$SWAP_FILE" '
    $1 == file && $3 == "swap" && $4 !~ /(^|,)noauto(,|$)/ {
      gsub(/(^|,)defaults(,|$)/, ",", $4); gsub(/^,+|,+$/, "", $4)
      $4 = $4 == "" ? "noauto" : "noauto," $4
    }
    { print }' /etc/fstab) || return 1
  if [[ $fstab != "$(</etc/fstab)" ]]; then
    printf '%s\\n' "$fstab" | sudo tee /etc/fstab >/dev/null
  fi
}

# The device resume= names for the filesystem holding the swapfile. A kernel name
""",
     "setup: keep the swapfile for hibernation only")

edit(SETUP,
     """  rename_resume_device || exit 1
  rebuild_renamed_resume_device || exit 1
  echo "Hibernation is already set up"
""",
     """  rename_resume_device || exit 1
  rebuild_renamed_resume_device || exit 1
  if grep -Fq "$SWAP_FILE" /etc/fstab && ! use_swapfile_only_for_hibernation; then
    echo "Could not set the swapfile aside for hibernation" >&2
    exit 1
  fi
  echo "Hibernation is already set up"
""",
     "setup: convert an existing always-on swapfile")

edit(SETUP,
     """  printf "\\n# Btrfs swapfile for system hibernation\\n%s none swap defaults,pri=0 0 0\\n" "$SWAP_FILE" | sudo tee -a /etc/fstab >/dev/null
""",
     """  printf "\\n# Btrfs swapfile for system hibernation\\n%s none swap noauto,pri=0 0 0\\n" "$SWAP_FILE" | sudo tee -a /etc/fstab >/dev/null
""",
     "setup: a new fstab entry is noauto")

edit(SETUP,
     """# Enable swap
if ! swapon --show | grep -q "$SWAP_FILE"; then
  echo "Enabling swap on $SWAP_FILE"
  sudo swapon -p 0 "$SWAP_FILE"
fi
""",
     """# Enable swap
if ! swapon --show | grep -q "$SWAP_FILE"; then
  echo "Enabling swap on $SWAP_FILE"
  sudo swapon -p 0 "$SWAP_FILE"
fi

if ! use_swapfile_only_for_hibernation; then
  echo "Could not set the swapfile aside for hibernation" >&2
  exit 1
fi
""",
     "setup: install and enable the hibernate-swap unit")

edit(REMOVE,
     """# Remove swapfile
if [[ -f $SWAP_FILE ]]; then
""",
     """# Remove what turns the swapfile on only to hibernate
if [[ -f /etc/systemd/system/hexciri-hibernate-swap.service ]]; then
  sudo systemctl disable hexciri-hibernate-swap.service || exit 1
  sudo rm -f /etc/systemd/system/hexciri-hibernate-swap.service /run/hexciri-hibernate-swap
fi
sudo rm -f /etc/systemd/system/systemd-logind.service.d/10-hexciri-hibernate-swap.conf
sudo systemctl daemon-reload

# Remove swapfile
if [[ -f $SWAP_FILE ]]; then
""",
     "remove: clean up the hibernate-swap unit and drop-in")

edit(AVAILABLE,
     """RESUME_CONF_PATH="${HEXCIRI_RESUME_CONF_PATH:-/etc/mkinitcpio.conf.d/omarchy_resume.conf}"
""",
     """RESUME_CONF_PATH="${HEXCIRI_RESUME_CONF_PATH:-/etc/mkinitcpio.conf.d/omarchy_resume.conf}"
SWAP_FILE="${HEXCIRI_HIBERNATION_SWAP_FILE:-/swap/swapfile}"
""",
     "available: name the hibernation swapfile")

edit(AVAILABLE,
     """SWAPSIZE_KB=$(awk '!/Filename|zram/ {sum += $3} END {print sum+0}' "$SWAPS_PATH")
SWAPSIZE=$(( 1024 * ${SWAPSIZE_KB:-0} ))
""",
     """SWAPSIZE_KB=$(awk '!/Filename|zram/ {sum += $3} END {print sum+0}' "$SWAPS_PATH")
SWAPSIZE=$(( 1024 * ${SWAPSIZE_KB:-0} ))

# The hibernation swapfile is only switched on to hibernate, so count it too.
if ! awk -v file="$SWAP_FILE" '$1 == file { found = 1 } END { exit !found }' "$SWAPS_PATH" &&
  SWAPFILE_SIZE=$(stat -c %s "$SWAP_FILE" 2>/dev/null); then
  SWAPSIZE=$(( SWAPSIZE + SWAPFILE_SIZE ))
fi
""",
     "available: count the switched-off swapfile")

edit(ENCRYPTED,
     """found=0
""",
     """SWAP_FILE="${HEXCIRI_HIBERNATION_SWAP_FILE:-/swap/swapfile}"
FSTAB="${HEXCIRI_FSTAB_PATH:-/etc/fstab}"
found=0
""",
     "encrypted: name the swapped-off swapfile")

edit(ENCRYPTED,
     """done < <(swapon --show=NAME --noheadings --raw)
""",
     """done < <(
  swapon --show=NAME --noheadings --raw
  # The hibernation swapfile is only switched on to hibernate, and the image goes there.
  awk -v file="$SWAP_FILE" '$1 == file && $3 == "swap" { found = 1 } END { exit !found }' "$FSTAB" 2>/dev/null &&
    echo "$SWAP_FILE"
)
""",
     "encrypted: judge the switched-off swapfile too")

print("hibernation swapfile: %d edits applied" % changed)
