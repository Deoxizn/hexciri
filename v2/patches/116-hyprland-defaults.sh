#!/usr/bin/env bash
# Hexciri fork patch 116: Hyprland low-latency defaults off (upstream
# #20932, #21178, #21211, 2026-11-30..2026-12-02).
# Upstream:
#   https://github.com/basecamp/omarchy/pull/20932 (a036a69eb, allow_tearing)
#   https://github.com/basecamp/omarchy/pull/21178 (802b88300, VRR)
#   https://github.com/basecamp/omarchy/pull/21211 (a63cb723e, direct scanout)
# Verified against each commit's actual diff (2026-12-04), not the
# list-page summaries. All three touch default/hypr/looknfeel.lua;
# #21178 also touches config/hypr/monitors.lua (VRR comment + example).
#
# What the three commits do, in order:
#   #20932: allow_tearing true -> false (async page flips fail with EINVAL
#     on Intel i915 with fullscreen VRR, freezing fullscreen games).
#   #21178: misc.vrr 2 -> 0 (fullscreen-only VRR blanked some Intel i915
#     eDP and AMD HDMI displays on every fullscreen toggle, and bounced
#     fullscreen video back out of Chrome with atomic DRM EINVAL errors).
#     The monitors.lua comment is rewritten to list 0 as off and the
#     commented example becomes vrr = 2 (opt-in).
#   #21211: removes direct_scanout = 1 (added by #20584 for fullscreen
#     gaming; entering/leaving scanout is a full modeset, a black flash
#     every time a fullscreen window stops being scannable, and on Apple
#     Silicon the display controller rejects the GPU's tiled client
#     buffers outright so fullscreen goes black).
#
# CONFLICT / pin analysis: the fork pin 94a8c3c (2026-11-23) PREDATES
# #20584 (4f5ff1b18, "Enable Hyprland low-latency display options for
# fullscreen gaming"), which is what added allow_tearing = true,
# vrr = 2, and direct_scanout = 1 in the first place. The fork tree
# therefore never had the low-latency settings enabled:
#   - allow_tearing is already false at the pin, but bare (no comment);
#     this patch adds the upstream #20932 "Keep tearing off" comment.
#   - vrr has no line at the pin (Hyprland default is 0 = off); this
#     patch adds the explicit vrr = 0 with the upstream #21178
#     "Keep VRR off" comment, so the setting is documented and pinned.
#   - direct_scanout has no line at the pin; #21211 is a no-op assert
#     here (the patch removes the 3-line block if it ever shows up,
#     e.g. from a future pin bump that lands #20584, and otherwise
#     verifies it stays absent).
# No existing fork patch touches looknfeel.lua or the monitors.lua VRR
# lines (checked 2026-12-04: only patch 27 mentions monitors.lua, in a
# comment about the DP 60Hz loop, no edit). Nothing to rework against.
#
# This patch edits FORK_OUT/default/hypr/looknfeel.lua and
# FORK_OUT/config/hypr/monitors.lua. Edits are written atomically (temp
# file in the same directory + rename, mode preserved), like patch 112
# does for install.sh and patch 115 does for envs.lua. On a tree that
# already matches the upstream post-commit lines it is a no-op. A
# present file whose anchors drifted dies loud, so a real upstream
# drift fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/116-hyprland-defaults.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: headline-ports-work/patch-116/sim.py replays this patch onto a
# FORK_OUT built from the pinned upstream looknfeel.lua and
# monitors.lua (with the fork-shell rename map applied), and checks the
# changed lines match the upstream post-commit (8b52200e) content
# exactly, a second run is a no-op, and a drifted tree dies nonzero.
# No lua/luac on the VM, so byte-identity with the upstream post-commit
# lines is the check (same as patch 115).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "116-hyprland-defaults.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "116-hyprland-defaults.sh: $1" >&2; exit 1; }
CHANGED=0

# --- 1. looknfeel.lua: allow_tearing comment, vrr = 0, no direct_scanout ---
step "Setting Hyprland low-latency defaults off (upstream #20932, #21178, #21211)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 116 looknfeel edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/hypr/looknfeel.lua"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".looknfeel.116.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

edited = False

# --- 1a. allow_tearing (#20932): bare false -> commented false. ---
TEAR_LINE = "    allow_tearing = false,"
TEAR_COMMENT = [
    "    -- Keep tearing off: async page flips fail with EINVAL on Intel i915 with",
    "    -- fullscreen VRR, freezing fullscreen games until you switch workspaces.",
]
TEAR_OLD_LINE = "    allow_tearing = true,"
TEAR_OLD_COMMENT = "    -- Permit tearing for fullscreen windows that opt in; desktop stays tear-free."
if TEAR_LINE in lines and lines.count(TEAR_LINE) == 1:
    i = lines.index(TEAR_LINE)
    if i < 2:
        _die("allow_tearing line is at the top of the file, live file drifted")
    if lines[i - 2:i] == TEAR_COMMENT:
        print("looknfeel: allow_tearing already commented off, skipping")
    elif i >= 1 and lines[i - 1] == TEAR_OLD_COMMENT:
        # A tree that landed #20584's true + comment but not #20932.
        lines[i - 1:i + 1] = TEAR_COMMENT + [TEAR_LINE]
        edited = True
        print("patched: allow_tearing true -> false with Keep-tearing-off comment")
    elif lines[i - 1] != TEAR_COMMENT[-1]:
        # Bare false line (the pinned layout): insert the comment above it.
        lines[i:i] = TEAR_COMMENT
        edited = True
        print("patched: allow_tearing Keep-tearing-off comment added")
    else:
        _die("allow_tearing comment lines are half-present, live file drifted")
elif TEAR_OLD_LINE in lines:
    if lines.count(TEAR_OLD_LINE) != 1:
        _die("allow_tearing = true occurs %d times, want exactly 1" % lines.count(TEAR_OLD_LINE))
    i = lines.index(TEAR_OLD_LINE)
    if i < 1 or lines[i - 1] != TEAR_OLD_COMMENT:
        _die("allow_tearing = true without its #20584 comment, live file drifted")
    lines[i - 1:i + 1] = TEAR_COMMENT + [TEAR_LINE]
    edited = True
    print("patched: allow_tearing true -> false with Keep-tearing-off comment")
else:
    _die("no allow_tearing line found, live file drifted")

# --- 1b. vrr (#21178): explicit vrr = 0 in misc, after initial_workspace_tracking. ---
VRR_LINE = "    vrr = 0,"
VRR_COMMENT = [
    "    -- Keep VRR off: fullscreen VRR blanked some Intel and AMD displays on every",
    "    -- fullscreen toggle and bounced fullscreen video back out.",
]
VRR_ANCHOR = "    initial_workspace_tracking = 0,"
VRR_OLD_LINE = "    vrr = 2,"
VRR_OLD_COMMENT = "    -- Fullscreen-only VRR so the desktop stays free of refresh-rate flicker."
if VRR_LINE in lines:
    if lines.count(VRR_LINE) != 1:
        _die("vrr = 0 occurs %d times, want exactly 1" % lines.count(VRR_LINE))
    i = lines.index(VRR_LINE)
    if i < 3:
        _die("vrr = 0 line is at the top of the file, live file drifted")
    if lines[i - 2:i] == VRR_COMMENT and lines[i - 3] == VRR_ANCHOR:
        print("looknfeel: vrr = 0 already present, skipping")
    else:
        _die("vrr = 0 present but not after initial_workspace_tracking with its comment, live file drifted")
elif VRR_OLD_LINE in lines:
    if lines.count(VRR_OLD_LINE) != 1:
        _die("vrr = 2 occurs %d times, want exactly 1" % lines.count(VRR_OLD_LINE))
    i = lines.index(VRR_OLD_LINE)
    if i < 1 or lines[i - 1] != VRR_OLD_COMMENT:
        _die("vrr = 2 without its #20584 comment, live file drifted")
    lines[i - 1:i + 1] = VRR_COMMENT + [VRR_LINE]
    edited = True
    print("patched: vrr 2 -> 0 with Keep-VRR-off comment")
else:
    hits = [i for i, l in enumerate(lines) if l == VRR_ANCHOR]
    if len(hits) != 1:
        _die('anchor "%s" occurs %d times, want exactly 1' % (VRR_ANCHOR, len(hits)))
    i = hits[0]
    # The line after the anchor must be the session-lock comment (the
    # pinned layout); anything else means the live file drifted.
    if i + 1 >= len(lines) or lines[i + 1] != "    -- Let a fresh shell re-acquire the session lock after the lock client":
        _die("line after the initial_workspace_tracking anchor is not the session-lock comment, live file drifted")
    lines[i + 1:i + 1] = VRR_COMMENT + [VRR_LINE]
    edited = True
    print("patched: vrr = 0 with Keep-VRR-off comment added after initial_workspace_tracking")

# --- 1c. direct_scanout (#21211): the 3-line block must be gone. ---
SCAN_LINE = "    direct_scanout = 1,"
SCAN_COMMENT = [
    "    -- Scan out all fullscreen windows directly; 2 (auto) misses games that",
    "    -- don't set Wayland's game content-type hint.",
]
if SCAN_LINE in lines:
    if lines.count(SCAN_LINE) != 1:
        _die("direct_scanout = 1 occurs %d times, want exactly 1" % lines.count(SCAN_LINE))
    i = lines.index(SCAN_LINE)
    if i < 2 or lines[i - 2:i] != SCAN_COMMENT:
        _die("direct_scanout = 1 without its #20584 comment, live file drifted")
    del lines[i - 2:i + 1]
    edited = True
    print("patched: direct_scanout block removed")
else:
    print("looknfeel: direct_scanout already absent, skipping")

if edited:
    _atomic_write(target, "\n".join(lines) + "\n")

# --- validation: post-commit lines exactly once, scanout gone. ---
with open(target, encoding="utf-8") as f:
    raw = f.read()
checks = [
    (TEAR_LINE, 1),
    (TEAR_COMMENT[0], 1),
    (TEAR_COMMENT[1], 1),
    (VRR_LINE, 1),
    (VRR_COMMENT[0], 1),
    (VRR_COMMENT[1], 1),
    (VRR_ANCHOR, 1),
    (SCAN_LINE, 0),
    (SCAN_COMMENT[0], 0),
]
for text, want in checks:
    got = raw.count(text)
    if got != want:
        _die("looknfeel validation: %r occurs %d times, want %d" % (text, got, want))
print("looknfeel validates (%d lines)" % len(raw.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. monitors.lua: VRR comment + opt-in example (#21178) ---
step "Updating the VRR comment in monitors.lua (upstream #21178)"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 116 monitors edit failed"; }
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/config/hypr/monitors.lua"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".monitors.116.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


OLD_COMMENT = "-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only)."
OLD_EXAMPLE = "-- hl.config({ misc = { vrr = 0 } })"
NEW_COMMENT = "-- Variable refresh rate (0 = off, 1 = always, 2 = fullscreen only, 3 = fullscreen games/video)."
NEW_EXAMPLE = "-- hl.config({ misc = { vrr = 2 } })"
# Pre-#20584 pin text has no "3 = ..." and the example at 0; the #20584
# text is the same two lines with "Omarchy defaults to 2 = fullscreen
# only" in the comment. Accept either as the unpatched state.
MID_COMMENT = "-- Variable refresh rate (Omarchy defaults to 2 = fullscreen only; 0 = off, 1 = always, 3 = fullscreen games/video)."

try:
    with open(target, encoding="utf-8") as f:
        lines = f.read().splitlines()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

if NEW_COMMENT in lines and NEW_EXAMPLE in lines:
    if lines.count(NEW_COMMENT) != 1 or lines.count(NEW_EXAMPLE) != 1:
        _die("post-commit VRR lines occur more than once, live file drifted")
    print("monitors: VRR comment already current, skipping")
    sys.exit(0)

if OLD_COMMENT in lines and OLD_EXAMPLE in lines:
    if lines.count(OLD_COMMENT) != 1 or lines.count(OLD_EXAMPLE) != 1:
        _die("pinned VRR lines occur more than once, want exactly 1 each")
    i = lines.index(OLD_COMMENT)
    if i + 1 >= len(lines) or lines[i + 1] != OLD_EXAMPLE:
        _die("VRR example does not follow the VRR comment, live file drifted")
    lines[i:i + 2] = [NEW_COMMENT, NEW_EXAMPLE]
    print("patched: monitors VRR comment + example updated")
elif MID_COMMENT in lines and OLD_EXAMPLE in lines:
    if lines.count(MID_COMMENT) != 1 or lines.count(OLD_EXAMPLE) != 1:
        _die("#20584 VRR lines occur more than once, want exactly 1 each")
    i = lines.index(MID_COMMENT)
    if i + 1 >= len(lines) or lines[i + 1] != OLD_EXAMPLE:
        _die("VRR example does not follow the VRR comment, live file drifted")
    lines[i:i + 2] = [NEW_COMMENT, NEW_EXAMPLE]
    print("patched: monitors VRR comment + example updated")
else:
    _die("no recognized VRR comment + example pair in monitors.lua, live file drifted")

_atomic_write(target, "\n".join(lines) + "\n")

with open(target, encoding="utf-8") as f:
    raw = f.read()
if raw.count(NEW_COMMENT) != 1 or raw.count(NEW_EXAMPLE) != 1:
    _die("monitors validation: post-commit VRR lines do not occur exactly once each")
if OLD_COMMENT in raw or MID_COMMENT in raw:
    _die("monitors validation: old VRR comment still present")
print("monitors validates (%d lines)" % len(raw.splitlines()))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

printf 'hyprland-defaults patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 116: Hyprland low-latency defaults off (allow_tearing false, vrr 0, no direct scanout; upstream #20932, #21178, #21211)"
