#!/usr/bin/env python3
"""Unit 201 block09: remove VM leftovers from install.sh and clean late machines.

Placement replaces /usr/share/hexciri, but stale ~/.local/bin VM symlinks and
hexciri.vm entries in a user's shell.json from an older machine would survive.
Strip the old installer references too so the tree has no dangling VM rows.
"""
import os
import sys
from pathlib import Path

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("vm cleanup: INSTALLER_DIR is required")
path = Path(installer_dir) / "install.sh"
raw = path.read_text(encoding="utf-8")

MARKER = "# 2027-01-02: remove stale VM panel/CLI leftovers on late machines"
changed = False


def replace(old: str, new: str, label: str) -> None:
    global raw, changed
    if new in raw:
        return
    if raw.count(old) != 1:
        raise SystemExit(f"vm cleanup: anchor {label} occurs {raw.count(old)} times, want 1")
    raw = raw.replace(old, new, 1)
    changed = True
    print(f"patched: install.sh {label}")


# Installer comments and dead-row guards no longer describe a Windows VM target.
replace(
    """      # Deliberately still NOT included: install-ai-herdr (Herdr stays
      # removed, standing decision: its installer curls
      # releases.herdr.dev and its theme/autostart bits are Omarchy-side),
      # install-windows-vm, install-preinstalls,
      # install-docker-dbs (Docker out), channel-*, mirror-*, keyring-*,
      # upgrade-* (Omarchy repo machinery, out of the shell-only Phase 1
      # scope), and windows-vm (Docker/KVM VM manager, needs Docker).
      # windows-key (patch 74) is listed BARE in is_allowed_bin, next to
      # disk-speedtest: the bare name admits only the firmware key printer.
      # A windows-* glob would also admit windows-vm above, so it must
      # never be used; patch 74 dies if such a glob ever appears.
""",
    """      # Deliberately still NOT included: install-ai-herdr (Herdr stays
      # removed, standing decision: its installer curls
      # releases.herdr.dev and its theme/autostart bits are Omarchy-side),
      # install-preinstalls, install-docker-dbs (Docker out), channel-*,
      # mirror-*, keyring-*, and upgrade-* (Omarchy repo machinery, out of
      # the shell-only Phase 1 scope).
      # windows-key (patch 74) is listed BARE in is_allowed_bin, next to
      # disk-speedtest: the bare name admits only the firmware key printer.
      # A windows-* glob must never be used; patch 74 dies if one appears.
""",
    "install allowlist VM comment",
)

replace(
    """      # Not commands, so do not warn for them: hexciri-weather is a CLI
      # group (its subcommands are weather-icon/location/status),
      # hexciri-tzupdate and hexciri-wheel are sudoers filenames in
      # comments, hexciri-webapp-handler bare is a regex pattern in the
      # menu jsonc (real handlers are -hey/-zoom), hexciri-windows-vm
      # is the Docker/KVM VM manager, out of Phase 1 scope.
""",
    """      # Not commands, so do not warn for them: hexciri-weather is a CLI
      # group (its subcommands are weather-icon/location/status),
      # hexciri-tzupdate and hexciri-wheel are sudoers filenames in
      # comments, and hexciri-webapp-handler bare is a regex pattern in the
      # menu jsonc (real handlers are -hey/-zoom).
""",
    "cmd-scan VM comment",
)

replace(
    "      hexciri-weather | hexciri-tzupdate | hexciri-wheel | hexciri-webapp-handler | hexciri-windows-vm) continue ;;\n",
    "      hexciri-weather | hexciri-tzupdate | hexciri-wheel | hexciri-webapp-handler) continue ;;\n",
    "cmd-scan VM exception",
)

replace(
    """for _dead in '"install.ai.herdr"' '"install.windows"' '"install.preinstalls"' '"install.development.docker-dbs"' '"install.editor.emacs"' '"remove.windows"' '"remove.preinstalls"' '"remove.factory-reset"' '"remove.security.sudoless-docker"' '"update.channel' '"update.omarchy"' '"learn.herdr-keybindings"' '"learn.neovim"' '"learn.community"' '"setup.default.editor.neovim"' '"setup.security.sudoless-docker"' '"appearance.unlock"'; do
""",
    """for _dead in '"install.ai.herdr"' '"install.preinstalls"' '"install.development.docker-dbs"' '"install.editor.emacs"' '"remove.preinstalls"' '"remove.factory-reset"' '"remove.security.sudoless-docker"' '"update.channel' '"update.omarchy"' '"learn.herdr-keybindings"' '"learn.neovim"' '"learn.community"' '"setup.default.editor.neovim"' '"setup.security.sudoless-docker"' '"appearance.unlock"'; do
""",
    "dead menu row VM guards",
)

# Late-machine cleanup: drop stale ~/.local/bin and /usr/local/bin VM links,
# old Windows VM desktop entry, and hexciri.vm widgets from shell.json.
cleanup = '''# 2027-01-02: remove stale VM panel/CLI leftovers on late machines
for _stale_vm in "$HOME/.local/bin/hexciri-vm" "$HOME/.local/bin/hexciri-vm-"* \\
  "$HOME/.local/bin/hexciri-windows-vm" "$HOME/.local/bin/hexciri-hw-vm"; do
  if [ -L "$_stale_vm" ]; then
    rm -f "$_stale_vm" && info "Removed stale VM link: $_stale_vm"
  fi
done
unset _stale_vm
for _stale_vm_root in /usr/local/bin/hexciri-vm /usr/local/bin/hexciri-vm-* \\
  /usr/local/bin/hexciri-windows-vm /usr/local/bin/hexciri-hw-vm; do
  if [ -L "$_stale_vm_root" ]; then
    sudo rm -f "$_stale_vm_root" 2>/dev/null || true
  fi
done
unset _stale_vm_root
rm -f "$HOME/.local/share/applications/windows-vm.desktop" 2>/dev/null || true
if [ -f "$HOME/.config/hexciri/shell.json" ]; then
  python3 - "$HOME/.config/hexciri/shell.json" <<'PYEOF' || true
import json, sys
path = sys.argv[1]
try:
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
except Exception:
    sys.exit(0)
dead = {"hexciri.vm", "omarchy.vm"}
changed = False
def clean(node):
    global changed
    if isinstance(node, list):
        out = []
        for item in node:
            if isinstance(item, dict) and str(item.get("id", "")) in dead:
                changed = True
                continue
            clean(item)
            out.append(item)
        node[:] = out
    elif isinstance(node, dict):
        for value in node.values():
            clean(value)
clean(data)
disabled = data.get("disabledPlugins") if isinstance(data, dict) else None
if isinstance(disabled, list):
    kept = [x for x in disabled if x not in dead]
    if len(kept) != len(disabled):
        data["disabledPlugins"] = kept
        changed = True
if changed:
    with open(path, "w", encoding="utf-8") as f:
        json.dump(data, f, indent=2, ensure_ascii=False)
        f.write("\\n")
    print("Removed stale VM panel entries from shell.json")
PYEOF
fi
'''

anchor = '''ln -sf "$HEXCIRI_PATH/bin/hexciri" "$HOME/.local/bin/hexciri"
info "Linked: ~/.local/bin/hexciri (bare dispatcher, the hexciri-* glob never matches it)"
'''
if MARKER not in raw:
    if raw.count(anchor) != 1:
        raise SystemExit(f"vm cleanup: shell.json cleanup anchor occurs {raw.count(anchor)} times, want 1")
    raw = raw.replace(anchor, anchor + cleanup, 1)
    changed = True
    print("patched: install.sh late-machine VM cleanup step")

if changed:
    path.write_text(raw, encoding="utf-8")
else:
    print("install.sh VM cleanup: already present, skipping")
