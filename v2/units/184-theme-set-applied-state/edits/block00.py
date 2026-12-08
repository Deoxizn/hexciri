import sys

path = sys.argv[1]

MARKER = "# Hexciri (patch 184): record the applied theme state"

ANCHOR = 'echo "$THEME_NAME" >"$CURRENT_THEME_NAME_PATH"\n'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot record the applied theme state" % path)

if MARKER in s:
    print("theme-set applied state: already present, skipping")
    sys.exit(0)

if s.count(ANCHOR) != 1:
    _die("theme-set theme.name anchor not found exactly once (count %d)" % s.count(ANCHOR))

BLOCK = """
# Hexciri (patch 184): record the applied theme state so the next
# `hexciri update` can skip theme-set when nothing changed. Runs on every
# apply, including a theme switch from the menu/CLI, so the installer's
# state check stays fresh without a redundant re-apply. Best-effort: a
# missing helper (or a failed write) only costs one re-apply next update.
if command -v hexciri-theme-applied-state >/dev/null 2>&1; then
  hexciri-theme-applied-state write "$THEME_NAME" 2>/dev/null || true
fi
"""

s = s.replace(ANCHOR, ANCHOR + BLOCK, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(s)

print("patched: theme-set now records the applied theme state after a theme change")
