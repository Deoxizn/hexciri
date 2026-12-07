import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # IPC invokeAction(): newestLive() instead of toasts.get(0).
    ("shell/plugins/notifications/Service.qml",
     "    function invokeAction(n: int): string {\n"
     "      if (toasts.count === 0) return \"none\"\n"
     "      return service.runDeed(String(toasts.get(0).key), n - 1) ? \"ok\" : \"none\"\n"
     "    }",
     "    function invokeAction(n: int): string {\n"
     "      var key = service.newestLive()\n"
     "      if (!key) return \"none\"\n"
     "      return service.runDeed(key, n - 1) ? \"ok\" : \"none\"\n"
     "    }",
     "Service.qml invokeAction(): act on newestLive(), skip a leaving toast"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("notification-toast-skip patch: %d file edits applied" % len(changed))
