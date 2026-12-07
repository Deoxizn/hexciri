import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
old = '  if ! git -C "$dir" fetch --quiet origin HEAD; then'
new = """  # Hexciri: fetch the CHECKED-OUT branch, not origin HEAD. Upstream
  # fetches origin HEAD (the remote DEFAULT branch, main), so a plugin
  # installed from nyx would merge main into its nyx checkout, or fail
  # to fast-forward once they diverge, and never pull nyx. Detached
  # HEAD falls back to origin HEAD. (2026-11-24, Nyxiri nyx step.)
  _upd_branch="$(git -C "$dir" branch --show-current 2>/dev/null || echo "")"
  if [ -n "$_upd_branch" ]; then _upd_fetch="$_upd_branch"; else _upd_fetch="HEAD"; fi
  if ! git -C "$dir" fetch --quiet origin "$_upd_fetch"; then"""
if 'fetch --quiet origin "$_upd_fetch"' in s:
    print("plugin-update: checked-out-branch fetch already present, skipping")
else:
    assert s.count(old) == 1, "plugin-update fetch anchor not found exactly once"
    s = s.replace(old, new, 1)
    with open(path, "w") as f:
        f.write(s)
    print("plugin-update: fetch origin HEAD -> fetch checked-out branch (nyx-safe)")
