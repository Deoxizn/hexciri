import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). An empty new
# deletes old; a missing old with an empty new is already done.
REPLACEMENTS = [
    ('shell/Ui/BarIndicator.qml',
     '  // An indicator with nothing to turn on, such as a remote session, shows only\n  // while it is active, never among the inactive ones a hover reveals.', "  // An indicator that shouldn't be turned on from the bar, such as a remote\n  // session or a passwordless security override, shows only while it is active,\n  // never among the inactive ones a hover reveals.",
     'BarIndicator: passwordless overrides show only while active'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  activeText: "\U000f07f5"\n  inactiveText: "\U000f07f5"\n', '  activeText: "\U000f07f5"\n',
     'PasswordlessSudo: drop inactive text'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  inactiveTooltipText: I18n.t("bar.passwordlessSudo")\n', '',
     'PasswordlessSudo: drop inactive tooltip'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  useActiveColor: true\n  activeColor: Commons.Color.urgent\n', '  useActiveColor: true\n  activeColor: Commons.Color.urgent\n  revealWhenInactive: false\n',
     'PasswordlessSudo: revealWhenInactive false'),
    ('shell/plugins/bar/indicators/PasswordlessSudo.qml',
     '  onPressed: function() {\n    if (!root.bar || disableProc.running) return\n    if (root.granted) disableProc.running = true\n    else root.bar.run("hexciri-launch-floating-terminal-with-presentation hexciri-sudo-passwordless")\n  }', '  onPressed: function() {\n    if (!root.bar || disableProc.running || !root.granted) return\n    disableProc.running = true\n  }',
     'PasswordlessSudo: inactive click does nothing'),
    ('default/i18n/en/shell.json',
     '  "bar.passwordlessSudo": "Passwordless Sudo",\n', '',
     'i18n: drop bar.passwordlessSudo key'),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    n = s.count(old)
    if new == "" or new in old:
        done = (n == 0)
    else:
        done = (new in s and old not in s.replace(new, "", 1))
    if done:
        print("%s: already present, skipping" % label)
        continue
    if n != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, n, label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("patch 158: %d file edits applied" % len(changed))
