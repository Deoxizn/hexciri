import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #21769: printer status, supply levels, and the print queue in
# a widget that sits in the tray's drawer and shows only while a printer is
# set up. Grown out of the community Printer plugin (navjottomer.printer).
#
# Hexciri adaptations:
# - Plugin id is hexciri.printer (upstream: omarchy.printer); the plugin
#   files themselves carry the Hexciri names in files/ (moduleName,
#   ipcTarget, firstPartyServiceFor, HEXCIRI_PATH env, hexciri-notification
#   -send, hexciri-launch-browser). The omarchyPath QML property name is
#   kept, as in the fork's other panels (dropbox): only the env it reads
#   is HEXCIRI_PATH.
# - The fork's bar already supports a "tray" layout section (Bar.qml
#   traySectionComponent draws sections.tray inside the tray's drawer),
#   so the default shell.json gains a tray section with the printer, as
#   upstream. The widget's own `present` gate (printcap has queues) keeps
#   it hidden when no printer is set up; that is the placement Devi
#   wants, no constant printer icon on the bar.
# - The fork's i18n file already carries the power.usageHour* keys unit
#   186 added, so the printer.* keys land after power.usageHourUsed,
#   exactly as upstream (the pinned fork is newer than the PR's context
#   in that one spot).
# - bin/hexciri-launch-browser: the PR's hunk is written against a newer
#   upstream that passes args through a launch_args loop the pinned fork
#   does not have (the fork passes "${@/--private/$private_flag}" direct
#   to the handoff). The "? <query>" -> --search transform for Firefox/Zen
#   is adapted to the fork: an args array built before the handoff, then
#   `set --` so the existing handoff and focus code see the new args. The
#   focus loop is left alone: for a search launch its url becomes
#   "--search" and the focus attempt fails silently (|| true), same as
#   any unresolvable url. Chromium browsers (Brave Origin, the Hexciri
#   default) search a bare "? query" on their own, so they are untouched.
# - The PR's migration file is NOT staged: the fork runs no upstream
#   migrations (install.sh, patch 86/129 precedent). Its effect lives
#   inline in install.sh via block01.py.
# - The PR's manual and test hunks have nowhere to land (the fork carries
#   no manual/ or test/ dir) and are not ported. The plugin READMEs are
#   carried by the fork, so their one-line rows are ported.
# - No other unit touches these anchors (186 touches i18n elsewhere,
#   191 touches AppLibrary/AppSearch only), so there is no conflict.
PRINTER_I18N = """  "printer.cached": "Cached",
  "printer.cancel": "Cancel",
  "printer.cancelAll": "Cancel all jobs",
  "printer.default": "Default",
  "printer.errorCups": "CUPS is not answering",
  "printer.jobHeld": "Held",
  "printer.jobPrintingPage": "Printing · page %1",
  "printer.jobStopped": "Stopped",
  "printer.jobWaiting": "Waiting",
  "printer.jobs": {
    "one": "%1 job",
    "other": "%1 jobs"
  },
  "printer.makeDefault": "Make default",
  "printer.noPrinter": "No printer",
  "printer.noPrinters": "No printers set up",
  "printer.notifyFailed": "Printing failed",
  "printer.notifyOffline": "Printer offline",
  "printer.notifyPrinted": "Printed",
  "printer.notifySupplyLeft": "%1: %2% left",
  "printer.notifySupplyLow": "%1 is low",
  "printer.notifyWaiting": {
    "one": "%1: %2 job waiting",
    "other": "%1: %2 jobs waiting"
  },
  "printer.ofTotal": "%1 of %2",
  "printer.otherUserJob": "Another user's job",
  "printer.pausedHint": "Paused, press Resume to print",
  "printer.percent": "%1%",
  "printer.pickPrinter": "Pick a printer",
  "printer.printers": {
    "one": "%1 printer",
    "other": "%1 printers"
  },
  "printer.problemCoverOpen": "The cover is open",
  "printer.problemDoorOpen": "A door is open",
  "printer.problemLoadPaper": "Load paper",
  "printer.problemOther": "Needs attention",
  "printer.problemOutOfPaper": "Out of paper",
  "printer.problemOutputFull": "Output tray full",
  "printer.problemPaperJam": "Paper jam",
  "printer.problemSupplyEmpty": "Ink or toner empty",
  "printer.problemTonerEmpty": "Toner empty",
  "printer.problemTrayMissing": "Paper tray missing",
  "printer.queue": "QUEUE",
  "printer.resume": "Resume printer",
  "printer.settings": "Settings",
  "printer.statusOffline": "Offline",
  "printer.statusPaused": "Paused",
  "printer.statusPrinting": "Printing",
  "printer.statusReady": "Ready",
  "printer.statusSleeping": "Sleeping",
  "printer.supplies": "SUPPLIES",
  "printer.suppliesInk": "INK",
  "printer.suppliesToner": "TONER",
  "printer.supplyBelt": "Belt",
  "printer.supplyBlack": "Black",
  "printer.supplyCyan": "Cyan",
  "printer.supplyDrum": "Drum",
  "printer.supplyFuser": "Fuser",
  "printer.supplyGray": "Gray",
  "printer.supplyMagenta": "Magenta",
  "printer.supplyTriColor": "Tri-color",
  "printer.supplyWaste": "Waste",
  "printer.supplyYellow": "Yellow",
  "printer.switchPrinter": "Switch printer",
  "printer.testPage": "Test page",
  "printer.testPageSent": "Printing test page…",
  "printer.title": "Printer",
  "printer.untitled": "Untitled","""
REPLACEMENTS = [
    # Default bar layout: printer in the tray section, after the right
    # section that ends with the power widget.
    ("config/shell.json",
     '        {\n'
     '          "id": "hexciri.power"\n'
     '        }\n'
     '      ]\n'
     '    }\n'
     '  },\n'
     '  "dock": {\n',
     '        {\n'
     '          "id": "hexciri.power"\n'
     '        }\n'
     '      ],\n'
     '      "tray": [\n'
     '        {\n'
     '          "id": "hexciri.printer"\n'
     '        }\n'
     '      ]\n'
     '    }\n'
     '  },\n'
     '  "dock": {\n',
     "shell.json: printer in tray section",
     None),
    # i18n: the 61 printer.* keys, after power.usageHourUsed (unit 186),
    # before reminders.invalidBody. Verbatim from the PR head.
    ("default/i18n/en/shell.json",
     '  "power.usageHourUsed": "%1 \u2013 %2 used %3",\n'
     '  "reminders.invalidBody": "Enter the number of minutes",\n',
     '  "power.usageHourUsed": "%1 \u2013 %2 used %3",\n'
     + PRINTER_I18N + '\n'
     '  "reminders.invalidBody": "Enter the number of minutes",\n',
     "i18n: printer.* keys",
     None),
    # launch-browser: "? <query>" becomes --search for Firefox/Zen.
    ("bin/hexciri-launch-browser",
     '  else\n'
     '    private_flag="--incognito"\n'
     '  fi\n'
     'fi\n'
     '\n'
     'if ! hexciri-cmd-browser-handoff "$browser_exec" "${@/--private/$private_flag}"; then\n',
     '  else\n'
     '    private_flag="--incognito"\n'
     '  fi\n'
     'fi\n'
     '\n'
     '# Printer supply search passes "? <query>": Firefox/Zen need --search to\n'
     '# treat it as a search (upstream PR #21769); Chromium browsers search a\n'
     '# bare "? query" on their own, so they are left alone.\n'
     'args=()\n'
     'for argument in "$@"; do\n'
     '  if [[ $argument == "? "* && ( $default_browser == "firefox.desktop" || $default_browser == "zen.desktop" ) ]]; then\n'
     '    query=${argument:2}\n'
     '    [[ $query != -* ]] || query=" $query"\n'
     '    args+=(--search "$query")\n'
     '  else\n'
     '    args+=("$argument")\n'
     '  fi\n'
     'done\n'
     'set -- "${args[@]}"\n'
     '\n'
     'if ! hexciri-cmd-browser-handoff "$browser_exec" "${@/--private/$private_flag}"; then\n',
     "launch-browser: Firefox/Zen --search for '? query'",
     None),
    # Plugin READMEs: one row each, after the Power row.
    ("shell/plugins/README.md",
     '| Power         | `hexciri.power`           | `bar-widget`            | `panels/power/Panel.qml`              |\n',
     '| Power         | `hexciri.power`           | `bar-widget`            | `panels/power/Panel.qml`              |\n'
     '| Printer       | `hexciri.printer`         | `service`, `bar-widget` | `panels/printer/Service.qml`, `panels/printer/Panel.qml` |\n',
     "plugins README: Printer row",
     None),
    ("shell/plugins/bar/README.md",
     '| `hexciri.power` | Battery/AC icon + popup with battery stats, power profiles, and system info | left = popup \u00b7 right = toggle percentage |\n',
     '| `hexciri.power` | Battery/AC icon + popup with battery stats, power profiles, and system info | left = popup \u00b7 right = toggle percentage |\n'
     '| `hexciri.printer` | Printer status, supply levels, and print queue | left = popup \u00b7 right = printer settings |\n',
     "bar README: printer row",
     None),
]


def _die(msg):
    sys.exit("printer-panel-edits: " + msg)


for path, old, new, label, marker in REPLACEMENTS:
    full = root + "/" + path
    try:
        with open(full, encoding="utf-8") as f:
            text = f.read()
    except FileNotFoundError:
        _die("%s: file not found: %s" % (label, full))
    done = marker if marker is not None else new
    if done in text:
        print("%s: already present, skipping" % label)
        continue
    if text.count(old) != 1:
        _die("%s: anchor not found exactly once in %s (count %d)" % (label, path, text.count(old)))
    text = text.replace(old, new, 1)
    with open(full, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s" % label)
    changed.append(label)

print("block00: %d patched, %d total" % (len(changed), len(REPLACEMENTS)))
