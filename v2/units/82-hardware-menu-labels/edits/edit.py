import json
import re
import sys

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _replace_once(text, old, new, what):
    if new in text:
        print("%s: already present, skipping" % what)
        return text, False
    if text.count(old) != 1:
        _die("anchor for %s occurs %d times, want exactly 1" % (what, text.count(old)))
    return text.replace(old, new, 1), True


# --- 1. default/hexciri/hexciri-menu.jsonc: the four hardware rows ---
menu_rel = "default/hexciri/hexciri-menu.jsonc"
try:
    with open(root + "/" + menu_rel, encoding="utf-8") as f:
        menu = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot shorten the hardware labels" % menu_rel)

# Mirror rows: label only, when/action untouched.
menu, c = _replace_once(
    menu,
    '"trigger.hardware.mirror-display-on": {"icon":"\U000f0379","label":"Display Mirroring On",',
    '"trigger.hardware.mirror-display-on": {"icon":"\U000f0379","label":"Mirror Display On",',
    "menu jsonc mirror-display-on label")
changed.append(c) if c else None
menu, c = _replace_once(
    menu,
    '"trigger.hardware.mirror-display-off": {"icon":"\U000f0379","label":"Display Mirroring Off",',
    '"trigger.hardware.mirror-display-off": {"icon":"\U000f0379","label":"Mirror Display Off",',
    "menu jsonc mirror-display-off label")
changed.append(c) if c else None
# Hybrid rows: label + description + when-condition flip (Hybrid -> Integrated).
menu, c = _replace_once(
    menu,
    '"trigger.hardware.hybrid-gpu-on": {"icon":"\uec19","label":"Switch to Hybrid GPU","when":"hexciri-hw-hybrid-gpu && ! grep -q \'\\"mode\\": \\"Hybrid\\"\' /etc/supergfxd.conf",',
    '"trigger.hardware.hybrid-gpu-on": {"icon":"\uec19","label":"Switch to dGPU","description":"Enable hybrid dedicated GPU","when":"hexciri-hw-hybrid-gpu && grep -q \'\\"mode\\": \\"Integrated\\"\' /etc/supergfxd.conf",',
    "menu jsonc hybrid-gpu-on row")
changed.append(c) if c else None
menu, c = _replace_once(
    menu,
    '"trigger.hardware.hybrid-gpu-off": {"icon":"\uec19","label":"Switch to Integrated GPU","when":"hexciri-hw-hybrid-gpu && grep -q \'\\"mode\\": \\"Hybrid\\"\' /etc/supergfxd.conf",',
    '"trigger.hardware.hybrid-gpu-off": {"icon":"\uec19","label":"Switch to iGPU","description":"Use integrated GPU only","when":"hexciri-hw-hybrid-gpu && ! grep -q \'\\"mode\\": \\"Integrated\\"\' /etc/supergfxd.conf",',
    "menu jsonc hybrid-gpu-off row")
changed.append(c) if c else None

# The fork's menu must still parse exactly like the shell parses it
# (patch 02's check: stripJsonc drops full-line // comments and trailing
# commas, then JSON.parse; ONE bad row empties the whole menu).
stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', menu, flags=re.M)
stripped = re.sub(r',(\s*[}\]])', r'\1', stripped)
try:
    parsed = json.loads(stripped)
except Exception as e:
    _die("menu jsonc does not parse after the label edit, shell would show an empty menu: %s" % e)
for key, label in (("trigger.hardware.mirror-display-on", "Mirror Display On"),
                   ("trigger.hardware.mirror-display-off", "Mirror Display Off"),
                   ("trigger.hardware.hybrid-gpu-on", "Switch to dGPU"),
                   ("trigger.hardware.hybrid-gpu-off", "Switch to iGPU")):
    if parsed.get(key, {}).get("label") != label:
        _die("menu jsonc lost the %s label after the edit" % key)
if parsed["trigger.hardware.hybrid-gpu-on"].get("description") != "Enable hybrid dedicated GPU":
    _die("menu jsonc lost the hybrid-gpu-on description after the edit")
if parsed["trigger.hardware.hybrid-gpu-off"].get("description") != "Use integrated GPU only":
    _die("menu jsonc lost the hybrid-gpu-off description after the edit")
if "Switch to Hybrid GPU" in menu or "Switch to Integrated GPU" in menu:
    _die("old GPU labels survive in the menu jsonc after the edit")
if "Display Mirroring On" in menu or "Display Mirroring Off" in menu:
    _die("old mirroring labels survive in the menu jsonc after the edit")
if '"mode": "Hybrid"' in menu:
    _die("old Hybrid-mode when-condition survives in the menu jsonc after the edit")

if any(changed):
    with open(root + "/" + menu_rel, "w", encoding="utf-8") as f:
        f.write(menu)
    print("patched: hardware labels shortened in %s (PR #20425)" % menu_rel)

# --- 2. default/i18n/en/menu.json: the same four labels ---
i18n_rel = "default/i18n/en/menu.json"
try:
    with open(root + "/" + i18n_rel, encoding="utf-8") as f:
        i18n = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot shorten the i18n hardware labels" % i18n_rel)

i18n_changed = False
for old, new, what in (
    ('  "trigger.hardware.mirror-display-on": {\n    "label": "Display Mirroring On"\n  },',
     '  "trigger.hardware.mirror-display-on": {\n    "label": "Mirror Display On"\n  },',
     "i18n mirror-display-on label"),
    ('  "trigger.hardware.mirror-display-off": {\n    "label": "Display Mirroring Off"\n  },',
     '  "trigger.hardware.mirror-display-off": {\n    "label": "Mirror Display Off"\n  },',
     "i18n mirror-display-off label"),
    ('  "trigger.hardware.hybrid-gpu-on": {\n    "label": "Switch to Hybrid GPU"\n  },',
     '  "trigger.hardware.hybrid-gpu-on": {\n    "label": "Switch to dGPU",\n    "description": "Enable hybrid dedicated GPU"\n  },',
     "i18n hybrid-gpu-on label"),
    ('  "trigger.hardware.hybrid-gpu-off": {\n    "label": "Switch to Integrated GPU"\n  },',
     '  "trigger.hardware.hybrid-gpu-off": {\n    "label": "Switch to iGPU",\n    "description": "Use integrated GPU only"\n  },',
     "i18n hybrid-gpu-off label"),
):
    i18n, c = _replace_once(i18n, old, new, what)
    i18n_changed = i18n_changed or c

try:
    i18n_parsed = json.loads(i18n)
except Exception as e:
    _die("i18n en/menu.json does not parse after the label edit: %s" % e)
for key, label in (("trigger.hardware.mirror-display-on", "Mirror Display On"),
                   ("trigger.hardware.mirror-display-off", "Mirror Display Off"),
                   ("trigger.hardware.hybrid-gpu-on", "Switch to dGPU"),
                   ("trigger.hardware.hybrid-gpu-off", "Switch to iGPU")):
    if i18n_parsed.get(key, {}).get("label") != label:
        _die("i18n en/menu.json lost the %s label after the edit" % key)
if "Switch to Hybrid GPU" in i18n or "Switch to Integrated GPU" in i18n:
    _die("old GPU labels survive in i18n en/menu.json after the edit")
if "Display Mirroring On" in i18n or "Display Mirroring Off" in i18n:
    _die("old mirroring labels survive in i18n en/menu.json after the edit")

if i18n_changed:
    with open(root + "/" + i18n_rel, "w", encoding="utf-8") as f:
        f.write(i18n)
    print("patched: hardware labels shortened in %s (PR #20425)" % i18n_rel)

if not any(changed) and not i18n_changed:
    print("hardware menu labels already present, skipping")
