import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-drive-automount"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# PR #25031: automount non-system ext* drives despite UDISKS_AUTO=0.
old_header = ('# Lightweight UDisks2 event watcher replacing udiskie (~23 MiB Python) with\n'
              '# gdbus monitor + bash (~1.8 MiB). Mounts removable filesystems with\n'
              '# HintAuto=true and HintIgnore=false (following CryptoBackingDevice for\n'
              '# unlocked LUKS cleartext devices), and delegates locked LUKS partitions to\n'
              '# hexciri-drive-unlock.\n')
new_header = ('# Lightweight UDisks2 event watcher replacing udiskie (~23 MiB Python) with\n'
              '# gdbus monitor + bash (~1.8 MiB). Follows UDisks2 automount hints except for\n'
              '# non-system ext filesystems and delegates locked LUKS partitions to\n'
              '# hexciri-drive-unlock.\n')
if old_header in s:
    s = s.replace(old_header, new_header, 1)
    print("patched: drive-automount header (#25031)")
elif new_header in s:
    print("drive-automount header: already present, skipping")
else:
    sys.exit("ERROR: drive-automount header anchor not found")

old_props = ('    busctl get-property org.freedesktop.UDisks2 "$hint_path" \\\n'
             '      org.freedesktop.UDisks2.Block HintAuto HintIgnore 2>/dev/null\n')
new_props = ('    busctl get-property org.freedesktop.UDisks2 "$hint_path" \\\n'
             '      org.freedesktop.UDisks2.Block HintAuto HintIgnore HintSystem IdType 2>/dev/null\n')
if old_props in s:
    s = s.replace(old_props, new_props, 1)
    print("patched: drive-automount fetches HintSystem + IdType")
elif new_props in s:
    print("drive-automount props: already present, skipping")
else:
    sys.exit("ERROR: drive-automount props anchor not found")

old_check = ('  [[ ${props[0]:-} == "b true" && ${props[1]:-} == "b false" ]] || return 0\n')
new_check = ('  # e2fsprogs\'s 64-ext4.rules sets UDISKS_AUTO=0 (HintAuto=false) on ext*\n'
             '  # filesystems; still automount them on non-system, non-ignored drives.\n'
             '  [[ ${props[1]:-} == "b false" ]] || return 0\n'
             '  if [[ ${props[0]:-} != "b true" ]]; then\n'
             '    [[ ${props[2]:-} == "b false" && ${props[3]:-} =~ ^s\\ \\"(ext2|ext3|ext4|ext4dev|jbd)\\"$ ]] || return 0\n'
             '  fi\n')
if old_check in s:
    s = s.replace(old_check, new_check, 1)
    print("patched: drive-automount allows non-system ext filesystems")
elif new_check in s:
    print("drive-automount ext check: already present, skipping")
else:
    sys.exit("ERROR: drive-automount check anchor not found")

# Fix the while-read to keep the pipe open.
old_while = ('while IFS= read -r line <&"${MONITOR[0]}"; do\n')
new_while = ('# Keep the pipe open through the last event even if Bash reaps the monitor.\n'
             'while IFS= read -r line; do\n')
if old_while in s:
    s = s.replace(old_while, new_while, 1)
    print("patched: drive-automount keeps monitor pipe open")
elif new_while in s:
    print("drive-automount pipe: already present, skipping")
else:
    sys.exit("ERROR: drive-automount while anchor not found")

old_done = ('done\n')
# Only replace the last 'done' that follows the handle_block_device call.
# The file has multiple 'done' lines; target the one after InterfacesAdded.
old_block = ('  if [[ $line =~ InterfacesAdded\\ \\(objectpath\\ \\\'(/org/freedesktop/UDisks2/block_devices/[^\\\']+)\\\' ]]; then\n'
             '    handle_block_device "${BASH_REMATCH[1]}"\n'
             '  fi\ndone\n')
new_block = ('  if [[ $line =~ InterfacesAdded\\ \\(objectpath\\ \\\'(/org/freedesktop/UDisks2/block_devices/[^\\\']+)\\\' ]]; then\n'
             '    handle_block_device "${BASH_REMATCH[1]}"\n'
             '  fi\ndone <&"${MONITOR[0]}"\n')
if old_block in s:
    s = s.replace(old_block, new_block, 1)
    print("patched: drive-automount reads from monitor fd")
elif new_block in s:
    print("drive-automount fd redirect: already present, skipping")
else:
    sys.exit("ERROR: drive-automount done anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
