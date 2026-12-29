import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("hyprgraphics8 removal: INSTALLER_DIR is required")
path = os.path.join(installer_dir, "install.sh")
with open(path, encoding="utf-8") as f:
    s = f.read()

MARKER = "# Unit 206: remove the obsolete hyprgraphics8 side package"
if MARKER in s:
    print("hyprgraphics8 removal: already present, skipping")
    sys.exit(0)

ANCHOR = "fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n"
BLOCK = '''# Unit 206: remove the obsolete hyprgraphics8 side package
# Arch extra now ships hyprgraphics 0.9 (soname 8), so the Hexciri side package
# is no longer needed and conflicts with the official package on upgrade.
# Remove it before the package upgrade so pacman does not stop on a file
# conflict. -Rdd ignores the (now retired) reverse dependencies; the new
# hyprtoolkit/hyprsm/hyprcalc packages depend on hyprgraphics instead.
step "Removing obsolete hyprgraphics8 side package (Arch now ships hyprgraphics 0.9)"
if pacman -Q hyprgraphics8 >/dev/null 2>&1; then
  if sudo pacman -Rdd --noconfirm hyprgraphics8 2>/dev/null; then
    info "Removed obsolete hyprgraphics8"
  else
    warn "could not remove hyprgraphics8; remove it by hand before upgrading hyprgraphics: sudo pacman -Rdd --noconfirm hyprgraphics8"
  fi
else
  info "hyprgraphics8 not installed"
fi

'''
if s.count(ANCHOR) != 1:
    sys.exit("hyprgraphics8 removal: anchor occurs %d times, want 1" % s.count(ANCHOR))
s = s.replace(ANCHOR, BLOCK + ANCHOR, 1)
with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: install.sh removes obsolete hyprgraphics8 on re-apply")
