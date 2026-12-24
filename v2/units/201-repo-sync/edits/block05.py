import sys

root = sys.argv[1]
fp = root + "/default/hexciri/hexciri-menu.jsonc"
changed = 0


def edit(old, new, label):
    global changed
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


# Upstream #23780: trigger menu row for the power profile picker.
edit('''  "trigger.toggle.crash-capture-off": {"icon":"󱚡","label":"Crash Capture Off","when":"! hexciri-toggle-enabled crash-capture-off","action":"hexciri-toggle-crash-capture"},
  "trigger.emoji": {"icon":"","label":"Emoji","aliases":["emoji","emojis"],"action":"hexciri-menu-emoji"},
''',
     '''  "trigger.toggle.crash-capture-off": {"icon":"󱚡","label":"Crash Capture Off","when":"! hexciri-toggle-enabled crash-capture-off","action":"hexciri-toggle-crash-capture"},
  "trigger.power-profile": {"icon":"󰓅","label":"Power Profile","provider":"power-profiles"},
  "trigger.emoji": {"icon":"","label":"Emoji","aliases":["emoji","emojis"],"action":"hexciri-menu-emoji"},
''',
     'hexciri-menu.jsonc: Power Profile trigger row')

print("23780 menu row: %d edits applied" % changed)
