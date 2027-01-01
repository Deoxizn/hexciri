import os
import sys

installer_dir = os.environ.get("INSTALLER_DIR", "")
if not installer_dir:
    sys.exit("hwe package migration: INSTALLER_DIR is required")
path = os.path.join(installer_dir, "install.sh")

ANCHOR = "# Patch 91: low-memory zram + swappiness (PR #20420).\n"
MARKER = "# Unit 234: migrate a manual HWE source install to the packaged hwe"
BLOCK = '''# Unit 234: migrate a manual HWE source install to the [hexciri] hwe
# package. The package's install hook removes ~/.local/bin/hwe, hwed and
# hwe-render shadows, the old user unit and local QML plugin, keeps
# ~/.config/hwe/config.toml, and restarts hwed from the packaged unit. Fresh
# installs without a manual HWE install do nothing; the Install > Hexciri Pkgs
# row (the dynamic hexciri-repo-pkgs provider) installs it on demand.
step "Migrating a manual HWE install to the packaged hwe"
if [ -z "${_SYSROOT:-}" ] && [ -x "$HEXCIRI_PATH/bin/hexciri-hwe-migrate" ]; then
  if "$HEXCIRI_PATH/bin/hexciri-hwe-migrate"; then
    :
  else
    warn "HWE package migration did not finish; the manual install stays in place until retried"
  fi
else
  info "HWE package migration skipped (not a live root or helper missing)"
fi
'''

with open(path, encoding="utf-8") as f:
    s = f.read()

if MARKER in s:
    print("hwe package migration: already present, skipping")
else:
    if s.count(ANCHOR) != 1:
        sys.exit("hwe package migration: anchor occurs %d times, want 1" % s.count(ANCHOR))
    with open(path, "w", encoding="utf-8") as f:
        f.write(s.replace(ANCHOR, BLOCK + ANCHOR, 1))
    print("patched: install.sh migrates a manual HWE install to the packaged hwe")
print("hwe package migration: done")
