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


edit('shell/shell.qml',
     '''  property bool pluginReloading: false
  property bool pluginReloadPending: false
  property bool localPluginNeedsReload: false

  Timer {
''',
     '''  property bool pluginReloading: false
  property bool pluginReloadPending: false
  property bool localPluginNeedsReload: false
  property bool sessionLocked: false
  onSessionLockedChanged: Commons.OsdState.setSessionLocked(sessionLocked)
  property string _sessionLockPublisherId: ""

  Timer {
''',
     'shell.qml: tracked sessionLocked property')

edit('shell/shell.qml',
     '''  function publicIdleConfigFor(manifest) {
    var metadata = manifest && Util.isPlainObject(manifest.omarchy) ? manifest.omarchy : null
    if (!metadata || String(metadata.clonedFrom || "") !== "hexciri.idle") return ({})
    var idle = shell.shellConfig && Util.isPlainObject(shell.shellConfig.idle)
      ? shell.shellConfig.idle : ({})
    return JSON.parse(JSON.stringify(idle))
  }
''',
     '''  // A copy of one shell.json section, for clones of the plugin it configures.
  function publicConfigSectionFor(manifest, sourceId, section) {
    var metadata = manifest && Util.isPlainObject(manifest.omarchy) ? manifest.omarchy : null
    if (!metadata || String(metadata.clonedFrom || "") !== sourceId) return ({})
    var config = shell.shellConfig && Util.isPlainObject(shell.shellConfig[section])
      ? shell.shellConfig[section] : ({})
    return JSON.parse(JSON.stringify(config))
  }

  function publicIdleConfigFor(manifest) {
    return shell.publicConfigSectionFor(manifest, "hexciri.idle", "idle")
  }

  function publicMenuConfigFor(manifest) {
    return shell.publicConfigSectionFor(manifest, "hexciri.menu", "menu")
  }
''',
     'shell.qml: publicConfigSectionFor idle/menu')

edit('shell/shell.qml',
     '''      bar: shell.pluginBarStateFor(cacheKey, key),
      barConfig: shell.publicBarConfig(),
      idleConfig: shell.publicIdleConfigFor(manifest),
      _serviceLookup: function(requestedId) {
''',
     '''      bar: shell.pluginBarStateFor(cacheKey, key),
      barConfig: shell.publicBarConfig(),
      idleConfig: shell.publicIdleConfigFor(manifest),
      menuConfig: shell.publicMenuConfigFor(manifest),
      _serviceLookup: function(requestedId) {
''',
     'shell.qml: pass menuConfig to scoped plugin shells')

edit('shell/shell.qml',
     '''    })
    if (!api) return null

    var next = ({})
    for (var id in _pluginShellApis) next[id] = _pluginShellApis[id]
''',
     '''    })
    if (!api) return null
    if (barCapabilities)
      api.sessionLocked = Qt.binding(function() { return shell.sessionLocked })

    var next = ({})
    for (var id in _pluginShellApis) next[id] = _pluginShellApis[id]
''',
     'shell.qml: bind sessionLocked into bar-capable plugin APIs')

edit('shell/shell.qml',
     '''      shellApi.barConfig = shell.publicBarConfig()
      shellApi.idleConfig = shell.publicIdleConfigFor(shellManifest)
    }
''',
     '''      shellApi.barConfig = shell.publicBarConfig()
      shellApi.idleConfig = shell.publicIdleConfigFor(shellManifest)
      shellApi.menuConfig = shell.publicMenuConfigFor(shellManifest)
    }
''',
     'shell.qml: refresh menuConfig on plugin config changes')

edit('shell/shell.qml',
     '''      if (authenticationService) {
        // Never publish lock/polkit through ShellRoot._services. The private JS
        // import retains their lifetime without adding a traversable property
        // or QObject parent back to the host shell.
        AuthServiceStore.put(key, inst)
''',
     '''      if (authenticationService) {
        var lockMetadata = manifest && Util.isPlainObject(manifest.omarchy) ? manifest.omarchy : null
        var isLock = key === "hexciri.lock" || (!!lockMetadata && String(lockMetadata.clonedFrom || "") === "hexciri.lock")
        if (isLock) {
          var publishLock = function(locked) {
            if (shell.pluginRegistry.resolveEnabledId("hexciri.lock") === key) {
              shell._sessionLockPublisherId = key
              shell.sessionLocked = !!locked
            }
          }
          if ("publishSessionLocked" in inst) inst.publishSessionLocked = publishLock
          else {
            var syncLegacy = function() { publishLock(!!inst.locked || !!inst.strandedLock) }
            if (inst.lockedChanged && typeof inst.lockedChanged.connect === "function")
              inst.lockedChanged.connect(syncLegacy)
            if (inst.strandedLockChanged && typeof inst.strandedLockChanged.connect === "function")
              inst.strandedLockChanged.connect(syncLegacy)
            syncLegacy()
          }
        }
        // Never publish lock/polkit through ShellRoot._services. The private JS
        // import retains their lifetime without adding a traversable property
        // or QObject parent back to the host shell.
        AuthServiceStore.put(key, inst)
''',
     'shell.qml: lock service publishes sessionLocked')

edit('shell/shell.qml',
     '''      if (stillAuthenticationService && pluginRegistry.isEnabled(authenticationId)
          && shell.isAuthenticationService(authenticationManifest, authenticationId)) continue
      AuthServiceStore.destroy(authenticationId)
    }
  }

  function serviceKeepLoaded(pluginId) {
''',
     '''      if (stillAuthenticationService && pluginRegistry.isEnabled(authenticationId)
          && shell.isAuthenticationService(authenticationManifest, authenticationId)) continue
      AuthServiceStore.destroy(authenticationId)
      if (authenticationId === shell._sessionLockPublisherId) {
        shell._sessionLockPublisherId = ""
        shell.sessionLocked = false
      }
    }
  }

  function serviceKeepLoaded(pluginId) {
''',
     'shell.qml: clear sessionLocked when lock service is destroyed')

print("shell.qml session lock and menu config: %d edits applied" % changed)
