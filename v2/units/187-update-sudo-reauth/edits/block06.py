import sys

fork = sys.argv[1]
mig = fork + "/bin/hexciri-migrate"

with open(mig, encoding="utf-8") as f:
    raw = f.read()

block = """# They change the user's own bar and dock, not those of the theme in use.
if [[ -n $(pending_migrations) ]]; then
  hexciri-shell -q shell setThemeAside true >/dev/null 2>&1 || true
  trap 'hexciri-shell -q shell setThemeAside false >/dev/null 2>&1 || true' EXIT
fi

deferred=0
"""
if "setThemeAside true" in raw:
    print("hexciri-migrate setThemeAside guard already present, skipping")
elif raw.count("deferred=0\n") != 1:
    sys.exit("ERROR: hexciri-migrate deferred anchor occurs %d times, want 1" % raw.count("deferred=0\n"))
else:
    raw = raw.replace("deferred=0\n", block, 1)
    with open(mig, "w", encoding="utf-8") as f:
        f.write(raw)
    print("patched: hexciri-migrate sets theme layout aside for its own changes")
