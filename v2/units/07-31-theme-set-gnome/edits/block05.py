import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("ERROR: INSTALLER_DIR is required for unit 07 installer edits")
path = os.path.join(installer_dir, "install.sh")
with open(path, encoding="utf-8") as f:
    s = f.read()

MARKER = "# Unit 07: Yaru icon theme for theme icons.theme (runs on re-apply too)"
if MARKER in s:
    print("installer Yaru icon theme step: already present, skipping")
    sys.exit(0)

# Remove the early-install copy from the first draft if a dirty checkout has
# it; package steps there never run on --re-apply, so it must live inside the
# fork+placement guard (which runs on full installs AND --re-apply updates).
OLD_EARLY = '''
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
elif command -v yay >/dev/null 2>&1 && yay -S --needed --noconfirm yaru-icon-theme >/dev/null 2>&1; then
  info "Yaru icon theme installed via yay (AUR yaru-icon-theme)"
else
  warn "Yaru icon theme install failed (yay/AUR unreachable); theme icons.theme falls back to Adwaita until installed. Install by hand: yay -S yaru-icon-theme"
fi
'''
if OLD_EARLY in s:
    s = s.replace(OLD_EARLY, "", 1)

ANCHOR = "fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n"
BLOCK = '''# Unit 07: Yaru icon theme for theme icons.theme (runs on re-apply too)
# Hexciri's themes (stock various-arch/sakurazuki and user themes such as
# miskatonic or pastelppuccin) pick their colored icon theme via
# icons.theme (Yaru-blue, Yaru-magenta, Yaru-sage-dark, Yaru-purple).
# Upstream Omarchy 4 dropped yaru-icon-theme from its base package list and
# hardcoded Adwaita, so every theme lost its icon colors on each switch.
# Install the icon pack from the AUR when missing; hexciri-theme-set-gnome
# and hexciri-theme-set-qt apply icons.theme when the named theme is
# installed and safely fall back (Yaru-blue, then Adwaita) otherwise.
# Inside the fork+placement guard so both a full install and an update
# --re-apply (fork-patch-only path) install it.
step "Installing Yaru icon theme (theme icons.theme, AUR, best-effort)"
if [ -d /usr/share/icons/Yaru ]; then
  info "Yaru icon theme already present"
elif command -v yay >/dev/null 2>&1 && yay -S --needed --noconfirm yaru-icon-theme >/dev/null 2>&1; then
  info "Yaru icon theme installed via yay (AUR yaru-icon-theme)"
else
  warn "Yaru icon theme install failed (yay/AUR unreachable); theme icons.theme falls back to Adwaita until installed. Install by hand: yay -S yaru-icon-theme"
fi

'''
if s.count(ANCHOR) != 1:
    sys.exit("ERROR: install.sh placement-guard anchor occurs %d times, want 1" % s.count(ANCHOR))
s = s.replace(ANCHOR, BLOCK + ANCHOR, 1)
with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: install.sh installs yaru-icon-theme in the re-apply path (AUR, best-effort)")
