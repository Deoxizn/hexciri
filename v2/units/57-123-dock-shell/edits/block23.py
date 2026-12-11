import sys

# Upstream #13104 (2026-12-11): keep the last valid shell.json in memory. A
# truncated file must not revert the shell to stock, disable plugins, and then
# persist that reset over the user's file on the next bar change. A missing
# file is still a reset; an empty one is treated as a truncated write.
root = sys.argv[1]
fp = root + "/shell/shell.qml"

PAIRS = [
    ("""  // shell.json has text the shell could not use; persisting would replace it with defaults.
  property bool userConfigUnreadable: false
  property bool pluginReloading: false
""",
     """  // shell.json has text the shell could not use; persisting would replace it with defaults.
  property bool userConfigUnreadable: false
  // The last user config read or written, kept when shell.json is emptied so
  // the next change repairs the file instead of writing defaults over it.
  property var lastUserConfig: null
  // A missing shell.json is a reset to defaults; an empty one is a truncated write.
  property bool userConfigMissing: false
  property bool pluginReloading: false
"""),
    ("""    userConfigUnreadable = !!userText.trim() && !user
    shellConfig = user || defaults
""",
     """    userConfigUnreadable = !!userText.trim() && !user
    if (user) {
      lastUserConfig = user
      shellConfig = user
    } else if (!userText.trim() && !userConfigMissing && lastUserConfig) {
      console.warn("shell.json is empty; keeping the last loaded config")
      shellConfig = lastUserConfig
    } else {
      if (userConfigMissing) lastUserConfig = null
      shellConfig = defaults
    }
"""),
    ("""    if (userConfigUnreadable) {
      console.warn("shell.json is unreadable, not overwriting it; fix it to save bar changes")
      return
    }
    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\\n")
""",
     """    if (userConfigUnreadable) {
      console.warn("shell.json is unreadable, not overwriting it; fix it to save bar changes")
      return
    }
    lastUserConfig = payload
    userConfigFile.setText(JSON.stringify(payload, null, 2) + "\\n")
"""),
    ("""    onLoaded: shell.applyShellConfig()
    onLoadFailed: function(error) { shell.applyShellConfig() }
""",
     """    onLoaded: {
      shell.userConfigMissing = false
      shell.applyShellConfig()
    }
    onLoadFailed: function(error) {
      shell.userConfigMissing = error === FileViewError.FileNotFound
      shell.applyShellConfig()
    }
"""),
]

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, last valid shell.json not kept" % fp)
    sys.exit(0)

changed = 0
for old, new in PAIRS:
    if new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: shell.qml anchor occurs %d times, want exactly 1: %r" % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: shell.qml keeps the last valid shell.json (%d edits)" % changed)
else:
    print("shell.qml last valid config: already present, skipping")

for marker in ("shell.json is empty; keeping the last loaded config",
               "property var lastUserConfig: null",
               "shell.userConfigMissing = error === FileViewError.FileNotFound"):
    if s.count(marker) != 1:
        print("ERROR: shell.qml marker %r occurs %d times after edit, want 1" % (marker, s.count(marker)), file=sys.stderr)
        sys.exit(1)
