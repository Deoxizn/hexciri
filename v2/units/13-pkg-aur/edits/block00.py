import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    ("bin/hexciri-install-gaming-heroic",
     "hexciri-pkg-add heroic-games-launcher-bin",
     "hexciri-pkg-aur-add heroic-games-launcher-bin",
     "heroic: heroic-games-launcher-bin -> pkg-aur-add"),
    ("bin/hexciri-install-service-1password",
     "hexciri-pkg-add 1password 1password-cli",
     "hexciri-pkg-aur-add 1password 1password-cli",
     "1password: 1password + 1password-cli -> pkg-aur-add"),
    ("bin/hexciri-default-editor",
     "cursor) hexciri-pkg-add cursor-bin ;;",
     "cursor) hexciri-pkg-aur-add cursor-bin ;;",
     "default-editor: cursor-bin -> pkg-aur-add"),
    ("bin/hexciri-default-editor",
     "sublime_text) hexciri-pkg-add sublime-text-4 ;;",
     "sublime_text) hexciri-pkg-aur-add sublime-text-4 ;;",
     "default-editor: sublime-text-4 -> pkg-aur-add"),
    ("bin/hexciri-install-editor-vscode",
     "hexciri-pkg-add visual-studio-code-bin",
     "hexciri-pkg-aur-add visual-studio-code-bin",
     "vscode: visual-studio-code-bin -> pkg-aur-add"),
    ("bin/hexciri-install-service-nordvpn",
     "hexciri-pkg-add nordvpn-bin",
     "hexciri-pkg-aur-add nordvpn-bin",
     "nordvpn: nordvpn-bin -> pkg-aur-add"),
    ("bin/hexciri-install-dictation-hex",
     "hexciri-pkg-add hex-bin",
     "hexciri-pkg-aur-add hex-bin",
     "dictation-hex: hex-bin -> pkg-aur-add"),
    ("bin/hexciri-install-ai-chatgpt",
     "hexciri-pkg-add openai-codex-desktop",
     "hexciri-pkg-aur-add openai-codex-desktop",
     "ai-chatgpt: openai-codex-desktop -> pkg-aur-add"),
    ("bin/hexciri-install-ai-claude",
     "hexciri-pkg-add claude-desktop",
     "hexciri-pkg-aur-add claude-desktop",
     "ai-claude: claude-desktop -> pkg-aur-add"),
    ("bin/hexciri-install-browser",
     "  hexciri-pkg-add google-chrome",
     "  hexciri-pkg-aur-add google-chrome",
     "browser: google-chrome -> pkg-aur-add (Edge/Brave/Zen already aur)"),
    ("bin/hexciri-install-dev-env",
     "  hexciri-pkg-add symfony-cli",
     "  hexciri-pkg-aur-add symfony-cli",
     "dev-env: symfony-cli -> pkg-aur-add"),
    ("bin/hexciri-device-gpu-hybrid",
     "  hexciri-pkg-add supergfxctl",
     "  hexciri-pkg-aur-add supergfxctl",
     "gpu-hybrid: supergfxctl -> pkg-aur-add"),
    ("bin/hexciri-install-gaming-xbox-controllers",
     "hexciri-pkg-add xpadneo-dkms",
     "hexciri-pkg-aur-add xpadneo-dkms",
     "xbox-controllers: xpadneo-dkms -> pkg-aur-add"),
    # Split: repo half stays, AUR half moves.
    ("bin/hexciri-install-service-dropbox",
     "hexciri-pkg-add dropbox dropbox-cli libappindicator python-gpgme",
     "hexciri-pkg-add libappindicator python-gpgme\nhexciri-pkg-aur-add dropbox dropbox-cli",
     "dropbox: repo deps stay pkg-add, dropbox + dropbox-cli -> pkg-aur-add"),
    ("bin/hexciri-install-dictation-voxtype",
     "    hexciri-pkg-add wtype voxtype-bin",
     "    hexciri-pkg-add wtype\n    hexciri-pkg-aur-add voxtype-bin",
     "voxtype: wtype stays pkg-add, voxtype-bin -> pkg-aur-add"),
    # RetroArch: the -git cores are AUR-only, so they leave the pacman
    # call entirely; the repo cores keep the original call.
    ("bin/hexciri-install-gaming-retroarch",
     r"""  libretro-yabause \
  libretro-cap32-git libretro-fbneo-git libretro-uae-git \
  libretro-vice-x128-git libretro-vice-x64-git libretro-vice-x64dtv-git libretro-vice-x64sc-git \
  libretro-vice-xcbm2-git libretro-vice-xcbm5x0-git libretro-vice-xpet-git \
  libretro-vice-xplus4-git libretro-vice-xscpu64-git libretro-vice-xvic-git \
  libretro-database-git \
  retroarch-joypad-autoconfig-git""",
     r"""  libretro-yabause

# The -git cores live only in the AUR (pacman repos carry no -git
# packages), so they get their own yay call instead of failing the
# whole pacman transaction the way the single mixed call did.
hexciri-pkg-aur-add \
  libretro-cap32-git libretro-fbneo-git libretro-uae-git \
  libretro-vice-x128-git libretro-vice-x64-git libretro-vice-x64dtv-git libretro-vice-x64sc-git \
  libretro-vice-xcbm2-git libretro-vice-xcbm5x0-git libretro-vice-xpet-git \
  libretro-vice-xplus4-git libretro-vice-xscpu64-git libretro-vice-xvic-git \
  libretro-database-git \
  retroarch-joypad-autoconfig-git""",
     "retroarch: 15 -git cores -> pkg-aur-add, repo cores stay pkg-add"),
    # Generic installers: package names come from callers, so try the
    # repo first and fall back to the AUR. yay installs repo packages
    # too, so a mixed list still lands whole on the fallback.
    ("bin/hexciri-install-and-launch",
     '"echo ${install_message}; hexciri-pkg-add ${packages_arg} && (setsid uwsm-app -- gtk-launch ${desktop_id_arg} >/dev/null 2>&1 &)"',
     '"echo ${install_message}; (hexciri-pkg-add ${packages_arg} || hexciri-pkg-aur-add ${packages_arg}) && (setsid uwsm-app -- gtk-launch ${desktop_id_arg} >/dev/null 2>&1 &)"',
     "install-and-launch: repo-then-AUR fallback (caller-supplied names)"),
    ("bin/hexciri-install-app",
     '"echo ${install_message}; hexciri-pkg-add ${packages_arg}"',
     '"echo ${install_message}; hexciri-pkg-add ${packages_arg} || hexciri-pkg-aur-add ${packages_arg}"',
     "install-app: repo-then-AUR fallback (caller-supplied names)"),
    ("bin/hexciri-install-font",
     '"echo ${install_message}; hexciri-pkg-add ${package_arg} && sleep 2 && hexciri-font-set ${family_arg}"',
     '"echo ${install_message}; (hexciri-pkg-add ${package_arg} || hexciri-pkg-aur-add ${package_arg}) && sleep 2 && hexciri-font-set ${family_arg}"',
     "install-font: repo-then-AUR fallback (caller-supplied names)"),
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

for label in changed:
    print("patched: %s" % label)
print("pkg-aur patch: %d file edits applied" % len(changed))
