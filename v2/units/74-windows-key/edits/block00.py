import sys

fork = sys.argv[1]
binpath = fork + "/bin/hexciri-windows-key"

NEW_BODY = '''
# Wider sweep, ported from the v1 shell (root bin/hexciri-hw,
# windows_key): MSDM first, then OA3 efivars, then SMBIOS oem_strings,
# then every ACPI table. Patch 74 shipped MSDM only; a CLX prebuilt
# that auto-licenses Windows (digital entitlement) may keep its key in
# one of the other tables instead -- or in none of them, in which case
# the not-found message below is the correct outcome, not a failure.

extract_key() {
  grep -aoEm1 '[A-Z0-9]{5}(-[A-Z0-9]{5}){4}'
}

scan_file() { # <path> -- strings first, cat fallback; sudo for root-only files
  local path="$1" reader=strings
  hexciri-cmd-present strings || reader=cat
  if [[ -r $path ]]; then
    "$reader" "$path" 2>/dev/null | extract_key
  else
    sudo "$reader" "$path" 2>/dev/null | extract_key
  fi
}

sweep_acpi_tables() {
  local cmd
  if hexciri-cmd-present strings; then
    cmd='for f in /sys/firmware/acpi/tables/*; do [ -f "$f" ] && cat "$f" 2>/dev/null; done | strings'
  else
    cmd='for f in /sys/firmware/acpi/tables/*; do [ -f "$f" ] && cat "$f" 2>/dev/null; done'
  fi
  sudo bash -c "$cmd" 2>/dev/null | extract_key
}

key=""
sources=("$MSDM")
if compgen -G '/sys/firmware/efi/efivars/OA3MSDMvariable-*' >/dev/null 2>&1; then
  for path in /sys/firmware/efi/efivars/OA3MSDMvariable-*; do
    [[ -e $path ]] && sources+=("$path")
  done
fi
sources+=("/sys/class/dmi/id/oem_strings")

for path in "${sources[@]}"; do
  [[ -e $path && -f $path ]] || continue
  key="$(scan_file "$path" || true)"
  [[ -n $key ]] && break
done

if [[ -z $key ]] && compgen -G '/sys/firmware/acpi/tables/*' >/dev/null 2>&1; then
  key="$(sweep_acpi_tables || true)"
fi

if [[ -z $key ]]; then
  echo "No Windows license key found in firmware (checked MSDM/OA3/SMBIOS + all ACPI tables)." >&2
  exit 1
fi

printf '%s\\n' "$key"
'''


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(binpath) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, patch 74 must be applied first" % binpath)

anchor = 'MSDM=${HEXCIRI_MSDM_PATH:-/sys/firmware/acpi/tables/MSDM}'
hits = [i for i, l in enumerate(lines) if anchor in l]
if len(hits) != 1:
    _die('MSDM assignment occurs %d times, refusing to guess' % len(hits))
msdm_idx = hits[0]
tail = "\n".join(lines[msdm_idx + 1:])
# The region being replaced must be the patch-74 MSDM-only body, not
# something else that happens to carry the same assignment line.
for needle in ('if [[ ! -e $MSDM ]]; then', 'read_msdm() {',
               'extract_key() {',
               'No Windows license key found in firmware.',
               'Firmware license table found, but no Windows product key could be extracted.'):
    if needle not in tail:
        _die('replaced region lacks %r: not the patch-74 bin' % needle)
if 'sweep_acpi_tables' in tail or 'oem_strings' in tail:
    _die('replaced region already contains sweep code, refusing to splice twice')

if 'sweep_acpi_tables' in "\n".join(lines):
    print("windows-key wider sweep already present, skipping")
else:
    new_lines = lines[:msdm_idx + 1] + NEW_BODY.splitlines()
    with open(binpath, "w") as f:
        f.write("\n".join(new_lines) + "\n")
    print("patched: hexciri-windows-key widened to MSDM + OA3 + SMBIOS + ACPI tables sweep")

# --- validation: the spliced bin must be exactly the intended shape ---
with open(binpath) as f:
    raw = f.read()
for needle in ('MSDM=${HEXCIRI_MSDM_PATH:-/sys/firmware/acpi/tables/MSDM}',
               'sweep_acpi_tables', 'OA3MSDMvariable-',
               '/sys/class/dmi/id/oem_strings',
               'No Windows license key found in firmware (checked MSDM/OA3/SMBIOS + all ACPI tables).',
               "[A-Z0-9]{5}(-[A-Z0-9]{5}){4}",
               'hexciri-cmd-present strings'):
    if needle not in raw:
        _die('spliced bin lacks %r' % needle)
for gone in ('read_msdm() {', 'if [[ ! -e $MSDM ]]; then',
             'No Windows license key found in firmware.',
             'Firmware license table found, but no Windows product key could be extracted.',
             'OMARCHY_MSDM_PATH'):
    if gone in raw:
        _die('spliced bin still contains patch-74-only text %r' % gone)
if raw.count('sweep_acpi_tables') != 2:
    _die('sweep_acpi_tables occurs %d times, want 2 (definition + call)'
         % raw.count('sweep_acpi_tables'))
print("bin shape verified (sweep present, MSDM-only body gone)")
