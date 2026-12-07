import sys
root = sys.argv[1]
# 1. Background install: folio -> Strata launcher, with the folder path.
path = root + "/bin/hexciri-theme-bg-install"
with open(path) as f:
    s = f.read()
orig = s
old = 'folio "$THEME_USER_BACKGROUNDS"'
assert 'hexciri-launch-files "$THEME_USER_BACKGROUNDS"' in s or s.count(old) == 1, "theme-bg-install folio anchor not found"
s = s.replace(old, 'hexciri-launch-files "$THEME_USER_BACKGROUNDS"', 1)
if s != orig:
    with open(path, "w") as f:
        f.write(s)
    print("theme-bg-install: opens backgrounds folder with hexciri-launch-files (Strata), not folio")
else:
    print("theme-bg-install: Strata launcher already applied, skipping")
# 2. File-manager launcher: forward its arguments to strata.
path = root + "/bin/hexciri-launch-files"
with open(path) as f:
    s = f.read()
orig = s
old = "exec setsid uwsm-app -- strata"
assert 'exec setsid uwsm-app -- strata "$@"' in s or s.count(old) == 1, "launch-files strata anchor not found"
s = s.replace(old, 'exec setsid uwsm-app -- strata "$@"', 1) if 'exec setsid uwsm-app -- strata "$@"' not in s else s
if s != orig:
    with open(path, "w") as f:
        f.write(s)
    print("launch-files: forwards \"$@\" to strata (folder opens at the requested path)")
else:
    print("launch-files: \"$@\" forwarding already applied, skipping")
