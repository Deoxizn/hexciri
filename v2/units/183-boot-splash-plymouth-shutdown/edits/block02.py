import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "install.sh")
s = open(path).read()
seen = []


def _die(msg):
    sys.exit("plymouth-shutdown-edits: " + msg)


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


# Place the RUNPATH-fix helper beside the dracut module files (block01
# placed the four module files; this one joins them). dracut-install's
# lazy resolver aborts with a buffer overflow on the $ORIGIN RUNPATHs
# quickshell and the Qt QML plugins carry (Kitten's PC, 2026-12-10: no
# boot entries, unbootable); module-setup.sh runs this helper over the
# initramfs copies before that phase. 644: it is only ever run through
# python3, never executed directly. Anchors on the module-setup.sh
# placement line block01 placed, so it lands whether block01 just ran
# or ran on an earlier update (block02 runs after block01 by glob order).
edit("place-runpath-fix",
     """place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" 755
""",
     """place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/module-setup.sh" 755
place_staged_system_file "usr/lib/dracut/modules.d/50hexciri-splash/runpath-fix.py" "$_SYSROOT/usr/lib/dracut/modules.d/50hexciri-splash/runpath-fix.py" 644
""",
     "runpath-fix.py")

if not seen:
    _die("no install.sh edits applied or present")
tmp = path + ".tmp183b"
open(tmp, "w").write(s)
os.replace(tmp, path)
print("patch 183: install.sh edits applied")
