import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("hyprtoolkit-core-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "install.sh")
s = open(path).read()
seen = []


def _die(msg):
    sys.exit("hyprtoolkit-core-edits: " + msg)


def edit(label, old, new, marker):
    global s
    if marker in s:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if s.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {s.count(old)})")
    s = s.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# Hyprgraphics + hyprtoolkit + hyprland-guiutils must upgrade in the SAME
# pacman transaction (Kitten's PC update, 2026-12-09 23:30 MST, and Devi's
# PC before that; guiutils joined the set 2026-12-10 00:37 MST).
# hyprgraphics 0.8.0 bumped libhyprgraphics.so 6 -> 7; hyprtoolkit links
# it, so installing hyprgraphics (pulled in as a hyprland dependency)
# without hyprtoolkit in the same transaction fails the whole Core
# packages step with "installing hyprgraphics (0.8.0-1) breaks dependency
# 'libhyprgraphics.so=6-64' required by hyprtoolkit". hyprtoolkit is not
# a dependency of anything in CORE_PKGS, so pacman leaves it at the old
# version unless it is listed here explicitly. Same for hyprland-guiutils:
# hyprtoolkit 0.8.0 bumped libhyprtoolkit.so 7 -> 8, and guiutils (which
# comes in only as an unversioned hyprland dependency) still required the
# old .so, so installing hyprtoolkit without guiutils fails with
# "installing hyprtoolkit (0.8.0-1) breaks dependency
# 'libhyprtoolkit.so=7-64' required by hyprland-guiutils". Listing all
# three makes the coupling visible and keeps GIF decoding (unit 185's
# reason for hyprgraphics 0.8.0) even if hyprland ever drops the
# dependency. Recurring conflict, not a one-off repo sync issue:
# wait-for-the-repo does not fix it, updating the set together does
# (Devi, 2026-12-09).
# NOTE 2026-12-10: the set also lives directly in the BASE v2/install.sh
# (Core packages runs before units, so a unit edit cannot unblock it).
# This block is kept as-is: marker-idempotent, it skips when the line is
# already present. The marker below must match the base line exactly.
edit("core-hyprgraphics-hyprtoolkit",
     """  hyprland uwsm greetd
""",
     """  hyprland uwsm greetd
  hyprgraphics hyprtoolkit hyprland-guiutils # Hexciri 2026-12-09/10 (Kitten's PC): hyprgraphics + hyprtoolkit + hyprland-guiutils upgrade together in one transaction. hyprgraphics 0.8.0 bumped libhyprgraphics.so 6->7 and hyprtoolkit links it; hyprtoolkit 0.8.0 bumped libhyprtoolkit.so 7->8 and hyprland-guiutils links it. hyprland-guiutils comes in only as an unversioned hyprland dependency, so pacman leaves it at the old version unless listed here explicitly. Recurring conflict, seen on Devi's PC too.
""",
     "hyprgraphics hyprtoolkit hyprland-guiutils # Hexciri")

open(path, "w").write(s)
print(f"hyprtoolkit-core-edits: done ({', '.join(seen)})")
