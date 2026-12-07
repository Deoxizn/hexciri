import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


# The provider list, verbatim from upstream PR #21333's shell.qml.
ANSWER_PROVIDER_ENTRIES = r"""  // The menu's and dock's answer providers: enabled plugins with an
  // "answers" entry point, as detached { id, url } pairs in id order.
  // Menu plugins, clones included, and the dock read this instead of
  // the registry (nyxiri-menu README, "Instant answers").
  function answerProviderEntries() {
    var plugins = shell.pluginRegistry.installedPlugins || ({})
    var ids = Object.keys(plugins).sort()
    var out = []
    for (var i = 0; i < ids.length; i++) {
      var manifest = plugins[ids[i]]
      if (!manifest || !manifest.entryPoints || !manifest.entryPoints.answers) continue
      if (!shell.pluginRegistry.isEnabled(ids[i])) continue
      var url = shell.pluginRegistry.entryPointUrl(manifest, "answers")
      if (url) out.push({ id: String(ids[i]), url: String(url) })
    }
    return out
  }

"""

REPLACEMENTS = [
    # shell.qml: the provider list, after publicBarWidgetSnapshot.
    ("shell/shell.qml",
     "    return snapshot\n"
     "  }\n"
     "\n"
     "  function manifestHasKind(manifest, kind) {\n",
     "    return snapshot\n"
     "  }\n"
     "\n"
     + ANSWER_PROVIDER_ENTRIES +
     "  function manifestHasKind(manifest, kind) {\n",
     "shell.qml answerProviderEntries()"),
    # shell.qml: hand the list to menu plugins and to the dock. The dock
    # manifest is kind "service", so the gate names its id outright.
    ("shell/shell.qml",
     "      appLibrary: shell.manifestHasKind(manifest, \"menu\")\n"
     "        ? shell.pluginAppLibraryFor(cacheKey, key) : null,\n",
     "      appLibrary: shell.manifestHasKind(manifest, \"menu\")\n"
     "        ? shell.pluginAppLibraryFor(cacheKey, key) : null,\n"
     "      _answerProviderEntries: shell.manifestHasKind(manifest, \"menu\") || key === \"hexciri.dock\"\n"
     "        ? function() { return shell.answerProviderEntries() } : null,\n",
     "shell.qml _answerProviderEntries gate (menu + dock)"),
    # PluginShellApi.qml: the backing property.
    ("shell/services/PluginShellApi.qml",
     "  property var _mutateBarConfig: null\n",
     "  property var _mutateBarConfig: null\n"
     "  property var _answerProviderEntries: null\n",
     "PluginShellApi _answerProviderEntries property"),
    # PluginShellApi.qml: the accessor, before serviceFor.
    ("shell/services/PluginShellApi.qml",
     "  function serviceFor(id) {\n",
     "  // Menu and dock plugins only: the enabled answer providers as { id, url } pairs.\n"
     "  function answerProviderEntries() {\n"
     "    return _answerProviderEntries ? _answerProviderEntries() : []\n"
     "  }\n"
     "\n"
     "  function serviceFor(id) {\n",
     "PluginShellApi answerProviderEntries()"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        if s.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (rel, s.count(new), label))
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("shell answer-provider patch: %d file edits applied" % len(changed))
