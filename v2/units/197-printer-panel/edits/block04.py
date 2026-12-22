import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('default/i18n/en/shell.json',
     '  "notifications.noneRecent": "No recent notifications",\n  "notifications.redactedBody": "Code hidden",\n  "notifications.redactedSummary": "Verification notification",\n  "notifications.yesterday": "yesterday",\n  "polkit.authenticationNeeded": "Authentication is needed...",\n  "polkit.authorizeRunning": "Authorize running \'%1\'",\n',
     '  "notifications.noneRecent": "No recent notifications",\n  "notifications.redactedBody": "Code hidden",\n  "notifications.redactedSummary": "Verification notification",\n  "notifications.storageCritical": "Storage critically low",\n  "notifications.storageFree": "%1 available on %2",\n  "notifications.storageGiB": "%1 GiB",\n  "notifications.storageLow": "Low storage space",\n  "notifications.storageMiB": "%1 MiB",\n  "notifications.yesterday": "yesterday",\n  "polkit.authenticationNeeded": "Authentication is needed...",\n  "polkit.authorizeRunning": "Authorize running \'%1\'",\n',
     'default/i18n/en/shell.json hunk 1')

print("group D 197-printer-panel: %d edits applied" % changed)
