import sys

root = sys.argv[1]
rel = "bin/hexciri-remove-dictation-superwhisper"
fp = root + "/" + rel


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot fix the superwhisper remove unlink target" % rel)

MARKER = "# Patch 131: the /opt payload path is the vendor release's own bundle"
if MARKER in s:
    print("superwhisper remove unlink target: already present, skipping")
    sys.exit(0)

OLD = 'unlink_package_link "$config_home/hexciri/plugins/superwhisper-panel" /opt/superwhisper/assets/hexciri-plugin/superwhisper-panel'
NEW = '''# Patch 131: the /opt payload path is the vendor release's own bundle
# name (omarchy-plugin), NOT the renamed hexciri-plugin. The fork
# rename rewrote this target, so the unlink check never matched the
# symlink setup-user creates (which points at omarchy-plugin), and
# removing Superwhisper left a stale
# ~/.config/hexciri/plugins/superwhisper-panel symlink behind. Keep
# the config path renamed (hexciri/plugins); restore the vendor
# bundle path here so the unlink matches what setup-user installed.
unlink_package_link "$config_home/hexciri/plugins/superwhisper-panel" /opt/superwhisper/assets/omarchy-plugin/superwhisper-panel'''
if s.count(OLD) != 1:
    _die("anchor not found exactly once in %s (count %d): superwhisper-panel unlink" % (rel, s.count(OLD)))
s = s.replace(OLD, NEW, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: superwhisper remove unlink target restored to the vendor omarchy-plugin path")
