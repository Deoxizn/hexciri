import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/shell/shell.qml"

# hunk 1 (d306dcd27, 5d790126a): },
OLD_0 = r"""    },
    bar: {
      position: "top",
      background: "opaque",
      layout: {
        left: [{ id: "hexciri.menu" }, { id: "hexciri.workspaces" }],
        centerBegin: [],
"""

NEW_0 = r"""    },
    bar: {
      position: "top",
      background: "none",
      layout: {
        left: [{ id: "hexciri.menu" }, { id: "hexciri.workspaces" }],
        centerBegin: [],
"""

# hunk 2 (d306dcd27, 5d790126a): return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
OLD_1 = r"""      return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
    }

    function summon(id: string, payloadJson: string): string {
      return shell.summon(id, payloadJson) ? "ok" : "unknown"
    }
"""

NEW_1 = r"""      return JSON.stringify(shell.bar && shell.bar.debugBarGeometry ? shell.bar.debugBarGeometry() : [])
    }

    // The stretches of the bar that hold widgets, as the clear bar's text
    // color check is handed them (Bar.widgetSpans).
    function debugBarWidgetSpans(): string {
      return shell.bar && shell.bar.widgetSpans ? shell.bar.widgetSpans() : ""
    }

    function summon(id: string, payloadJson: string): string {
      return shell.summon(id, payloadJson) ? "ok" : "unknown"
    }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".clear-bar.120.", suffix=".tmp")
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

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1)]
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
    _m = '      background: "none",'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '    function debugBarWidgetSpans(): string {'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: shell.qml clear-bar defaults + widget-span debug call")
else:
    print("shell/shell.qml already present, skipping")
