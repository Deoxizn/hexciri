#!/usr/bin/env python3
"""Unit 02 block04: Add Install > Style > Font > Maple Mono NF row backed by [hexciri].

Uses hexciri-install-font so maplemono-nf installs directly from the [hexciri]
pacman repository instead of requiring an AUR build. Leaves the existing
install.style.font.maple (Maple Mono CN, separate CJK font) row intact.
"""
import json
import re
import sys
from pathlib import Path

fork = Path(sys.argv[1])

menu_path = fork / "default/hexciri/hexciri-menu.jsonc"
menu_lines = menu_path.read_text(encoding="utf-8").splitlines()
row_key = '"install.style.font.maple-nf"'
# Use --ask=4 narrowly on maplemono-nf when replacing legacy AUR names
# (maplemono-nf-unhinted / maple-mono-nf / maple-mono-nf-unhinted): plain
# `pacman -S --needed --noconfirm` answers [y/N] with N and fails.
maple_nf_action = (
    "hexciri-launch-floating-terminal-with-presentation "
    "'echo Installing Maple Mono NF...; "
    "sudo pacman -S --needed --noconfirm --ask=4 maplemono-nf "
    "&& sleep 2 && hexciri-font-set \"Maple Mono NF\"'"
)
new_row = (
    '  "install.style.font.maple-nf": '
    '{"icon":"\ue659","label":"Maple Mono NF",'
    '"action":' + json.dumps(maple_nf_action, ensure_ascii=False) + '},'
)

if any(row_key in line for line in menu_lines):
    print("menu maple-nf row already present, skipping")
else:
    out = []
    inserted = False
    for line in menu_lines:
        out.append(line)
        if '"install.style.font.iosevka"' in line:
            out.append(new_row)
            inserted = True
    if not inserted:
        raise SystemExit("install.style.font.iosevka row not found; cannot insert maple-nf row")
    menu_path.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("patched: default/hexciri/hexciri-menu.jsonc (maple-nf row from [hexciri])")

# Validate menu jsonc parses cleanly (matches unit 02 invariant).
raw = "\n".join(
    line for line in menu_path.read_text(encoding="utf-8").splitlines()
    if not line.lstrip().startswith("//")
)
raw = re.sub(r",(\s*[}\]])", r"\1", raw)
parsed = json.loads(raw)
if "maplemono-nf" not in parsed.get("install.style.font.maple-nf", {}).get("action", "") or "--ask=4" not in parsed.get("install.style.font.maple-nf", {}).get("action", ""):
    raise SystemExit("menu maple-nf row action failed round-trip check")

i18n_path = fork / "default/i18n/en/menu.json"
i18n_lines = i18n_path.read_text(encoding="utf-8").splitlines()
if any(row_key in line for line in i18n_lines):
    print("i18n maple-nf label already present, skipping")
else:
    out = []
    inserted = False
    i = 0
    while i < len(i18n_lines):
        out.append(i18n_lines[i])
        if '"install.style.font.iosevka"' in i18n_lines[i]:
            while i + 1 < len(i18n_lines):
                i += 1
                out.append(i18n_lines[i])
                if i18n_lines[i].strip().startswith("}"):
                    break
            out.extend([
                '  "install.style.font.maple-nf": {',
                '    "label": "Maple Mono NF"',
                '  },',
            ])
            inserted = True
        i += 1
    if not inserted:
        raise SystemExit("i18n install.style.font.iosevka entry not found")
    i18n_path.write_text("\n".join(out) + "\n", encoding="utf-8")
    print("patched: default/i18n/en/menu.json (maple-nf label)")

json.loads(i18n_path.read_text(encoding="utf-8"))
