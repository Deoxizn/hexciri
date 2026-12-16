import json, re, sys
root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-system",
     "  # Proceed as soon as apps exit, with a bound for unresponsive windows.\n"
     "  timeout 2s hexciri-hyprland-window-close-all --wait\n",
     "  # Proceed as soon as apps exit, with a bound for unresponsive windows. The\n"
     "  # hidden browser outlives its windows, so it is stopped alongside them.\n"
     "  systemctl --user stop --no-block hexciri-browser-prewarm.service 2>/dev/null\n"
     "  timeout 2s hexciri-hyprland-window-close-all --wait\n",
     "system: stop the hidden browser on logout"),
    ("bin/hexciri-update",
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n",
     "  # share the update's one authorization like every step before them.\n"
     "  hexciri-update-aur-pkgs\n"
     "\n"
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  hexciri-restart-browser --quiet\n",
     "update: restart the hidden browser after AUR packages"),
    ("default/hypr/autostart.lua",
     '  hl.exec_cmd("hexciri-provision-first-run")\n',
     '  hl.exec_cmd("hexciri-provision-first-run")\n'
     '  -- The hidden browser keeps the environment it starts with all session, so\n'
     '  -- it starts after the D-Bus import above, out of the way of the first frame.\n'
     '  hl.exec_cmd("sleep 2; systemctl --user start hexciri-browser-prewarm.service")\n',
     "autostart: start the hidden browser after the D-Bus import"),
    ("etc/systemd/user/hexciri-browser-prewarm.service",
     "[Service]\nType=exec\nExecStart=/usr/share/hexciri/bin/hexciri-launch-browser-prewarm\n",
     "[Service]\nType=exec\n"
     "# On 64 GB machines app-graphical.slice is capped; the hidden browser belongs\n"
     "# with every other app under that cap instead of escaping it in app.slice.\n"
     "Slice=app-graphical.slice\n"
     "ExecStart=/usr/share/hexciri/bin/hexciri-launch-browser-prewarm\n",
     "prewarm: the hidden browser joins app-graphical.slice"),
    ("default/i18n/en/cli.json",
     '  "browser.notFoundHint": "Install a browser or set one with: hexciri default browser <browser>",\n',
     '  "browser.notFoundHint": "Install a browser or set one with: hexciri default browser <browser>",\n'
     '  "browser.restartCloseWindows": "Close the browser\'s windows to restart it",\n',
     "cli.json: browser.restartCloseWindows string"),
    ("default/i18n/en/menu.json",
     '  "update.channel.dev": {\n'
     '    "label": "Dev"\n'
     '  },\n'
     '  "update.process.hyprsunset": {\n',
     '  "update.channel.dev": {\n'
     '    "label": "Dev"\n'
     '  },\n'
     '  "update.process.browser": {\n'
     '    "label": "Browser"\n'
     '  },\n'
     '  "update.process.hyprsunset": {\n',
     "menu.json: update.process.browser entry"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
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

# menu.jsonc: insert the browser row before the hyprsunset row. Line-based,
# so the Nerd Font icon glyph on the hyprsunset row is never retyped.
menu_path = root + "/default/hexciri/hexciri-menu.jsonc"
menu_raw = open(menu_path).read()
browser_row = '  "update.process.browser": {"icon":"","label":"Browser","action":"hexciri-restart-browser"},\n'
if browser_row in menu_raw:
    print("menu.jsonc: update.process.browser entry: already present, skipping")
else:
    lines = menu_raw.splitlines(keepends=True)
    idx = next((i for i, l in enumerate(lines) if '"update.process.hyprsunset"' in l), None)
    if idx is None:
        print("ERROR: anchor not found in default/hexciri/hexciri-menu.jsonc: update.process.hyprsunset", file=sys.stderr)
        sys.exit(1)
    lines.insert(idx, browser_row)
    with open(menu_path, "w") as f:
        f.write("".join(lines))
    changed.append("menu.jsonc: update.process.browser entry")

# The i18n files and the menu jsonc must still parse.
for rel in ("default/i18n/en/cli.json", "default/i18n/en/menu.json"):
    try:
        json.loads(open(root + "/" + rel).read())
    except Exception as e:
        print("ERROR: %s does not parse after the prewarm edit: %s" % (rel, e), file=sys.stderr)
        sys.exit(1)
menu_raw = open(menu_path).read()
menu_stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', menu_raw, flags=re.M)
menu_stripped = re.sub(r',(\s*[}\]])', r'\1', menu_stripped)
try:
    menu_parsed = json.loads(menu_stripped)
except Exception as e:
    print("ERROR: menu jsonc does not parse after the prewarm edit: %s" % e, file=sys.stderr)
    sys.exit(1)
for _r in ('apps', 'appearance', 'trigger', 'setup', 'install', 'remove', 'update', 'learn', 'system'):
    if _r not in menu_parsed:
        print("ERROR: menu jsonc missing root entry %s after the prewarm edit" % _r, file=sys.stderr)
        sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("prewarm FORK_OUT edits: %d applied" % len(changed))
