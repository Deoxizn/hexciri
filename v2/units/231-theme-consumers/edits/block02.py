import json
import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- ThemeLayout.js (file mirrored by this unit) + shell.qml layout overlay ---
edit(
    "shell/shell.qml",
    'import "services/AuthServiceStore.js" as AuthServiceStore\n'
    'import "Commons/ShellConfigModel.js" as ShellConfigModel\n',
    'import "services/AuthServiceStore.js" as AuthServiceStore\n'
    'import "services/ThemeLayout.js" as ThemeLayout\n'
    'import "Commons/ShellConfigModel.js" as ShellConfigModel\n',
    "shell.qml imports ThemeLayout",
)

edit(
    "shell/shell.qml",
    '  readonly property string userConfigPath: home + "/.config/hexciri/shell.json"\n',
    '  readonly property string userConfigPath: home + "/.config/hexciri/shell.json"\n'
    '  readonly property string statePath: home + "/.local/state/hexciri"\n',
    "shell.qml statePath",
)

edit(
    "shell/shell.qml",
    '  property var defaultsConfig: builtinShellConfig\n'
    '  property var shellConfig: builtinShellConfig\n'
    "  // shell.json has text the shell could not use; persisting would replace it with defaults.\n",
    '  property var defaultsConfig: builtinShellConfig\n'
    '  // What is shown: ownShellConfig, under what the theme in use sets, under the\n'
    "  // user's changes to that theme.\n"
    '  property var shellConfig: builtinShellConfig\n'
    '  property var ownShellConfig: builtinShellConfig\n'
    '  property var themeLayout: ({})\n'
    '  property var themeEdits: ({})\n'
    '  // A migration changes the user\'s own.\n'
    '  property bool themeAside: false\n'
    "  // shell.json has text the shell could not use; persisting would replace it with defaults.\n",
    "shell.qml own/theme layout properties",
)

edit(
    "shell/shell.qml",
    '    userConfigUnreadable = !!userText.trim() && !user\n'
    '    if (user) {\n'
    '      lastUserConfig = user\n'
    '      shellConfig = user\n'
    '    } else if (!userText.trim() && !userConfigMissing && lastUserConfig) {\n'
    '      console.warn("shell.json is empty; keeping the last loaded config")\n'
    '      shellConfig = lastUserConfig\n'
    '    } else {\n'
    '      if (userConfigMissing) lastUserConfig = null\n'
    '      shellConfig = defaults\n'
    '    }\n'
    '  }\n',
    '    userConfigUnreadable = !!userText.trim() && !user\n'
    '    if (user) {\n'
    '      lastUserConfig = user\n'
    '      ownShellConfig = user\n'
    '    } else if (!userText.trim() && !userConfigMissing && lastUserConfig) {\n'
    '      console.warn("shell.json is empty; keeping the last loaded config")\n'
    '      ownShellConfig = lastUserConfig\n'
    '    } else {\n'
    '      if (userConfigMissing) lastUserConfig = null\n'
    '      ownShellConfig = defaults\n'
    '    }\n'
    '    themeLayout = themeAside ? {} : parsedObject(themeLayoutFile.text())\n'
    '    themeEdits = parsedObject(themeEditsFile.text())\n'
    "    // A user's file without a bar shows the bundled one.\n"
    '    if (themeLayout.bar && !ownShellConfig.bar) ownShellConfig = Object.assign({ bar: builtinShellConfig.bar }, ownShellConfig)\n'
    '    showShellConfig()\n'
    '  }\n'
    '\n'
    '  function showShellConfig() {\n'
    '    var name = String(themeNameFile.text() || "").trim()\n'
    '    shellConfig = ThemeLayout.lay(ownShellConfig, themeLayout, themeEdits[name])\n'
    '  }\n'
    '\n'
    '  function parsedObject(text) {\n'
    '    try {\n'
    '      var value = JSON.parse(text)\n'
    '      return Util.isPlainObject(value) ? value : {}\n'
    '    } catch (e) {\n'
    '      return {}\n'
    '    }\n'
    '  }\n',
    "shell.qml applyShellConfig theme layout overlay",
)

edit(
    "shell/shell.qml",
    '  function persistShellConfig(nextConfig) {\n'
    '    var payload = JSON.parse(JSON.stringify(nextConfig))\n'
    '    payload.version = 1\n'
    '    shellConfig = payload\n'
    '    if (userConfigUnreadable) {\n',
    '  function persistShellConfig(nextConfig) {\n'
    '    var payload = JSON.parse(JSON.stringify(nextConfig))\n'
    '    payload.version = 1\n'
    '    if (Object.keys(themeLayout).length > 0) {\n'
    '      var name = String(themeNameFile.text() || "").trim()\n'
    '      var parts = ThemeLayout.split(payload, ownShellConfig, themeLayout, themeEdits[name])\n'
    '      payload = parts.own\n'
    '      themeEdits[name] = parts.edits\n'
    '      themeEditsFile.setText(JSON.stringify(themeEdits) + "\\n")\n'
    '    }\n'
    '    ownShellConfig = payload\n'
    '    showShellConfig()\n'
    '    if (userConfigUnreadable) {\n',
    "shell.qml persistShellConfig theme split",
)

edit(
    "shell/shell.qml",
    '  function effectiveBarConfig() {\n'
    '    var config = shellConfig\n'
    '    return config && Util.isPlainObject(config.bar) ? config.bar : builtinShellConfig.bar\n'
    '  }\n',
    '  function effectiveBarConfig() {\n'
    '    var config = shellConfig\n'
    '    return config && Util.isPlainObject(config.bar) ? ThemeLayout.styled(config.bar) : builtinShellConfig.bar\n'
    '  }\n',
    "shell.qml effectiveBarConfig styled widgets",
)

edit(
    "shell/shell.qml",
    '  Component.onCompleted: {\n'
    '    console.log("hexciri-shell paths",\n',
    '  // A theme switch replaces the folder, so reloadConfig says when to look again.\n'
    '  FileView {\n'
    '    id: themeLayoutFile\n'
    '    path: shell.statePath + "/current/theme/unpacked/shell.json"\n'
    '    blockLoading: true\n'
    '    printErrors: false\n'
    '    onLoaded: shell.applyShellConfig()\n'
    '    onLoadFailed: function(error) { shell.applyShellConfig() }\n'
    '  }\n'
    '\n'
    '  FileView {\n'
    '    id: themeNameFile\n'
    '    path: shell.statePath + "/current/theme.name"\n'
    '    blockLoading: true\n'
    '    printErrors: false\n'
    '    onLoaded: shell.applyShellConfig()\n'
    '  }\n'
    '\n'
    "  // The user's changes to what a theme sets, by the theme's name.\n"
    '  FileView {\n'
    '    id: themeEditsFile\n'
    '    path: shell.statePath + "/theme-layout-edits.json"\n'
    '    blockLoading: true\n'
    '    atomicWrites: true\n'
    '    printErrors: false\n'
    '    onLoaded: shell.applyShellConfig()\n'
    '  }\n'
    '\n'
    '  Component.onCompleted: {\n'
    '    console.log("hexciri-shell paths",\n',
    "shell.qml theme layout FileViews",
)

edit(
    "shell/shell.qml",
    '    if (!Util.isPlainObject(copy.bar.layout)) copy.bar.layout = {}\n'
    '    if (!Array.isArray(copy.plugins)) copy.plugins = []\n'
    '\n'
    '    var sections = Util.barSections\n',
    '    if (!Util.isPlainObject(copy.bar.layout)) copy.bar.layout = {}\n'
    '    if (!Array.isArray(copy.plugins)) copy.plugins = []\n'
    '\n'
    "    // A widget saves all its settings, the theme's styles too. Only what differs from those is the user's.\n"
    '    var style = (copy.bar.widgets || []).find(widget => widget.id === stripped) || {}\n'
    '    var sections = Util.barSections\n',
    "shell.qml updateEntryInline theme style baseline",
)

edit(
    "shell/shell.qml",
    '          var next = { id: stripped }\n'
    '          for (var k in settings) if (k !== "id") next[k] = settings[k]\n',
    '          var next = { id: stripped }\n'
    '          for (var k in settings) if (k !== "id") next[k] = k in style && settings[k] === style[k] ? arr[i][k] : settings[k]\n',
    "shell.qml updateEntryInline keeps theme styles out of own config",
)

edit(
    "shell/shell.qml",
    '    function reloadConfig(): string {\n'
    '      userConfigFile.reload()\n'
    '      return "ok"\n'
    '    }\n',
    '    function reloadConfig(): string {\n'
    '      themeNameFile.reload()\n'
    '      themeLayoutFile.reload()\n'
    '      themeEditsFile.reload()\n'
    '      userConfigFile.reload()\n'
    '      return "ok"\n'
    '    }\n'
    '\n'
    '    function setThemeAside(aside: string): void {\n'
    '      shell.themeAside = aside === "true"\n'
    '      shell.applyShellConfig()\n'
    '    }\n'
    '\n'
    "    // For a command's change while a theme sets some of the config: only the\n"
    '    // shell tells the two apart. `from` is the config it changed.\n'
    '    function setShellConfig(from: string, config: string): string {\n'
    '      if (from !== listShellConfig()) return "changed"\n'
    '      if (shell.userConfigUnreadable) return "shell.json is unreadable"\n'
    '      shell.persistShellConfig(JSON.parse(config))\n'
    '      return "ok"\n'
    '    }\n',
    "shell.qml reloadConfig theme files + setThemeAside/setShellConfig IPC",
)

print("theme layout shell overlay: %d edits applied" % changed)
