import sys

path = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot patch theme-install" % path)

FIXED = "s/^(omarchy|hexciri)-//; s/-theme$//"
if FIXED in s:
    print("theme-install prefix strip: already present, skipping")
    sys.exit(0)

# Post-rename form (patches run after rewrite_contents): the rename
# turned upstream s/^omarchy-// into s/^hexciri-//.
RENAMED = "s/^hexciri-//; s/-theme$//"
# Pre-rename form (upstream as shipped), accepted in case ordering changes.
ORIG = "s/^omarchy-//; s/-theme$//"

if s.count(RENAMED) == 1:
    s = s.replace(RENAMED, FIXED, 1)
    print("patched: theme-install now strips omarchy- and hexciri- prefixes")
elif s.count(ORIG) == 1:
    s = s.replace(ORIG, FIXED, 1)
    print("patched: theme-install now strips omarchy- and hexciri- prefixes (pre-rename form)")
else:
    _die("theme-install strip anchor not found exactly once (renamed count %d, original count %d): expected the THEME_NAME sed" % (s.count(RENAMED), s.count(ORIG)))

if s.count(FIXED) != 1:
    _die("theme-install patched strip occurs %d times after the edit, want exactly 1" % s.count(FIXED))

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
