import json
import sys

root = sys.argv[1]
changed = []

ICON_CAM = chr(0xF03D)    # video camera, the existing screenrecord rows
ICON_FS = chr(0xF0379)    # monitor (mdi-monitor), as the mirror-display rows

MENU = "default/hexciri/hexciri-menu.jsonc"
I18N = "default/i18n/en/menu.json"

# Rows are built by concatenation (no escapes in this file): the anchor is
# the existing webcam row, fork-renamed; the new rows sit directly after
# it, before trigger.transcode, exactly where the PR puts them upstream.
menu_anchor = '  "trigger.capture.screenrecord.webcam": {"icon":"' + ICON_CAM + '","label":"With desktop + microphone audio + webcam","when":"hexciri-hw-webcam","action":"hexciri-capture-screenrecording-with-webcam"},'
menu_row1 = '  "trigger.capture.screenrecord.fullscreen-no-audio": {"icon":"' + ICON_FS + '","label":"Full screen with no audio","action":"hexciri-capture-screenrecording --fullscreen"},'
menu_row2 = '  "trigger.capture.screenrecord.fullscreen-desktop-audio": {"icon":"' + ICON_FS + '","label":"Full screen with desktop audio","action":"hexciri-capture-screenrecording --fullscreen --with-desktop-audio"},'
i18n_anchor = chr(10).join([
    '  "trigger.capture.screenrecord.webcam": {',
    '    "label": "With desktop + microphone audio + webcam"',
    '  },',
])
i18n_new = i18n_anchor + chr(10) + chr(10).join([
    '  "trigger.capture.screenrecord.fullscreen-no-audio": {',
    '    "label": "Full screen with no audio"',
    '  },',
    '  "trigger.capture.screenrecord.fullscreen-desktop-audio": {',
    '    "label": "Full screen with desktop audio"',
    '  },',
])

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    (MENU, menu_anchor, menu_anchor + chr(10) + menu_row1 + chr(10) + menu_row2,
     "menu: fullscreen screenrecord rows"),
    (I18N, i18n_anchor, i18n_new,
     "i18n: fullscreen screenrecord labels"),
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


def strip_jsonc(text):
    # MenuModel.js stripJsonc, without regex (this file carries no escapes):
    # drop full-line // comments, drop commas that only whitespace
    # separates from a closing } or ]. String-aware, so // and commas
    # inside quoted values are untouched.
    kept = [ln for ln in text.splitlines() if not ln.strip().startswith("//")]
    s = chr(10).join(kept)
    out = []
    i = 0
    in_str = False
    esc = False
    while i < len(s):
        c = s[i]
        if in_str:
            out.append(c)
            if esc:
                esc = False
            elif c == chr(92):
                esc = True
            elif c == '"':
                in_str = False
            i += 1
            continue
        if c == '"':
            in_str = True
            out.append(c)
            i += 1
            continue
        if c == ',':
            j = i + 1
            while j < len(s) and s[j].isspace():
                j += 1
            if j < len(s) and s[j] in "}]":
                i += 1
                continue
            out.append(c)
            i += 1
            continue
        out.append(c)
        i += 1
    return "".join(out)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


# The forked menu jsonc must still parse exactly like the shell parses it
# (patch 02): ONE bad row makes the WHOLE file unparseable and the menu
# opens empty. Same 9 named root entries, plus the two new rows with
# exactly icon + label + action, the hexciri action, and no aliases.
menu_fp = root + "/" + MENU
try:
    with open(menu_fp) as f:
        menu_raw = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping menu validation" % MENU)
    menu_raw = None
if menu_raw is not None:
    try:
        menu_parsed = json.loads(strip_jsonc(menu_raw))
    except Exception as e:
        _die("menu jsonc does not parse, shell would show an empty menu: %s" % e)
    for r in ("apps", "appearance", "trigger", "setup", "install", "remove", "update", "learn", "system"):
        if r not in menu_parsed:
            _die("menu jsonc missing root entry %s, shell would show an empty menu" % r)
    for key, label, action in (
        ("trigger.capture.screenrecord.fullscreen-no-audio", "Full screen with no audio",
         "hexciri-capture-screenrecording --fullscreen"),
        ("trigger.capture.screenrecord.fullscreen-desktop-audio", "Full screen with desktop audio",
         "hexciri-capture-screenrecording --fullscreen --with-desktop-audio"),
    ):
        row = menu_parsed.get(key)
        if row is None:
            _die("menu jsonc missing new row %s" % key)
        if set(row.keys()) != {"icon", "label", "action"}:
            _die("menu row %s has unexpected keys %s (want exactly icon, label, action)" % (key, sorted(row.keys())))
        if row["icon"] != ICON_FS:
            _die("menu row %s has the wrong icon" % key)
        if row["label"] != label:
            _die("menu row %s has the wrong label" % key)
        if row["action"] != action:
            _die("menu row %s has the wrong action" % key)
    print("menu jsonc parses (%d entries, 9 root entries)" % len(menu_parsed))

# The i18n catalog is strict JSON: it must parse, and both new keys must
# carry exactly the PR's labels.
i18n_fp = root + "/" + I18N
try:
    with open(i18n_fp) as f:
        i18n_parsed = json.load(f)
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping i18n validation" % I18N)
    i18n_parsed = None
if i18n_parsed is not None:
    for key, label in (
        ("trigger.capture.screenrecord.fullscreen-no-audio", "Full screen with no audio"),
        ("trigger.capture.screenrecord.fullscreen-desktop-audio", "Full screen with desktop audio"),
    ):
        entry = i18n_parsed.get(key)
        if entry is None or entry.get("label") != label:
            _die("i18n label missing or wrong for %s" % key)
    print("i18n menu.json parses (%d entries)" % len(i18n_parsed))

for c in changed:
    print("patched: " + c)
print("screenrecord-fullscreen patch: %d file edits applied" % len(changed))
