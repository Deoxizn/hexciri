#!/usr/bin/env bash
# Hexciri fork patch 82: shorten Hardware menu labels so they fit without
# clipping (upstream PR #20425, dhh).
#
# What it does (PR behavior, unchanged):
# - "Switch to Hybrid GPU" -> "Switch to dGPU" (description: "Enable hybrid dedicated GPU")
# - "Switch to Integrated GPU" -> "Switch to iGPU" (description: "Use integrated GPU only")
# - "Display Mirroring On" / "Off" -> "Mirror Display On" / "Mirror Display Off"
# - The hybrid-gpu-on/off `when` guards flip from matching "Hybrid" to
#   matching "Integrated": on a fresh hybrid laptop before supergfxctl is
#   installed (no /etc/supergfxd.conf yet) the dGPU is already active, so
#   the menu offers "Switch to iGPU" instead of "Switch to dGPU". The
#   toggle becomes a true two-state dGPU/iGPU switch.
#
# Fork adaptations:
# - Renamed paths and binary names only: default/omarchy/omarchy-menu.jsonc
#   is default/hexciri/hexciri-menu.jsonc in the fork, and the when/action
#   binaries are already hexciri-* by the installer rename map. Labels and
#   descriptions are renamed text, identical to upstream.
# - Ported both halves the PR touches: the jsonc rows and the en i18n
#   catalog (default/i18n/en/menu.json). Other locales keep the old labels
#   until a pin bump brings upstream's translations.
# - No prior patch touches these rows (verified: no patch 00-80 contains
#   the hardware-row strings), so the anchors are the pin + rename text.
#
# Known pre-existing gap, NOT fixed here (per the re-triage brief): the
# fork's hexciri-device-gpu-hybrid only handles Integrated <-> Hybrid and
# errors ("Hybrid GPU not found or in unknown mode", exit 1) on any other
# mode. With the new guards, any non-Integrated mode (Hybrid, Dedicated,
# ...) shows "Switch to iGPU", so in Dedicated mode that row offers a
# switch the toggle cannot perform. That gap predates this patch (the old
# guards showed "Switch to Integrated GPU" for Hybrid and hid the row
# otherwise); fixing the toggle is separate work.
#
# Standalone: bash v2/patches/82-hardware-menu-labels.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "82-hardware-menu-labels.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "82-hardware-menu-labels.sh: $1" >&2; exit 1; }
CHANGED=0

step "Shortening Hardware menu labels (PR #20425)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 82 menu-label edit failed"; }
import json
import re
import sys

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _replace_once(text, old, new, what):
    if new in text:
        print("%s: already present, skipping" % what)
        return text, False
    if text.count(old) != 1:
        _die("anchor for %s occurs %d times, want exactly 1" % (what, text.count(old)))
    return text.replace(old, new, 1), True


# --- 1. default/hexciri/hexciri-menu.jsonc: the four hardware rows ---
menu_rel = "default/hexciri/hexciri-menu.jsonc"
try:
    with open(root + "/" + menu_rel, encoding="utf-8") as f:
        menu = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot shorten the hardware labels" % menu_rel)

# Mirror rows: label only, when/action untouched.
menu, c = _replace_once(
    menu,
    '"trigger.hardware.mirror-display-on": {"icon":"\U000f0379","label":"Display Mirroring On",',
    '"trigger.hardware.mirror-display-on": {"icon":"\U000f0379","label":"Mirror Display On",',
    "menu jsonc mirror-display-on label")
changed.append(c) if c else None
menu, c = _replace_once(
    menu,
    '"trigger.hardware.mirror-display-off": {"icon":"\U000f0379","label":"Display Mirroring Off",',
    '"trigger.hardware.mirror-display-off": {"icon":"\U000f0379","label":"Mirror Display Off",',
    "menu jsonc mirror-display-off label")
changed.append(c) if c else None
# Hybrid rows: label + description + when-condition flip (Hybrid -> Integrated).
menu, c = _replace_once(
    menu,
    '"trigger.hardware.hybrid-gpu-on": {"icon":"\uec19","label":"Switch to Hybrid GPU","when":"hexciri-hw-hybrid-gpu && ! grep -q \'\\"mode\\": \\"Hybrid\\"\' /etc/supergfxd.conf",',
    '"trigger.hardware.hybrid-gpu-on": {"icon":"\uec19","label":"Switch to dGPU","description":"Enable hybrid dedicated GPU","when":"hexciri-hw-hybrid-gpu && grep -q \'\\"mode\\": \\"Integrated\\"\' /etc/supergfxd.conf",',
    "menu jsonc hybrid-gpu-on row")
changed.append(c) if c else None
menu, c = _replace_once(
    menu,
    '"trigger.hardware.hybrid-gpu-off": {"icon":"\uec19","label":"Switch to Integrated GPU","when":"hexciri-hw-hybrid-gpu && grep -q \'\\"mode\\": \\"Hybrid\\"\' /etc/supergfxd.conf",',
    '"trigger.hardware.hybrid-gpu-off": {"icon":"\uec19","label":"Switch to iGPU","description":"Use integrated GPU only","when":"hexciri-hw-hybrid-gpu && ! grep -q \'\\"mode\\": \\"Integrated\\"\' /etc/supergfxd.conf",',
    "menu jsonc hybrid-gpu-off row")
changed.append(c) if c else None

# The fork's menu must still parse exactly like the shell parses it
# (patch 02's check: stripJsonc drops full-line // comments and trailing
# commas, then JSON.parse; ONE bad row empties the whole menu).
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', menu, flags=re.M)
stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:
    _die("menu jsonc does not parse after the label edit, shell would show an empty menu: %s" % e)
for key, label in (("trigger.hardware.mirror-display-on", "Mirror Display On"),
                   ("trigger.hardware.mirror-display-off", "Mirror Display Off"),
                   ("trigger.hardware.hybrid-gpu-on", "Switch to dGPU"),
                   ("trigger.hardware.hybrid-gpu-off", "Switch to iGPU")):
    if parsed.get(key, {}).get("label") != label:
        _die("menu jsonc lost the %s label after the edit" % key)
if parsed["trigger.hardware.hybrid-gpu-on"].get("description") != "Enable hybrid dedicated GPU":
    _die("menu jsonc lost the hybrid-gpu-on description after the edit")
if parsed["trigger.hardware.hybrid-gpu-off"].get("description") != "Use integrated GPU only":
    _die("menu jsonc lost the hybrid-gpu-off description after the edit")
if "Switch to Hybrid GPU" in menu or "Switch to Integrated GPU" in menu:
    _die("old GPU labels survive in the menu jsonc after the edit")
if "Display Mirroring On" in menu or "Display Mirroring Off" in menu:
    _die("old mirroring labels survive in the menu jsonc after the edit")
if '"mode": "Hybrid"' in menu:
    _die("old Hybrid-mode when-condition survives in the menu jsonc after the edit")

if any(changed):
    with open(root + "/" + menu_rel, "w", encoding="utf-8") as f:
        f.write(menu)
    print("patched: hardware labels shortened in %s (PR #20425)" % menu_rel)

# --- 2. default/i18n/en/menu.json: the same four labels ---
i18n_rel = "default/i18n/en/menu.json"
try:
    with open(root + "/" + i18n_rel, encoding="utf-8") as f:
        i18n = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot shorten the i18n hardware labels" % i18n_rel)

i18n_changed = False
for old, new, what in (
    ('  "trigger.hardware.mirror-display-on": {\n    "label": "Display Mirroring On"\n  },',
     '  "trigger.hardware.mirror-display-on": {\n    "label": "Mirror Display On"\n  },',
     "i18n mirror-display-on label"),
    ('  "trigger.hardware.mirror-display-off": {\n    "label": "Display Mirroring Off"\n  },',
     '  "trigger.hardware.mirror-display-off": {\n    "label": "Mirror Display Off"\n  },',
     "i18n mirror-display-off label"),
    ('  "trigger.hardware.hybrid-gpu-on": {\n    "label": "Switch to Hybrid GPU"\n  },',
     '  "trigger.hardware.hybrid-gpu-on": {\n    "label": "Switch to dGPU",\n    "description": "Enable hybrid dedicated GPU"\n  },',
     "i18n hybrid-gpu-on label"),
    ('  "trigger.hardware.hybrid-gpu-off": {\n    "label": "Switch to Integrated GPU"\n  },',
     '  "trigger.hardware.hybrid-gpu-off": {\n    "label": "Switch to iGPU",\n    "description": "Use integrated GPU only"\n  },',
     "i18n hybrid-gpu-off label"),
):
    i18n, c = _replace_once(i18n, old, new, what)
    i18n_changed = i18n_changed or c

try:
    i18n_parsed = json.loads(i18n)
except Exception as e:
    _die("i18n en/menu.json does not parse after the label edit: %s" % e)
for key, label in (("trigger.hardware.mirror-display-on", "Mirror Display On"),
                   ("trigger.hardware.mirror-display-off", "Mirror Display Off"),
                   ("trigger.hardware.hybrid-gpu-on", "Switch to dGPU"),
                   ("trigger.hardware.hybrid-gpu-off", "Switch to iGPU")):
    if i18n_parsed.get(key, {}).get("label") != label:
        _die("i18n en/menu.json lost the %s label after the edit" % key)
if "Switch to Hybrid GPU" in i18n or "Switch to Integrated GPU" in i18n:
    _die("old GPU labels survive in i18n en/menu.json after the edit")
if "Display Mirroring On" in i18n or "Display Mirroring Off" in i18n:
    _die("old mirroring labels survive in i18n en/menu.json after the edit")

if i18n_changed:
    with open(root + "/" + i18n_rel, "w", encoding="utf-8") as f:
        f.write(i18n)
    print("patched: hardware labels shortened in %s (PR #20425)" % i18n_rel)

if not any(changed) and not i18n_changed:
    print("hardware menu labels already present, skipping")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'hardware menu labels patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 82: Hardware menu labels shortened + GPU guard flipped to Integrated (PR #20425)"
