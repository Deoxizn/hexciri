import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("ERROR: INSTALLER_DIR is required for unit 232 installer edits")
path = os.path.join(installer_dir, "install.sh")
with open(path, encoding="utf-8") as f:
    s = f.read()

NEW_MARKER = "# Unit 232: cursor renderer dependency (runs on re-apply too)"
if NEW_MARKER in s:
    print("installer cursor dependency step: already present, skipping")
    sys.exit(0)

# Remove an early-install copy from the first draft if present.
OLD_EARLY = (
    "# --- Cursor renderer (unit 232) ---\n"
    "# Theme cursors are vector templates rendered to Xcursor themes with\n"
    "# python-cairo + Rsvg (python-gobject/librsvg are in CORE_PKGS). Add the\n"
    "# cairo bindings here so a fresh install can draw them.\n"
    "step \"Installing cursor renderer dependency (python-cairo)\"\n"
    "run_pacman \"Cursor renderer\" -S --needed --noconfirm python-cairo || warn \"python-cairo install failed; themed cursors stay unavailable until installed (sudo pacman -S python-cairo)\"\n\n"
)
if OLD_EARLY in s:
    s = s.replace(OLD_EARLY, "", 1)

# 1. The cursor renderer needs python-cairo at runtime. The fork pin's base
#    package list dropped it; install it inside the fork+placement guard so
#    both a full install and an update --re-apply get it.
ANCHOR = "fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n"
BLOCK = '''# Unit 232: cursor renderer dependency (runs on re-apply too)
# Theme cursors are vector templates rendered to Xcursor themes with
# python-cairo + Rsvg (python-gobject/librsvg are in CORE_PKGS). Add the
# cairo bindings before the rendered tree is used.
step "Installing cursor renderer dependency (python-cairo)"
run_pacman "Cursor renderer" -S --needed --noconfirm python-cairo || warn "python-cairo install failed; themed cursors stay unavailable until installed (sudo pacman -S python-cairo)"

'''
if s.count(ANCHOR) != 1:
    sys.exit("ERROR: install.sh placement-guard anchor occurs %d times, want 1" % s.count(ANCHOR))
s = s.replace(ANCHOR, BLOCK + ANCHOR, 1)

# 2. Seed Kite for a brand-new account only, exactly like upstream Omarchy 4:
#    an existing account keeps its cursor (theme-set-cursors adopts a lone
#    legacy ~/.icons theme when there is no choice yet).
SEED_MARKER = "# Unit 232: a fresh account starts on the themed Kite cursor set."
if SEED_MARKER not in s:
    SEED_OLD = (
        '_theme_skip=0\n'
        '_theme_state_helper=""\n'
    )
    SEED_NEW = (
        SEED_MARKER + '\n'
        '# Existing accounts keep their own cursor; hexciri-theme-set-cursors adopts\n'
        '# a single legacy ~/.icons theme on its first run instead.\n'
        'if [ ! -s "$HOME/.local/state/hexciri/current/theme.name" ] && [ ! -e "$HOME/.local/state/hexciri/current/cursors.name" ]; then\n'
        '  mkdir -p "$HOME/.local/state/hexciri/current"\n'
        '  printf \'kite\\n\' > "$HOME/.local/state/hexciri/current/cursors.name"\n'
        'fi\n'
        '_theme_skip=0\n'
        '_theme_state_helper=""\n'
    )
    if s.count(SEED_OLD) != 1:
        sys.exit("ERROR: install.sh theme-skip anchor occurs %d times, want 1" % s.count(SEED_OLD))
    s = s.replace(SEED_OLD, SEED_NEW, 1)
    print("patched: installer seeds Kite cursor for new accounts")
else:
    print("installer Kite cursor seed: already present, skipping")

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: install.sh installs python-cairo in the re-apply path")
