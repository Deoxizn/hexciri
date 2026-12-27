import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("ERROR: INSTALLER_DIR is required for unit 232 installer edits")
path = os.path.join(installer_dir, "install.sh")
with open(path, encoding="utf-8") as f:
    s = f.read()


def edit(old, new, marker, label):
    global s
    if marker in s or new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        sys.exit("ERROR: install.sh anchor occurs %d times, want 1: %s" % (s.count(old), label))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)


# 1. The cursor renderer needs python-cairo at runtime. The fork pin's base
#    package list dropped it; install it explicitly before anything draws.
edit(
    "# --- Quickshell ---\n",
    "# --- Cursor renderer (unit 232) ---\n"
    "# Theme cursors are vector templates rendered to Xcursor themes with\n"
    "# python-cairo + Rsvg (python-gobject/librsvg are in CORE_PKGS). Add the\n"
    "# cairo bindings here so a fresh install can draw them.\n"
    "step \"Installing cursor renderer dependency (python-cairo)\"\n"
    "run_pacman \"Cursor renderer\" -S --needed --noconfirm python-cairo || warn \"python-cairo install failed; themed cursors stay unavailable until installed (sudo pacman -S python-cairo)\"\n\n"
    "# --- Quickshell ---\n",
    "step \"Installing cursor renderer dependency (python-cairo)\"",
    "installer: python-cairo dependency",
)

# 2. Seed Kite for a brand-new account only, exactly like upstream Omarchy 4:
#    an existing account keeps its cursor (theme-set-cursors adopts a lone
#    legacy ~/.icons theme when there is no choice yet).
edit(
    '_theme_skip=0\n'
    '_theme_state_helper=""\n',
    '# Unit 232: a fresh account starts on the themed Kite cursor set. Existing\n'
    '# accounts keep their own cursor; hexciri-theme-set-cursors adopts a single\n'
    '# legacy ~/.icons theme on its first run instead.\n'
    'if [ ! -s "$HOME/.local/state/hexciri/current/theme.name" ] && [ ! -e "$HOME/.local/state/hexciri/current/cursors.name" ]; then\n'
    '  mkdir -p "$HOME/.local/state/hexciri/current"\n'
    '  printf \'kite\\n\' > "$HOME/.local/state/hexciri/current/cursors.name"\n'
    'fi\n'
    '_theme_skip=0\n'
    '_theme_state_helper=""\n',
    "# Unit 232: a fresh account starts on the themed Kite cursor set.",
    "installer: seed Kite cursor for new accounts",
)

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
