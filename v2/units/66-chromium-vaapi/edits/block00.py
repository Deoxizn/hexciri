import sys

fork = sys.argv[1]
target = fork + "/config/chromium-flags.conf"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


OLD = "--enable-features=TouchpadOverscrollHistoryNavigation,OverlayScrollbar"
NEW = OLD + ",AcceleratedVideoDecodeLinuxGL,AcceleratedVideoDecodeLinuxZeroCopyGL,AcceleratedVideoEncoder"

try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output (install.sh copies only chromium-flags.conf to FORK_OUT/config/)" % target)

if NEW in raw:
    print("chromium-flags: VA-API features already present, skipping")
elif raw.count(OLD) != 1:
    _die("enable-features anchor occurs %d times in %s, want exactly 1" % (raw.count(OLD), target))
else:
    if "/usr/share/omarchy" in raw:
        _die("shipped flags still reference /usr/share/omarchy, the rename step did not run before this patch")
    raw = raw.replace(OLD, NEW, 1)
    with open(target, "w", encoding="utf-8") as f:
        f.write(raw)
    print("patched: VA-API features in config/chromium-flags.conf")

with open(target, encoding="utf-8") as f:
    raw = f.read()
if raw.count(NEW) != 1:
    _die("VA-API enable-features line occurs %d times after edit" % raw.count(NEW))
for feature in ("AcceleratedVideoDecodeLinuxGL", "AcceleratedVideoDecodeLinuxZeroCopyGL", "AcceleratedVideoEncoder"):
    if feature not in raw:
        _die("feature %s lost after edit" % feature)
if "/usr/share/hexciri/default/chromium/extensions/" not in raw:
    _die("extension load path no longer points at /usr/share/hexciri after edit")
print("shipped chromium flags validate (%d lines)" % len(raw.splitlines()))
