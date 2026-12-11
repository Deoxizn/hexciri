import sys

# Upstream #16534 (2026-12-11): keep a cloned plugin when enabling it fails.
# A slow disk plus the short IPC timeout can time out AFTER the shell applied
# the enable, so deleting the clone leaves shell.json pointing at nothing.
# Unit 190 owns plugin add/clone placement; unit 11 owns the enable timeout.
root = sys.argv[1]
fp = root + "/bin/hexciri-plugin-clone"

PAIRS = [
    ("""clone_complete=0
cleanup() {
  [[ -d ${stage:-} ]] && rm -rf "$stage"
  (( clone_complete )) || rm -rf "$target_dir"
}
""",
     """clone_complete=0
enable_attempted=0
cleanup() {
  [[ -d ${stage:-} ]] && rm -rf "$stage"
  # Once the enable call has been sent the shell may have already applied it,
  # so deleting the clone would leave shell.json pointing at a missing plugin.
  (( clone_complete || enable_attempted )) || rm -rf "$target_dir"
}
"""),
    ("""hexciri-plugin-enable "$new_id" >/dev/null
clone_complete=1
""",
     """enable_attempted=1
if ! hexciri-plugin-enable "$new_id" >/dev/null; then
  fail "could not enable '$new_id'; the clone is kept at $target_dir, retry with: hexciri plugin enable $new_id (raise HEXCIRI_SHELL_IPC_TIMEOUT if the shell is slow to load it)"
fi
clone_complete=1
"""),
]

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, clone kept-on-failed-enable not added" % fp)
    sys.exit(0)

changed = 0
for old, new in PAIRS:
    if new in s:
        continue
    if s.count(old) != 1:
        print("ERROR: plugin-clone anchor occurs %d times, want exactly 1: %r"
              % (s.count(old), old.splitlines()[0]), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: plugin clone is kept when enable fails (%d edits)" % changed)
else:
    print("plugin clone kept on failed enable: already present, skipping")

if s.count("(( clone_complete || enable_attempted ))") != 1:
    print("ERROR: clone cleanup guard missing after edit", file=sys.stderr)
    sys.exit(1)
