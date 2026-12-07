import sys

root = sys.argv[1]
rel = "shell/shell.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(root + "/" + rel, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot defer unplaced bar widgets" % rel)

# The PR's prerequisites, verified against the pinned tarball: the
# defaultBarId property and the barEntryConfigured() function.
if "readonly property string defaultBarId:" not in s:
    _die("defaultBarId property missing from shell.qml, cannot apply the deferral guard")
if "function barEntryConfigured(pluginId)" not in s:
    _die("barEntryConfigured() missing from shell.qml, cannot apply the deferral guard")

# --- 1. The deferral block, inserted before patch 58's `var placed` line.
# Upstream position is directly after the meta block; in the fork that is
# the line before patch 58's placed check, so this block runs first and
# patch 58's destroy path never runs for stock-bar-unplaced widgets.
ANCHOR = ("        firstParty: !!manifest.__isFirstParty\n"
          "      }\n"
          "\n"
          "      var placed = shell.pluginRegistry.inBar(pluginId)\n")
NEW_BLOCK = ("        firstParty: !!manifest.__isFirstParty\n"
             "      }\n"
             "\n"
             "      // When the stock bar is active, only compile QML components for\n"
             "      // widgets actually placed in the bar layout. Unplaced widgets still\n"
             "      // register their metadata so settings and the widget picker see them,\n"
             "      // and compile on demand once placed. (Patch 58 already defers\n"
             "      // unplaced widgets via inBar(); this stock-bar-only gate runs first\n"
             "      // so it keeps an already-compiled component instead of destroying\n"
             "      // it, and marks the entry deferred so a later placement reloads it.\n"
             "      // Under a plugin bar the gate is skipped entirely and patch 58's\n"
             "      // behavior is unchanged.)\n"
             "      var needed = shell.activeBarId !== shell.defaultBarId || shell.barEntryConfigured(registryKey)\n"
             "      if (!needed) {\n"
             "        if (existing && existing.url === url && existing.component) {\n"
             "          shell.barWidgetRegistry.register(registryKey, existing.component, meta)\n"
             "        } else {\n"
             "          shell.barWidgetRegistry.register(registryKey, null, meta)\n"
             "          if (!existing || existing.url !== url || !existing.deferred)\n"
             "            shell.setPluginWidgetComponent(registryKey, { url: url, component: null, deferred: true })\n"
             "        }\n"
             "        continue\n"
             "      }\n"
             "\n"
             "      var placed = shell.pluginRegistry.inBar(pluginId)\n")

# --- 2. The two follow-on guards, verbatim from the PR. ---
OLD_INFLIGHT = "      if (existing && existing.url === url && !existing.component) continue\n"
NEW_INFLIGHT = "      if (existing && existing.url === url && !existing.component && !existing.deferred) continue\n"
OLD_REFRESH = "      if (existing && existing.url === url && shell.barWidgetRegistry.has(registryKey)) {\n"
NEW_REFRESH = "      if (existing && existing.url === url && existing.component && shell.barWidgetRegistry.has(registryKey)) {\n"


def _replace_once(text, old, new, what):
    if new in text:
        print("%s: already present, skipping" % what)
        return text, False
    if text.count(old) != 1:
        _die("anchor for %s occurs %d times, want exactly 1" % (what, text.count(old)))
    return text.replace(old, new, 1), True


changed_any = False
s, c = _replace_once(s, ANCHOR, NEW_BLOCK, "shell.qml deferral block (PR #20244)")
changed_any = changed_any or c
s, c = _replace_once(s, OLD_INFLIGHT, NEW_INFLIGHT, "shell.qml in-flight guard respects deferred")
changed_any = changed_any or c
s, c = _replace_once(s, OLD_REFRESH, NEW_REFRESH, "shell.qml metadata-refresh guard needs a component")
changed_any = changed_any or c

# --- validation: block present once, guards present once, braces balanced ---
if s.count("var needed = shell.activeBarId !== shell.defaultBarId || shell.barEntryConfigured(registryKey)") != 1:
    _die("deferral guard occurs %d times after the edit, want exactly 1" % s.count("var needed = shell.activeBarId"))
if s.count("deferred: true") != 1:
    _die("deferred marker occurs %d times after the edit, want exactly 1" % s.count("deferred: true"))
if s.count(NEW_INFLIGHT) != 1:
    _die("in-flight guard occurs %d times after the edit, want exactly 1" % s.count(NEW_INFLIGHT))
if s.count(NEW_REFRESH) != 1:
    _die("metadata-refresh guard occurs %d times after the edit, want exactly 1" % s.count(NEW_REFRESH))
if s.count(OLD_INFLIGHT) != 0:
    _die("old in-flight guard survives after the edit")
if s.count(OLD_REFRESH) != 0:
    _die("old metadata-refresh guard survives after the edit")
# The insert is brace-balanced by construction; a nonzero delta means the
# edit cut a block boundary somewhere it should not have.
if s.count("{") != s.count("}"):
    _die("shell.qml braces unbalanced after the edit (%d { vs %d })" % (s.count("{"), s.count("}")))
if "appid: \"omarchy\"" not in s:
    _die("GlobalShortcut appid is no longer omarchy after the edit (rename broke the dispatch namespace)")
if "var placed = shell.pluginRegistry.inBar(pluginId)" not in s:
    _die("patch 58 placed check lost after the edit")

if changed_any:
    with open(root + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: unplaced bar widgets defer QML compilation under the stock bar in %s (PR #20244)" % rel)
else:
    print("shell.qml QML deferral already present, skipping")
