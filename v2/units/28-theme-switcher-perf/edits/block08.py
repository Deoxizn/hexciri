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


edit('shell/services/PluginRegistry.qml',
     '        }\n      }\n\n      if (value && manifest && manifest.__isFirstParty) {\n        var activeClone = activeCloneFor(config, key)\n        if (activeClone) {\n',
     '        }\n      }\n\n      var currentBar = isBarOption ? Util.canonicalWidgetId(String(config.bar.id || "")) : ""\n      if (value && manifest && manifest.__isFirstParty) {\n        var activeClone = activeCloneFor(config, key)\n        if (activeClone) {\n',
     'shell/services/PluginRegistry.qml hunk 1')

edit('shell/services/PluginRegistry.qml',
     '\n      if (isBarOption) {\n        if (value) {\n          config.bar.id = key\n        } else if (Util.canonicalWidgetId(String(config.bar.id || "")) === key) {\n          if (clonedFrom && clonedFrom !== "hexciri.bar") config.bar.id = clonedFrom\n',
     '\n      if (isBarOption) {\n        if (value) {\n          var currentBar = Util.canonicalWidgetId(String(config.bar.id || ""))\n          if (currentBar && currentBar !== key) config.bar.previousId = currentBar\n          config.bar.id = key\n        } else if (Util.canonicalWidgetId(String(config.bar.id || "")) === key) {\n          if (clonedFrom && clonedFrom !== "hexciri.bar") config.bar.id = clonedFrom\n',
     'shell/services/PluginRegistry.qml hunk 2')

print("Group C 28-theme-switcher-perf: %d edits applied" % changed)
