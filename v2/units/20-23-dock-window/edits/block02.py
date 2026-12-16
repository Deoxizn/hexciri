import sys

root = sys.argv[1]
fp = root + "/shell/plugins/background/Background.qml"

# Upstream #23037: a theme swap can replace the still at the same path. Probe
# it again instead of trusting the cached native size.
OLD_CALL = """    requestNativeSize(finalPath)
"""
NEW_CALL = """    // A theme swap can replace the still at the same path. Probe it again
    // without dropping the old size while the outgoing frame is loading.
    requestNativeSize(finalPath, force && !instant)
"""
OLD_FN = """  function requestNativeSize(path) {
    if (!path || String(path).charAt(0) !== "/" || isVideo(path) || nativeSizes[path] !== undefined || sizeQueue.indexOf(path) !== -1) return
"""
NEW_FN = """  function requestNativeSize(path, refresh) {
    if (!path || String(path).charAt(0) !== "/" || isVideo(path) || sizeQueue.indexOf(path) !== -1) return
    if (!refresh && nativeSizes[path] !== undefined) return
"""

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in ((OLD_CALL, NEW_CALL, "probe finalPath again on a forced theme swap"),
                       (OLD_FN, NEW_FN, "requestNativeSize can refresh a cached size")):
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("same-path theme swap: %d edits applied" % changed)
