import sys

root = sys.argv[1]
changed = []

# Folded from unit 198-printer-cups-uri (2026-12-09, Devi: no new units
# for fixes): this is the same single anchor edit 198 carried, now block03
# of unit 197 so the CUPS URI fix lives in the unit that shipped status.py.
# Unit 198 is deleted; the MANIFEST no longer lists it.
#
# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Fix for unit 197's CUPS URI (found live by OpenCode on Devi's PC
# 2026-12-09): ipptool 2.4.21 rejects the percent-encoded Unix-socket URI
# ipp://%2Frun%2Fcups%2Fcups.sock/ with Bad URI, so status.py can never
# read printer state and the panel service crash-loops. The replacement
# ipp://localhost/ipp/print is the exact URI OpenCode verified live
# (HP LaserJet MFP M234dw, ready, toner 49%). The old comment claimed
# TCP localhost:631 cannot activate an idle cupsd; that no longer
# matters, ipptool simply cannot use the socket URI on this CUPS.
# Anchors are written against the forked text after unit 197: no other
# unit touches status.py.
REPLACEMENTS = [
    ("shell/plugins/panels/printer/status.py",
     "# The Unix socket activates cupsd when it is idle. TCP localhost:631 cannot.\n"
     "CUPS_URI = \"ipp://%2Frun%2Fcups%2Fcups.sock/\"\n",
     "# ipptool 2.4.21 rejects the percent-encoded Unix-socket URI, so use TCP localhost.\n"
     "CUPS_URI = \"ipp://localhost/ipp/print\"\n",
     "status.py: CUPS URI switched from Unix socket to TCP localhost",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp, encoding="utf-8") as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("printer-cups-uri patch: %d file edits applied" % len(changed))
