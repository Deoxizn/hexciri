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
