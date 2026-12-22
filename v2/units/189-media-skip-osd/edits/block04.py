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
    print("patched: %s" % label)


edit('shell/plugins/osd/Osd.qml',
     '    try {\n      var p = JSON.parse(payloadJson || "{}")\n      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration))\n    } catch (e) {}\n  }\n\n  function close() { opened = false }\n',
     '    try {\n      var p = JSON.parse(payloadJson || "{}")\n      show(p.icon || "", p.message || "", p.value === undefined ? "" : String(p.value), p.max === undefined ? "100" : String(p.max), p.progressText || "", p.duration === undefined ? "1200" : String(p.duration))\n      return true\n    } catch (e) {\n      return false\n    }\n  }\n\n  function close() { opened = false }\n',
     'shell/plugins/osd/Osd.qml hunk 1')

edit('shell/plugins/osd/Osd.qml',
     '  ShellIpc {\n    target: "osd"\n    function show(payloadJson: string): string {\n      root.open(payloadJson)\n      return "ok"\n    }\n    function close(): string { root.close(); return "ok" }\n    function state(): string { return root.opened ? "open" : "closed" }\n',
     '  ShellIpc {\n    target: "osd"\n    function show(payloadJson: string): string {\n      return root.open(payloadJson) ? "ok" : "invalid payload: " + payloadJson\n    }\n    function close(): string { root.close(); return "ok" }\n    function state(): string { return root.opened ? "open" : "closed" }\n',
     'shell/plugins/osd/Osd.qml hunk 2')

print("OSD payload honesty: %d edits applied" % changed)
