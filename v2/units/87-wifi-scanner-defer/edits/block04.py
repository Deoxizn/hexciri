import sys

root = sys.argv[1]
fp = root + "/default/i18n/en/cli.json"

# The isolated portal browser pauses Tailscale DNS; these two strings say so.
OLD = '  "tailscale.exitNodeRestoreHint": "Turn it back on with Tailscale",\n'
NEW = (OLD
       + '  "tailscale.dnsRestoreFailed": "Couldn\'t restore Tailscale DNS",\n'
       + '  "tailscale.dnsRestoreHint": "Re-enable MagicDNS in Tailscale",\n')

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("portal tailscale DNS strings: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): cli.json tailscale" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: portal Tailscale DNS strings")
print("portal i18n: done")
