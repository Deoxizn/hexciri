import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-install-dictation-voxtype"

# Upstream #22880 (second half): do not probe Vulkan at all when the Voxtype
# build has no Vulkan backend to use.
OLD = "  if hexciri-hw-vulkan && [[ -x $voxtype_lib_path/voxtype-vulkan ]]; then\n"
NEW = "  if [[ -x $voxtype_lib_path/voxtype-vulkan ]] && hexciri-hw-vulkan; then\n"

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("voxtype: probe Vulkan only with a backend: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): voxtype vulkan" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: voxtype probes Vulkan only when its backend exists")
print("voxtype vulkan: done")
