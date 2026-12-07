import re
import sys

path = sys.argv[1]

MARKER = "# Hexciri (patch 140): restart the shell so the new theme's icons take"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot add the shell restart" % path)

if MARKER in s:
    print("theme-set shell restart: already present, skipping")
    sys.exit(0)

# Anchor: the herdr-mirror tail at the very end of the THEME_HEADLESS
# block. Accepts both the pre-rename (omarchy-...) and post-rename
# (hexciri-...) forms; patches run after rewrite_contents, so the live
# file carries the hexciri form. The comment line has no omarchy in it,
# so it anchors the match either way.
TAIL_RE = re.compile(
    r"  # Mirror the theme to herdr machines\. SSH can take a while, so this never holds up the theme change\.\n"
    r"  setsid (?:omarchy|hexciri)-theme-set-herdr-machines >>\"\$HOME/\.local/state/(?:omarchy|hexciri)/theme-set-herdr-machines\.log\" 2>&1 </dev/null &\n"
    r"fi\n"
)

matches = list(TAIL_RE.finditer(s))
if len(matches) != 1:
    _die("theme-set herdr-mirror tail anchor not found exactly once (count %d)" % len(matches))

RESTART = """
  # Hexciri (patch 140): restart the shell so the new theme's icons take
  # effect. Themed icons are rendered per-theme and the running shell
  # reads them at startup, so a theme change otherwise leaves the bar
  # and menu on the old theme's icons until the next restart. Same
  # mechanism as the update's "Restarting shell" step
  # (hexciri-restart-shell). Best-effort: a failed restart only warns,
  # it never fails the theme change. Skipped when no shell is running
  # (fresh install, login) and while a theme intro is playing.
  if [[ -z ${THEME_INTRO_TOKEN:-} ]] && pgrep -x quickshell >/dev/null 2>&1; then
    if command -v hexciri-restart-shell >/dev/null 2>&1; then
      hexciri-restart-shell >/dev/null 2>&1 || echo "hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)" >&2
    elif [[ -x ${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell ]]; then
      "${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell" >/dev/null 2>&1 || echo "hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)" >&2
    else
      echo "hexciri-theme-set: hexciri-restart-shell not found, restart the shell manually for the new icons" >&2
    fi
  fi
"""

m = matches[0]
# Insert the restart block between the herdr setsid line and the
# closing fi, keeping the matched tail verbatim.
s = s[: m.end() - 3] + RESTART + s[m.end() - 3:]

with open(path, "w", encoding="utf-8") as f:
    f.write(s)

print("patched: theme-set now restarts the shell after a theme change")
