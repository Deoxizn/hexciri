import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"

# hunk 1 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "diskSpeedtest.failed": "Disk speed test failed",
OLD_0 = r"""  "diskSpeedtest.failed": "Disk speed test failed",
  "diskSpeedtest.read": "READ",
  "diskSpeedtest.write": "WRITE",
  "dock.autoHide": "Auto-hide",
  "dock.keepInDock": "Keep in Dock",
  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
"""

NEW_0 = r"""  "diskSpeedtest.failed": "Disk speed test failed",
  "diskSpeedtest.read": "READ",
  "diskSpeedtest.write": "WRITE",
  "dock.keepInDock": "Keep in Dock",
  "dock.layout": "Layout",
  "dock.layoutFloating": "Floating",
  "dock.layoutScrolling": "Scrolling",
  "dock.layoutTiling": "Tiling",
  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
"""

# hunk 2 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "dock.newWindow": "New Window",
OLD_1 = r"""  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
  "dock.positionBottom": "Bottom",
  "dock.positionLeft": "Left",
  "dock.positionRight": "Right",
"""

NEW_1 = r"""  "dock.newWindow": "New Window",
  "dock.noAppsMatch": "No apps match “%1”",
  "dock.open": "Open",
  "dock.position": "Position",
  "dock.positionBottom": "Bottom",
  "dock.positionLeft": "Left",
  "dock.positionRight": "Right",
"""

# hunk 3 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "dock.removeFromDock": "Remove from Dock",
OLD_2 = r"""  "dock.removeFromDock": "Remove from Dock",
  "dock.searchApps": "Search apps…",
  "dock.uninstall": "Uninstall",
  "dropbox.commandFailed": "Dropbox command failed",
  "dropbox.daysAgo": "%1d ago",
  "dropbox.hoursAgo": "%1h ago",
"""

NEW_2 = r"""  "dock.removeFromDock": "Remove from Dock",
  "dock.searchApps": "Search apps…",
  "dock.uninstall": "Uninstall",
  "dock.visibility": "Visibility",
  "dock.visibilityAlways": "Always on",
  "dock.visibilityFirstApp": "First app hides",
  "dock.visibilityHidden": "Always hidden",
  "dropbox.commandFailed": "Dropbox command failed",
  "dropbox.daysAgo": "%1d ago",
  "dropbox.hoursAgo": "%1h ago",
"""

# hunk 4 (eb3bc1d86, aaf366af0, bf59c5123, 8210b67b7, 5742de23c): "wifiqr.generating": "Generating QR code…",
OLD_3 = r"""  "wifiqr.generating": "Generating QR code…",
  "wifiqr.passwordFailed": "Could not read the Wi-Fi password",
  "wifiqr.scanToJoin": "Scan to join this network",
  "wifiqr.showPassword": "Show password"
}
"""

NEW_3 = r"""  "wifiqr.generating": "Generating QR code…",
  "wifiqr.passwordFailed": "Could not read the Wi-Fi password",
  "wifiqr.scanToJoin": "Scan to join this network",
  "wifiqr.showPassword": "Show password",
  "dock.background": "Background",
  "dock.backgroundAuto": "Auto",
  "dock.backgroundClear": "Clear",
  "dock.backgroundGlassy": "Glassy"
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2), (OLD_3, NEW_3)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '"dock.visibilityAlways": "Always on",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '"dock.backgroundGlassy": "Glassy"'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.json dock keys")
else:
    print("default/i18n/en/shell.json already present, skipping")
