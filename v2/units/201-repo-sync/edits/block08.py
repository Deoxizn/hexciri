#!/usr/bin/env python3
"""Unit 201 block08: drop all VM panel/bins/i18n/menu leftovers (2027-01-02).

Devi does not use VMs (Docker lives on the server), so the omarchy.vm bar
panel and the old Windows VM plumbing are removed from the fork tree even if
a future upstream snapshot ships them again. The pinned snapshot already
lacks panels/vm and the vm CLI, so this block removes the residual Windows VM
CLI group and i18n strings and guards the tree against reintroduction.
"""
import json
import re
import shutil
import sys
from pathlib import Path

fork = Path(sys.argv[1])
removed = []

# 1. Remove any VM panel directory and VM-management bins if upstream grows them.
panel_dir = fork / "shell/plugins/panels/vm"
if panel_dir.exists():
    shutil.rmtree(panel_dir)
    removed.append("shell/plugins/panels/vm")

bin_dir = fork / "bin"
if bin_dir.is_dir():
    for name in ("hexciri-vm", "hexciri-windows-vm", "hexciri-hw-vm"):
        target = bin_dir / name
        if target.exists() or target.is_symlink():
            target.unlink()
            removed.append(f"bin/{name}")

router = fork / "bin/hexciri"
if router.is_file():
    raw = router.read_text(encoding="utf-8")
    line = 'GROUP_DESCRIPTIONS[windows]="Windows VM management"\n'
    if line in raw:
        router.write_text(raw.replace(line, "", 1), encoding="utf-8")
        print("patched: bin/hexciri drops the windows VM command group")
        removed.append("bin/hexciri GROUP_DESCRIPTIONS[windows]")

# 2. Remove Windows VM and vm-panel i18n keys from every locale, plus stale
# translation-manifest entries. JSON must remain valid.
vm_key = re.compile(r'^\s*"(?:windowsVm\.|vm\.|ownerSetup\.tip\.windows")')
for path in sorted((fork / "default/i18n").glob("*/*.json")):
    if path.name == "translation-manifest.json":
        continue
    if path.parent.name == "en" and path.name not in ("cli.json", "shell.json"):
        pass
    try:
        raw = path.read_text(encoding="utf-8")
    except OSError:
        continue
    lines = raw.splitlines(keepends=True)
    kept = [line for line in lines if not vm_key.match(line)]
    if len(kept) == len(lines):
        continue
    new = "".join(kept)
    json.loads(new)
    path.write_text(new, encoding="utf-8")
    print(f"patched: {path.relative_to(fork)} drops VM i18n keys")
    removed.append(str(path.relative_to(fork)))

manifest_path = fork / "default/i18n/translation-manifest.json"
if manifest_path.is_file():
    raw = manifest_path.read_text(encoding="utf-8")
    kept = [
        line
        for line in raw.splitlines(keepends=True)
        if not re.search(
            r'"(?:cli:windowsVm\.|cli:ownerSetup\.tip\.windows|shell:vm\.|manual:28-windows-vm\.md)',
            line,
        )
    ]
    if len(kept) != len(raw.splitlines(keepends=True)):
        new = "".join(kept)
        json.loads(new)
        manifest_path.write_text(new, encoding="utf-8")
        print("patched: default/i18n/translation-manifest.json drops VM entries")
        removed.append("default/i18n/translation-manifest.json")

# 2b. Drop the removed Windows VM tip from the first-run owner script.
provision_owner = fork / "bin/hexciri-provision-owner"
if provision_owner.is_file():
    raw = provision_owner.read_text(encoding="utf-8")
    kept = [line for line in raw.splitlines(keepends=True) if "ownerSetup.tip.windows" not in line]
    if len(kept) != len(raw.splitlines(keepends=True)):
        provision_owner.write_text("".join(kept), encoding="utf-8")
        print("patched: bin/hexciri-provision-owner drops the Windows VM tip")
        removed.append("bin/hexciri-provision-owner")

# 3. Remove dead VM menu rows from the menu jsonc.
menu_path = fork / "default/hexciri/hexciri-menu.jsonc"
if menu_path.is_file():
    raw = menu_path.read_text(encoding="utf-8")
    kept = [
        line
        for line in raw.splitlines(keepends=True)
        if not re.search(
            r'"(?:install\.windows|remove\.windows)"|hexciri-windows-vm|omarchy-windows-vm|omamox',
            line,
        )
    ]
    if len(kept) != len(raw.splitlines(keepends=True)):
        new = "".join(kept)
        stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', new, flags=re.M)
        stripped = re.sub(r',(\s*[\}\]])', r'\1', stripped)
        json.loads(stripped)
        menu_path.write_text(new, encoding="utf-8")
        print("patched: default/hexciri/hexciri-menu.jsonc drops VM rows")
        removed.append("default/hexciri/hexciri-menu.jsonc")

# 4. Prove the fork tree has no VM-panel/CLI/i18n leftovers.
pattern = re.compile(
    r'panels/vm|hexciri-vm(?:[^a-z0-9-]|$)|hexciri-windows-vm|'
    r'windowsVm|omamox|ownerSetup\.tip\.windows|manual:28-windows-vm\.md'
)
hits = []
for path in fork.rglob("*"):
    if not path.is_file() or path.is_symlink():
        continue
    if "__pycache__" in path.parts:
        continue
    try:
        text = path.read_text(encoding="utf-8")
    except (UnicodeDecodeError, OSError):
        continue
    if pattern.search(text):
        hits.append(str(path.relative_to(fork)))
if hits:
    raise SystemExit("VM leftovers remain in fork: " + ", ".join(hits[:20]))

if removed:
    print("patched: VM panel/bins/i18n/menu leftovers removed (%d entries)" % len(removed))
else:
    print("VM panel/bins/i18n/menu cleanup: already absent, skipping")
