import sys

root = sys.argv[1]
changed = []

# applyTheme IPC failure (2026-12-09): the shell logged
#   WARN qml: ipc shell applyTheme failed: TypeError: Property 'loadColors'
#   of object QQuickColor(...) is not a function
# during an update, when a THPM theme hook/sync step invoked the shell
# applyTheme IPC. `Commons.Color.loadColors(...)` in a JS method-call
# context can resolve `Commons.Color` to a QQuickColor instead of the
# Color singleton (the `Color` name collides with the QML `color` basic
# type in that context); bindings resolve it fine, which is why the 350
# `Commons.Color.foreground` etc. reads work and only the method calls
# fail. Bare `Style`/`Util` method calls work in the same files, so the
# failure is specific to the qualified `Commons.Color` reference in a
# JS call. Fix: capture the singleton once, in a binding (proven
# context), and call loadColors/loadShell on the held object, so the
# theme-apply path never re-resolves the `Color` name at call time.
# This follows the shell's own property-injection pattern (shell.qml:
# shared service instances are injected as properties rather than
# re-imported as singletons).
#
# Own-vs-upstream: anchor edits on upstream-owned files; the loadColors/
# loadShell API itself is unit 21's (PR #20353 port in Color.qml), and
# this block makes that API reliably callable from the theme-apply path.

REPLACEMENTS = [
    # shell.qml: capture the singleton on ShellRoot, use it in applyTheme.
    ("shell/shell.qml",
     "  property BackgroundSwitch backgroundSwitch: BackgroundSwitch { intro: shell.bootIntro }",
     "  property BackgroundSwitch backgroundSwitch: BackgroundSwitch { intro: shell.bootIntro }\n\n"
     "  // The Color singleton, captured once so the theme-apply IPC path\n"
     "  // never re-resolves the `Color` name in a JS call context (where it\n"
     "  // can resolve to a QQuickColor instead of the singleton, breaking\n"
     "  // loadColors/loadShell with \"not a function\"). Bindings resolve\n"
     "  // Commons.Color fine; the failure is specific to the JS call.\n"
     "  readonly property var colorSingleton: Commons.Color",
     "ShellRoot: capture the Color singleton for the theme-apply path"),
    ("shell/shell.qml",
     "      Commons.Color.loadColors(colorsRaw)\n      Commons.Color.loadShell(shellRaw)",
     "      shell.colorSingleton.loadColors(colorsRaw)\n      shell.colorSingleton.loadShell(shellRaw)",
     "applyTheme: call loadColors/loadShell on the captured singleton"),
    # Background.qml: capture the singleton on root, use it in applyPendingTheme.
    ("shell/plugins/background/Background.qml",
     "  property var shell: null",
     "  property var shell: null\n\n"
     "  // The Color singleton, captured once in a binding (see shell.qml:\n"
     "  // `Commons.Color` in a JS call context can resolve to a QQuickColor\n"
     "  // instead of the singleton, breaking loadColors/loadShell).\n"
     "  readonly property var colorSingleton: Commons.Color",
     "Background: capture the Color singleton for the theme-apply path"),
    ("shell/plugins/background/Background.qml",
     "    Commons.Color.loadColors(pendingColorsRaw)\n"
     "    // Commons.Color.loadShell also refreshes Style so the type scale flips with the\n"
     "    // background reveal instead of waiting for a separate reload path.\n"
     "    Commons.Color.loadShell(pendingShellRaw)",
     "    colorSingleton.loadColors(pendingColorsRaw)\n"
     "    // colorSingleton.loadShell also refreshes Style so the type scale flips with the\n"
     "    // background reveal instead of waiting for a separate reload path.\n"
     "    colorSingleton.loadShell(pendingShellRaw)",
     "applyPendingTheme: call loadColors/loadShell on the captured singleton"),
    # BackgroundIntro.qml: capture the singleton on root, use it in revealTheme.
    ("shell/services/BackgroundIntro.qml",
     "  property var host: null",
     "  property var host: null\n\n"
     "  // The Color singleton, captured once in a binding (see shell.qml:\n"
     "  // `Commons.Color` in a JS call context can resolve to a QQuickColor\n"
     "  // instead of the singleton, breaking loadColors/loadShell).\n"
     "  readonly property var colorSingleton: Commons.Color",
     "BackgroundIntro: capture the Color singleton for the theme path"),
    ("shell/services/BackgroundIntro.qml",
     "      Commons.Color.loadColors(Util.decodeBase64(themeColors))\n      Commons.Color.loadShell(Util.decodeBase64(themeShell))",
     "      colorSingleton.loadColors(Util.decodeBase64(themeColors))\n      colorSingleton.loadShell(Util.decodeBase64(themeShell))",
     "revealTheme: call loadColors/loadShell on the captured singleton"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("applyTheme Color singleton capture: %d file edits applied" % len(changed))
