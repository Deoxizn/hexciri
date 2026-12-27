import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("ERROR: INSTALLER_DIR is required for unit 07 installer edits")
path = os.path.join(installer_dir, "install.sh")
with open(path, encoding="utf-8") as f:
    s = f.read()

MARKER = 'step "Installing Yaru icon theme (theme icons.theme, AUR, best-effort)"'
if MARKER in s:
    print("installer Yaru icon theme step: already present, skipping")
    sys.exit(0)

OLD = (
    '  warn "LocalSend install failed (yay/AUR unreachable), menu Share > Receive will fail until it is installed. Install by hand: yay -S localsend-bin"\n'
    'fi\n'
)
NEW = OLD + '''
# --- Yaru icon theme (theme icons.theme flow), AUR, best-effort ---
# Hexciri's themes (stock various-arch/sakurazuki and user themes such as
# miskatonic or pastelppuccin) pick their colored icon theme via
# icons.theme (Yaru-blue, Yaru-magenta, Yaru-sage-dark, Yaru-purple).
# Upstream Omarchy 4 dropped yaru-icon-theme from its base package list and
# now hardcodes Adwaita, so every theme lost its icon colors on each switch.
# Install the icon pack from the AUR when missing; hexciri-theme-set-gnome
# and hexciri-theme-set-qt apply icons.theme when the named theme is
# installed and safely fall back (Yaru-blue, then Adwaita) otherwise.
step "Installing Yaru icon theme (theme icons.theme, AUR, best-effort)"
if [ -d /usr/share/icons/Yaru ]; then
  info "Yaru icon theme already present"
elif command -v yay >/dev/null 2>&1 && yay -S --needed --noconfirm yaru-icon-theme 2>/dev/null; then
  info "Yaru icon theme installed via yay (AUR yaru-icon-theme)"
else
  warn "Yaru icon theme install failed (yay/AUR unreachable); theme icons.theme falls back to Adwaita until installed. Install by hand: yay -S yaru-icon-theme"
fi
'''

if s.count(OLD) != 1:
    sys.exit("ERROR: install.sh Yaru anchor occurs %d times, want 1" % s.count(OLD))
with open(path, "w", encoding="utf-8") as f:
    f.write(s.replace(OLD, NEW, 1))
print("patched: install.sh installs yaru-icon-theme (AUR, best-effort)")
