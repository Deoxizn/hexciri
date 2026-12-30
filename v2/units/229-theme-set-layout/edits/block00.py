import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-layout"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = ('  rm -rf "$LAYOUTS"\n'
       '  mv "$STATE/own" "$LAYOUTS" || exit 1\n')
new = ('  if [[ -d $STATE/own ]]; then\n'
       '    rm -rf "$LAYOUTS"\n'
       '    mv "$STATE/own" "$LAYOUTS" || exit 1\n'
       '  fi\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: theme-set-layout guards missing backup (#25080)")
elif new in s:
    print("theme-set-layout backup guard: already present, skipping")
else:
    sys.exit("ERROR: theme-set-layout backup anchor not found")
