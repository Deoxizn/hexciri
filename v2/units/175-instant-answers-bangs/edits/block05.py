import os
import stat
import sys
import tempfile

# Upstream #22733 (2026-12-11): expose enabled plugins' menu files to menu
# plugins. Same shape as unit 175's answer provider list, which already owns
# this API surface. No new unit.
root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".menu-sources.175.", suffix=".tmp")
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


MENU_ENTRY_SOURCES = r"""  // Menu rows from plugins: enabled plugins with a "menuEntries" entry point
  // (a JSONC file), as detached { id, path, dir } in id order. Menu plugins,
  // clones included, read this instead of the registry.
  function menuEntrySources() {
    var plugins = shell.pluginRegistry.installedPlugins || ({})
    var ids = Object.keys(plugins).sort()
    var out = []
    for (var i = 0; i < ids.length; i++) {
      var manifest = plugins[ids[i]]
      if (!manifest || !manifest.entryPoints || !manifest.entryPoints.menuEntries) continue
      if (!shell.pluginRegistry.isEnabled(ids[i])) continue
      var url = String(shell.pluginRegistry.entryPointUrl(manifest, "menuEntries") || "")
      if (!url) continue
      out.push({ id: String(ids[i]), path: decodeURIComponent(url.replace(/^file:\/\//, "")), dir: String(manifest.__sourceDir || "").replace(/\/$/, "") })
    }
    return out
  }

"""

REPLACEMENTS = [
    ("shell/shell.qml",
     "  function manifestHasKind(manifest, kind) {\n",
     MENU_ENTRY_SOURCES + "  function manifestHasKind(manifest, kind) {\n",
     "shell.qml menuEntrySources()"),
    ("shell/shell.qml",
     "      _answerProviderEntries: shell.manifestHasKind(manifest, \"menu\") || key === \"hexciri.dock\"\n"
     "        ? function() { return shell.answerProviderEntries() } : null,\n",
     "      _answerProviderEntries: shell.manifestHasKind(manifest, \"menu\") || key === \"hexciri.dock\"\n"
     "        ? function() { return shell.answerProviderEntries() } : null,\n"
     "      _menuEntrySources: shell.manifestHasKind(manifest, \"menu\")\n"
     "        ? function() { return shell.menuEntrySources() } : null,\n",
     "shell.qml _menuEntrySources gate"),
    ("shell/services/PluginShellApi.qml",
     "  property var _answerProviderEntries: null\n",
     "  property var _answerProviderEntries: null\n"
     "  property var _menuEntrySources: null\n",
     "PluginShellApi _menuEntrySources property"),
    ("shell/services/PluginShellApi.qml",
     "  function serviceFor(id) {\n",
     "  // Menu plugins only: the enabled plugins' menu files as { id, path, dir }.\n"
     "  function menuEntrySources() {\n"
     "    return _menuEntrySources ? _menuEntrySources() : []\n"
     "  }\n"
     "\n"
     "  function serviceFor(id) {\n",
     "PluginShellApi menuEntrySources()"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp, encoding="utf-8") as f:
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
    _atomic_write(fp, s.replace(old, new, 1))
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("menu entry sources patch: %d file edits applied" % len(changed))
