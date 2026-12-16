import sys

root = sys.argv[1]
changed = 0


def edit(old, new, label):
    global changed
    fp = root + "/shell/plugins/notifications/Service.qml"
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


# Upstream #23215: a failed FileView save stays pending. Retry after the view
# reloads instead of caching the failed text and skipping the identical write.
edit("""  property var unsaved: ({})
""",
     """  property var unsaved: ({})
  property var storeReloads: ({})
""",
     "notifications: track store reload state")

edit("""  function flushStore() {
    if (unsaved.live && liveLoaded) {
      delete unsaved.live
      liveFile.setText(Store.serialise(liveEntries))
    }
    if (unsaved.history && historyLoaded) {
      delete unsaved.history
      historyFile.setText(Store.serialise(historyEntries))
    }
    if (unsaved.quiet && quietLoaded) {
      delete unsaved.quiet
      quietFile.setText(Store.serialiseQuiet({ dnd: doNotDisturb }))
    }
  }
""",
     """  function flushStore(closing) {
    if (unsaved.live && liveLoaded) flushFile("live", liveFile, Store.serialise(liveEntries), closing)
    if (unsaved.history && historyLoaded) flushFile("history", historyFile, Store.serialise(historyEntries), closing)
    if (unsaved.quiet && quietLoaded) flushFile("quiet", quietFile, Store.serialiseQuiet({ dnd: doNotDisturb }), closing)
  }

  function flushFile(file, view, contents, closing) {
    if (storeReloads[file] === "reading") return
    if (storeReloads[file] === "failed") {
      if (closing) return
      // FileView caches even failed writes and skips identical text until reloaded.
      storeReloads[file] = "reading"
      view.reload()
      return
    }
    delete unsaved[file]
    view.setText(contents)
  }

  function storeSaveFailed(file, error) {
    unsaved[file] = true
    storeReloads[file] = "failed"
    console.warn("Could not save notification " + file + " state (FileView error " + error + ")")
  }

  function storeRead(file, load, text) {
    if (storeReloads[file] === "reading") {
      storeResumed(file)
    } else {
      load(text)
    }
  }

  function storeResumed(file) {
    if (!storeReloads[file]) return
    // A newer write can finish in place of a reload. Defer the next write in either case.
    delete storeReloads[file]
    saveSoon(file)
  }
""",
     "notifications: retry a failed store write after reload")

for file, view, load in (("live", "liveFile", "loadLive"), ("history", "historyFile", "loadHistory"), ("quiet", "quietFile", "loadQuiet")):
    edit("""    onLoaded: service.%s(text())
    onLoadFailed: service.%s("")
""" % (load, load),
         """    onLoaded: service.storeRead("%s", service.%s, text())
    onLoadFailed: service.storeRead("%s", service.%s, "")
    onSaveFailed: function(error) { service.storeSaveFailed("%s", error) }
    onSaved: service.storeResumed("%s")
""" % (file, load, file, load, file, file),
         "notifications: %s FileView retries saves" % file)

edit("  Component.onDestruction: flushStore()\n",
     "  Component.onDestruction: flushStore(true)\n",
     "notifications: no recovery read on shutdown")

print("notification store retry: %d edits applied" % changed)
