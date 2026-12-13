import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"

# Upstream #23035: the app row passes the untranslated base terms AppSearch
# kept beside the localized name, so a search for the original keyword still
# finds the app on a translated desktop.
OLD = """        provider: "",
        aliases: aliases,
        searchTerms: [],
        when: "",
"""
NEW = """        provider: "",
        aliases: aliases,
        searchTerms: rows[j].baseTerms ? [rows[j].baseTerms] : [],
        when: "",
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("menu app row base terms: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): menu app row base terms" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: menu app rows carry the base search terms")
print("menu base terms: done")
