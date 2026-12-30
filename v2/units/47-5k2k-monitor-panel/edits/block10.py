import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-monitor-config-upgrade"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# PR #25504: keep monitors.lua intact when backup or upgrade fails.
old1 = 'backup="$target.bak.$(date +%s)"\ncp -p "$target" "$backup"\n'
new1 = ('# Publish the upgrade only if the backup and every part of the rewrite succeed.\n'
        'set -eo pipefail\n'
        'backup="$target.bak.$(date +%s)"\n'
        'cp -p "$target" "$backup"\n')
if old1 in s:
    s = s.replace(old1, new1, 1)
    print("patched: monitor-config-upgrade enables pipefail before backup")
elif new1 in s:
    print("monitor-config-upgrade pipefail: already present, skipping")
else:
    sys.exit("ERROR: monitor-config-upgrade backup anchor not found")

old2 = 'tmp=$(mktemp "$target.XXXXXX")\n{\n  cat "$template"\n'
new2 = 'tmp=$(mktemp "$target.XXXXXX")\ntrap \'rm -f "$tmp"\' EXIT\n{\n  cat "$template"\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
    print("patched: monitor-config-upgrade cleans up temp on failure")
elif new2 in s:
    print("monitor-config-upgrade trap: already present, skipping")
else:
    sys.exit("ERROR: monitor-config-upgrade temp anchor not found")

old3 = '  if printf \'%s\\n\' "${kept[@]}" | grep -q \'[^[:space:]]\'; then\n'
new3 = '  if [[ ${kept[*]} == *[![:space:]]* ]]; then\n'
if old3 in s:
    s = s.replace(old3, new3, 1)
    print("patched: monitor-config-upgrade uses bash test instead of grep pipe")
elif new3 in s:
    print("monitor-config-upgrade grep pipe: already present, skipping")
else:
    sys.exit("ERROR: monitor-config-upgrade grep anchor not found")

old4 = 'chmod --reference="$target" "$tmp"\nmv "$tmp" "$target"\n'
new4 = 'chmod --reference="$target" "$tmp"\nmv "$tmp" "$target"\ntrap - EXIT\n'
if old4 in s:
    s = s.replace(old4, new4, 1)
    print("patched: monitor-config-upgrade clears trap after success")
elif new4 in s:
    print("monitor-config-upgrade trap clear: already present, skipping")
else:
    sys.exit("ERROR: monitor-config-upgrade mv anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
