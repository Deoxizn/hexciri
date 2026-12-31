#!/usr/bin/env python3
"""Unit 86 block04: Upstream #26047 — preserve custom policies when removing Brave or Brave Origin."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-remove-browser"
raw = p.read_text(encoding="utf-8")

sentinel = "drop_brave_package()"
if sentinel in raw:
    print("bin/hexciri-remove-browser: already patched (#26047), skipping")
    sys.exit(0)

helper_anchor = "case $1 in\n"
helper = '''drop_brave_package() {
  local package=$1
  local sibling=$2

  # Both read the same policies, so they stay for as long as either does.
  # Remove only Hexciri-owned files so administrator settings under /etc/brave survive.
  "${HEXCIRI_SUDO:-sudo}" bash -ec '
    hexciri-pkg-drop "$1"
    hexciri-pkg-present "$2" && exit 0
    policies=/etc/brave/policies
    [[ -L /etc/brave || -L $policies ]] && exit 0
    if [[ -d $policies/managed && ! -L $policies/managed ]]; then
      rm -f "$policies/managed/"{color.json,hexciri.json,hexciri-low-memory.json}
    fi
    if [[ -d $policies/recommended && ! -L $policies/recommended ]]; then
      rm -f "$policies/recommended/hexciri.json"
    fi
  ' _ "$package" "$sibling"
}

'''

brave_old = '''brave)
  echo "Removing Brave..."
  set_fallback_default_browser brave-browser.desktop
  hexciri-pkg-drop brave-bin
  rm -f ~/.config/brave-flags.conf

  if hexciri-pkg-missing brave-origin-bin; then
    sudo rm -rf /etc/brave
  fi
  ;;
brave-origin)
  echo "Removing Brave Origin..."
  set_fallback_default_browser brave-origin.desktop
  hexciri-pkg-drop brave-origin-bin
  rm -f ~/.config/brave-origin-flags.conf

  if hexciri-pkg-missing brave-bin; then
    sudo rm -rf /etc/brave
  fi
  ;;'''

brave_new = '''brave)
  echo "Removing Brave..."
  drop_brave_package brave-bin brave-origin-bin || exit
  set_fallback_default_browser brave-browser.desktop
  rm -f ~/.config/brave-flags.conf
  ;;
brave-origin)
  echo "Removing Brave Origin..."
  drop_brave_package brave-origin-bin brave-bin || exit
  set_fallback_default_browser brave-origin.desktop
  rm -f ~/.config/brave-origin-flags.conf
  ;;'''

if raw.count(helper_anchor) != 1:
    raise SystemExit(f"hexciri-remove-browser: expected 1 match for case anchor, got {raw.count(helper_anchor)}")
if raw.count(brave_old) != 1:
    raise SystemExit(f"hexciri-remove-browser: expected 1 match for brave cases, got {raw.count(brave_old)}")

raw = raw.replace(helper_anchor, helper + helper_anchor, 1)
raw = raw.replace(brave_old, brave_new, 1)
p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-remove-browser (#26047)")
