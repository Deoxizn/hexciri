import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"

# Upstream #23409: AppSearch now builds a display label that tells two apps of
# the same name apart; the app row must show it instead of the raw entry name.
OLD = """        appId: appId,
        label: root.appLibrary.entryName(entry),
"""
NEW = """        appId: appId,
        label: rows[j].label,
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("menu app row label: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): app row label" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: menu app rows show the disambiguated label")
print("menu duplicate labels: done")
