import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-update-pkg-prune"

# Upstream #20839: a stray argument must be a usage error, not a prune.
OLD = "set -e\n\n# The cache is the only offline downgrade path, so keep two."
NEW = ("set -e\n\n"
       "if (( $# != 0 )); then\n"
       '  echo "Usage: hexciri-update-pkg-prune" >&2\n'
       "  exit 2\n"
       "fi\n\n"
       "# The cache is the only offline downgrade path, so keep two.")

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("pkg-prune argument guard: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): pkg-prune" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: pkg-prune rejects extra arguments")
print("pkg-prune: done")
