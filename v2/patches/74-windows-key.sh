#!/usr/bin/env bash
# Hexciri fork patch 74: Windows product key from firmware (Devi 2026-11-27).
# 2026-12-05: patches 75 (wider sweep), 76 (row to Setup) and 78 (Setup row
# icon U+F0372) folded in; 75/76/78 deleted. The bin ships the wide sweep
# directly (the MSDM-only body never survives to the installed tree) and
# the row is placed in Setup with its icon in the first place.
# Forward-port of upstream bin/omarchy-windows-key at the pin
# (94a8c3c3321129fae87a329947711355897e69fd): prints the OEM Windows
# product key from /sys/firmware/acpi/tables/MSDM, sudo fallback when the
# table is unreadable, `strings` then `cat` extraction, regex
# [A-Z0-9]{5}(-[A-Z0-9]{5}){4}, exits 1 with "No Windows license key
# found in firmware." when the table is absent. Upstream has NO menu row
# calling it (verified: zero callers at the pin) -- Hexciri gets one
# where upstream never had it.
#
# Fork adaptations:
# - The bin ships via install.sh's bin copy loop, renamed omarchy- ->
#   hexciri- by the loop itself (bin/hexciri-windows-key). The loop only
#   copies what is_allowed_bin() admits, and the live allowlist has no
#   windows-key entry, so this patch carries a companion edit to
#   v2/install.sh (bare `windows-key`, staged alongside) and DIES unless
#   that entry is present (patch 52/56 guard pattern). The entry is
#   deliberately the bare name, NOT `windows-*`: a glob would also admit
#   windows-vm, the Docker/KVM VM manager that is explicitly out (see
#   the allowlist comment). The patch also dies if a `windows-*` glob
#   ever appears in is_allowed_bin.
# - Env override: upstream OMARCHY_MSDM_PATH. The fork rename rule says
#   rename, and install.sh's rewrite_contents already does it: its
#   OMARCHY_ -> HEXCIRI_ byte rule turns the variable into
#   HEXCIRI_MSDM_PATH when the fork is built, and `omarchy-cmd-present`
#   into `hexciri-cmd-present` via the omarchy- rule. This patch does NOT
#   re-rename the bin by hand; it verifies the rename actually landed
#   (HEXCIRI_MSDM_PATH present, OMARCHY_MSDM_PATH and omarchy-cmd-present
#   gone) and dies loudly if a future pin changes the upstream text so
#   the rename no longer applies. The `# omarchy:summary=` /
#   `# omarchy:requires-sudo=true` metadata lines legitimately remain:
#   the `omarchy:` prefix is a deliberate non-rename in rewrite_contents.
# - Menu row: Setup > "Windows product key", placed directly as the LAST
#   setup.* row (the end of the Setup block), with the Windows VM entry's
#   icon U+F0372 written from the codepoint (patch 78's method; measured
#   from the live upstream menu 2026-11-27, never retyped). The System
#   placement patch 74 originally shipped was never the desired end state
#   (Devi: move it to Setup), so no System row is ever written. A
#   pre-fold tree that still has system.windows-key gets it moved here
#   with the icon. No aliases (upstream menu rule: aliases are for
#   established alternate names only). Action runs the bin in a floating
#   terminal with the presentation wrapper, so the key stays on screen
#   to read/copy (hexciri-show-done holds it) instead of flashing past.
#
# Devi context (2026-11-27): his desktop is a CLX prebuilt; key
# retrieval did NOT work when he tried it on his earlier
# stellarchy/noctarchy setups, yet Windows installs auto-license Home
# with no prompt. A live "No Windows license key found in firmware." on
# his desktop is therefore a plausible CORRECT outcome, not proof the
# port is broken -- the auto-activation is likely a Microsoft digital
# entitlement (hardware hash) with no key embedded in an MSDM table, or
# the table is unreadable on his box. Do not treat a live not-found as a
# patch failure, and do not add extra retrieval methods beyond the
# upstream MSDM logic without flagging them as new scope first. (Note:
# the v1 shell's root bin/hexciri-hw already has a wider windows_key
# sweep -- MSDM + OA3 efivars + SMBIOS oem_strings + all ACPI tables --
# but that is v1-shell scope, NOT ported here; flag it as a possible
# follow-up, do not build it in this patch.)
#
# Standalone: bash v2/patches/74-windows-key.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "74-windows-key.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "74-windows-key.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 0. Guard: install.sh must allowlist the bare name windows-key ---
# The bin only ships if is_allowed_bin() admits it; without the entry the
# copy loop silently skips upstream omarchy-windows-key and the menu row
# below would call a missing command. Scoped to the function body so a
# stray comment mention cannot fake a pass (patch 52/56 pattern, stricter).
_INSTALL_SH="$HEXCIRI_REPO_ROOT/v2/install.sh"
[ -f "$_INSTALL_SH" ] || die "v2/install.sh not found under HEXCIRI_REPO_ROOT ($HEXCIRI_REPO_ROOT), cannot verify the bin allowlist"
_ALLOW_BODY="$(awk '/^is_allowed_bin\(\)/,/^}/' "$_INSTALL_SH")"
[ -n "$_ALLOW_BODY" ] || die "is_allowed_bin() not found in v2/install.sh, cannot verify the bin allowlist"
case "$_ALLOW_BODY" in
  *'windows-key'*) ;;
  *) die "v2/install.sh does not list windows-key in the bin allowlist (is_allowed_bin), add the bare name before this patch can apply (upstream bin/omarchy-windows-key would otherwise never ship)" ;;
esac
# A glob in the case list would read `windows-* |` (or `windows-*)` as
# the last entry); the explanatory comment below the list says
# "windows-* glob" with no such suffix, so it cannot fake a hit.
if printf '%s' "$_ALLOW_BODY" | grep -qE 'windows-\*( \||\))'; then  die "v2/install.sh lists a windows-* glob in the bin allowlist, which would also admit windows-vm (Docker/KVM VM manager, explicitly out); the entry must be the bare name windows-key only"
fi

# --- 1. The shipped bin must be the renamed upstream one ---
# Patches run after copy_subsets + rename_files + rewrite_contents, so
# FORK_OUT/bin/hexciri-windows-key must already exist here with the
# rename applied. A missing bin, or one that still carries upstream
# names, dies loudly -- never a menu row pointing at nothing.
_BIN="$FORK_OUT/bin/hexciri-windows-key"
[ -f "$_BIN" ] || die "FORK_OUT/bin/hexciri-windows-key is missing: the bin copy loop did not ship it (is_allowed_bin guard passed but the upstream file is gone at this pin?)"
[ -x "$_BIN" ] || die "FORK_OUT/bin/hexciri-windows-key is not executable"
grep -qF 'HEXCIRI_MSDM_PATH' "$_BIN" || die "hexciri-windows-key does not read HEXCIRI_MSDM_PATH: the OMARCHY_ -> HEXCIRI_ rename did not land (upstream var name changed at this pin?)"
grep -qF 'OMARCHY_MSDM_PATH' "$_BIN" && die "hexciri-windows-key still reads OMARCHY_MSDM_PATH: the rename did not apply"
grep -qF 'hexciri-cmd-present' "$_BIN" || die "hexciri-windows-key does not call hexciri-cmd-present: the omarchy- rename did not land"
grep -qF 'omarchy-cmd-present' "$_BIN" && die "hexciri-windows-key still calls omarchy-cmd-present: the rename did not apply"
grep -qF "[A-Z0-9]{5}(-[A-Z0-9]{5}){4}" "$_BIN" || die "hexciri-windows-key lost the upstream key regex"
# The two not-found messages exist only in the MSDM-only bin; the swept bin
# (this patch's own output, or a re-run after the fold) carries the single
# combined message instead. Accept either shape.
if grep -qF 'sweep_acpi_tables' "$_BIN"; then
  grep -qF 'No Windows license key found in firmware (checked MSDM/OA3/SMBIOS + all ACPI tables).' "$_BIN" || die "hexciri-windows-key lost the swept not-found message"
else
  grep -qF 'No Windows license key found in firmware.' "$_BIN" || die "hexciri-windows-key lost the upstream table-absent message"
  grep -qF 'Firmware license table found, but no Windows product key could be extracted.' "$_BIN" || die "hexciri-windows-key lost the upstream no-key message"
fi
grep -qF '/sys/firmware/acpi/tables/MSDM' "$_BIN" || die "hexciri-windows-key lost the upstream MSDM default path"

# --- 1b. Wider sweep (folded from patch 75): replace the MSDM-only body ---
# with the v1 shell's wider sweep (MSDM + OA3 + SMBIOS + all ACPI tables).
# Runs here, right after the section-1 guards verified the MSDM-only bin,
# so the MSDM-only body never survives to the installed tree.
if grep -qF 'sweep_acpi_tables' "$_BIN"; then
  info "windows-key wider sweep already present, skipping bin edit"
else
  grep -qF 'if [[ ! -e $MSDM ]]; then' "$_BIN" || die "hexciri-windows-key has no MSDM-only early exit and no sweep: not the patch-74 bin (upstream text changed?)"
  grep -qF 'read_msdm() {' "$_BIN" || die "hexciri-windows-key has no read_msdm helper: not the patch-74 bin"

# --- 1. Replace the MSDM-only body with the wider sweep ---
# The python block prints one "patched: ..." line (or an "already
# present, skipping" line); output goes through a temp file, not
# straight to $_patch_log, so a trailing info line cannot clobber it
# (patch 50's pattern). The splice keeps the shebang, the omarchy:
# metadata lines, `set -euo pipefail`, and the MSDM assignment, and
# replaces everything after the MSDM line with the v1 sweep body.
step "Widening hexciri-windows-key sweep (MSDM + OA3 + SMBIOS + ACPI tables)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 75 bin edit failed"; }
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
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"
fi

# --- 2. The spliced bin must still parse ---
bash -n "$_BIN" || die "hexciri-windows-key fails bash -n after the splice"

printf 'windows-key sweep patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 75: hexciri-windows-key widened to MSDM + OA3 + SMBIOS + all-ACPI-tables sweep (v1 hexciri-hw port)"

# --- 2. Menu row: Setup > Windows product key, last setup.* row ---
# The python block prints one "patched: ..." line (or an "already present,
# skipping" line); output goes through a temp file, not straight to
# $_patch_log, so a trailing info line cannot clobber it (patch 50's
# pattern). Icon U+F0372 from the codepoint (patch 78).
step "Adding Setup > Windows product key menu row"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 74 menu edit failed"; }
import json
import re
import sys

fork = sys.argv[1]
menu = fork + "/default/hexciri/hexciri-menu.jsonc"

# Measured 2026-11-27 from the live upstream menu (omacom/omarchy
# quattro, install.windows row): one char, U+F0372. Written from the
# codepoint, never retyped as a literal (patch 78's method).
ICON = chr(0xF0372)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


OLD_KEY = "system.windows-key"
NEW_KEY = "setup.windows-key"
NEW_ROW = ('  "setup.windows-key": {"icon":"' + ICON + '","label":"Windows product key",'
           '"action":"hexciri-launch-floating-terminal-with-presentation hexciri-windows-key"},')
TARGET_ACTION = "hexciri-launch-floating-terminal-with-presentation hexciri-windows-key"

try:
    with open(menu) as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output, patch 02 must be applied first" % menu)


def key_indices(key):
    """All indices of lines carrying dotted key `key`."""
    return [i for i, l in enumerate(lines) if ('"%s":' % key) in l]


old_hits = key_indices(OLD_KEY)
new_hits = key_indices(NEW_KEY)
if len(old_hits) > 1:
    _die('menu key "%s" occurs %d times, refusing to guess' % (OLD_KEY, len(old_hits)))
if len(new_hits) > 1:
    _die('menu key "%s" occurs %d times, refusing to guess' % (NEW_KEY, len(new_hits)))
if old_hits and new_hits:
    _die('both "%s" and "%s" exist: the move already happened halfway, refusing to guess'
         % (OLD_KEY, NEW_KEY))

if new_hits:
    # Row already in Setup (this patch ran before, or the old 74+76+78
    # chain did): only the icon may still need setting.
    tgt_line = lines[new_hits[0]]
    if '"label":"Windows product key"' not in tgt_line and '"label": "Windows product key"' not in tgt_line:
        _die('target row is not the Windows product key row: %r' % tgt_line)
    if TARGET_ACTION not in tgt_line:
        _die('target row action changed: %r' % tgt_line)
    tm = re.search(r'"icon"\s*:\s*"([^"]*)"', tgt_line)
    if not tm:
        _die('target row has no icon field to set: %r' % tgt_line)
    if tm.group(1) == ICON:
        print("menu: Windows product key row already in Setup with icon, skipping")
    elif tm.group(1) != "":
        _die('target row already has a different non-empty icon %r, refusing to overwrite' % tm.group(1))
    else:
        lines[new_hits[0]] = tgt_line[:tm.start(1)] + ICON + tgt_line[tm.end(1):]
        with open(menu, "w") as f:
            f.write("\n".join(lines) + "\n")
        print("patched: Windows product key row icon set to U+F0372")
elif old_hits:
    # Pre-fold tree: old 74 placed the row in System and 76 never moved
    # it. Move it to Setup, with the icon, in one step.
    old_line = lines[old_hits[0]]
    if '"label":"Windows product key"' not in old_line and '"label": "Windows product key"' not in old_line:
        _die('old row is not the Windows product key row: %r' % old_line)
    if TARGET_ACTION not in old_line:
        _die('old row action changed: %r' % old_line)
    setup_hits = [i for i, l in enumerate(lines)
                  if re.search(r'"setup\.[^"]*":', l)]
    if not setup_hits:
        _die('no "setup." rows in the menu: cannot place the moved row')
    last_setup = setup_hits[-1]
    del lines[old_hits[0]]
    if old_hits[0] < last_setup:
        last_setup -= 1
    lines[last_setup + 1:last_setup + 1] = [NEW_ROW]
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Windows product key row moved from System to Setup with icon")
else:
    # Fresh tree: place the row directly in Setup, last setup.* row.
    setup_hits = [i for i, l in enumerate(lines)
                  if re.search(r'"setup\.[^"]*":', l)]
    if not setup_hits:
        _die('no "setup." rows in the menu: cannot place the row')
    last_setup = setup_hits[-1]
    lines[last_setup + 1:last_setup + 1] = [NEW_ROW]
    with open(menu, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("patched: Setup > Windows product key row added (U+F0372 icon)")

# --- validation: the jsonc must still parse exactly like the shell parses
# it (patch 02's check). One bad row empties the whole Super+Alt+Space menu.
with open(menu) as f:
    raw = f.read()
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', raw, flags=re.M)
stripped = re.sub(r',(\s*[\}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
for r in ("apps", "appearance", "trigger", "setup", "install", "remove",
          "update", "learn", "system"):
    if r not in parsed:
        _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)
if OLD_KEY in parsed:
    _die("menu jsonc still contains row %s after the move" % OLD_KEY)
if raw.count('"%s":' % OLD_KEY) != 0:
    _die('menu key "%s" still occurs %d times in the file'
         % (OLD_KEY, raw.count('"%s":' % OLD_KEY)))
row = parsed.get(NEW_KEY)
if row is None:
    _die("menu jsonc missing row %s" % NEW_KEY)
if row.get("label") != "Windows product key":
    _die("row label is %r, want 'Windows product key'" % row.get("label"))
if row.get("action") != TARGET_ACTION:
    _die("row action is %r, want %r" % (row.get("action"), TARGET_ACTION))
if row.get("icon") != ICON:
    _die("row icon is %r, want U+F0372" % row.get("icon"))
if raw.count('"%s":' % NEW_KEY) != 1:
    _die('menu key "%s" occurs %d times in the file'
         % (NEW_KEY, raw.count('"%s":' % NEW_KEY)))
# The row must be the LAST setup.* row, and the System neighbours must be
# adjacent (the old row sat between system.lock and system.suspend).
lines = raw.splitlines()
setup_idx = [i for i, l in enumerate(lines) if re.search(r'"setup\.[^"]*":', l)]
new_idx = [i for i, l in enumerate(lines) if ('"%s":' % NEW_KEY) in l]
if new_idx != [setup_idx[-1]]:
    _die("row is not the last setup.* row (setup rows end at line %d, "
         "row at line %d)" % (setup_idx[-1], new_idx[0] if new_idx else -1))
lock = [i for i, l in enumerate(lines) if '"system.lock":' in l]
susp = [i for i, l in enumerate(lines) if '"system.suspend":' in l]
if len(lock) != 1 or len(susp) != 1:
    _die("neighbour rows system.lock / system.suspend not found exactly once")
if susp[0] != lock[0] + 1:
    _die("system.suspend is not directly after system.lock "
         "(lock=%d suspend=%d)" % (lock[0], susp[0]))
print("menu jsonc parses (%d entries, 9 root entries, setup.windows-key last in Setup, icon U+F0372)"
      % len(parsed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'windows-key patch: %d menu row blocks applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 74: Setup > Windows product key row added with U+F0372 icon (bin hexciri-windows-key, MSDM + OA3 + SMBIOS + ACPI sweep; patches 75/76/78 folded in)"
