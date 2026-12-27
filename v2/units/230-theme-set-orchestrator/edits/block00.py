import os
import sys

root = sys.argv[1]
rel = "bin/hexciri-theme-set"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


path = os.path.join(root, rel)
try:
    with open(path, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot wire the Hexciri theme-set functions" % rel)

MARK = "# Hexciri orchestrator: integration functions live in"
if MARK in s:
    print("theme-set orchestrator: already wired, skipping")
    sys.exit(0)

SOURCE_BLOCK = (
    "# Hexciri orchestrator: integration functions live in\n"
    "# bin/hexciri-theme-set-functions (splash, hooks, link, login, shutdown,\n"
    "# applied state, icon sync, shell restart). Sourced beside this script.\n"
    "_hexciri_theme_set_dir=\"$(cd \"$(dirname \"$(readlink -f \"${BASH_SOURCE[0]}\" 2>/dev/null || echo \"${BASH_SOURCE[0]}\")\")\" && pwd)\"\n"
    ". \"$_hexciri_theme_set_dir/hexciri-theme-set-functions\"\n"
    "unset _hexciri_theme_set_dir\n"
    "\n"
)

ANCHOR_HEADER = 'if [[ -z $1 ]]; then\n'
if s.count(ANCHOR_HEADER) != 1:
    _die("theme-set header anchor occurs %d times, want 1" % s.count(ANCHOR_HEADER))
s = s.replace(ANCHOR_HEADER, SOURCE_BLOCK + ANCHOR_HEADER, 1)

ANCHOR_LINK = (
    "theme_came_from_a_repo() {\n"
    "  local source=\"$1\"\n"
    "\n"
    "  [[ ! -L $source && -d $source/.git ]]\n"
    "}\n"
)
NEW_LINK = (
    "theme_came_from_a_repo() {\n"
    "  local source=\"$1\"\n"
    "\n"
    "  # Hexciri link integration: symlinked theme-link checkouts stay trusted.\n"
    "  hexciri_theme_set_is_repo_clone \"$source\"\n"
    "}\n"
)
if s.count(ANCHOR_LINK) != 1:
    _die("theme-set link function anchor occurs %d times, want 1" % s.count(ANCHOR_LINK))
s = s.replace(ANCHOR_LINK, NEW_LINK, 1)

ANCHOR_APPLIED = (
    "if command -v hexciri-theme-applied-state >/dev/null 2>&1; then\n"
    "  hexciri-theme-applied-state write \"$THEME_NAME\" 2>/dev/null || true\n"
    "fi\n"
)
NEW_APPLIED = 'hexciri_theme_set_record_applied_state "$THEME_NAME"\n'
if s.count(ANCHOR_APPLIED) != 1:
    _die("theme-set applied-state anchor occurs %d times, want 1" % s.count(ANCHOR_APPLIED))
s = s.replace(ANCHOR_APPLIED, NEW_APPLIED, 1)

# Both headless and visible icon-sync calls.
if s.count("hexciri-icons-sync || true\n") != 2:
    _die("theme-set icons-sync anchor occurs %d times, want 2" % s.count("hexciri-icons-sync || true\n"))
s = s.replace("hexciri-icons-sync || true\n", "hexciri_theme_set_icons_sync\n")

ANCHOR_HOOK = '  hexciri-hook theme-set "$THEME_NAME" >/dev/null\n'
NEW_HOOK = '  hexciri_theme_set_hooks_run "$THEME_NAME"\n'
if s.count(ANCHOR_HOOK) != 1:
    _die("theme-set hook call anchor occurs %d times, want 1" % s.count(ANCHOR_HOOK))
s = s.replace(ANCHOR_HOOK, NEW_HOOK, 1)

ANCHOR_RESTART = (
    "  if [[ -z ${THEME_INTRO_TOKEN:-} ]] && pgrep -x quickshell >/dev/null 2>&1; then\n"
    "    if command -v hexciri-restart-shell >/dev/null 2>&1; then\n"
    "      hexciri-restart-shell >/dev/null 2>&1 || echo \"hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)\" >&2\n"
    "    elif [[ -x ${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell ]]; then\n"
    "      \"${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-restart-shell\" >/dev/null 2>&1 || echo \"hexciri-theme-set: shell restart failed, restart the shell manually (run: hexciri-restart-shell)\" >&2\n"
    "    else\n"
    "      echo \"hexciri-theme-set: hexciri-restart-shell not found, restart the shell manually for the new icons\" >&2\n"
    "    fi\n"
    "  fi\n"
)
NEW_RESTART = "  hexciri_theme_set_restart_shell\n"
if s.count(ANCHOR_RESTART) != 1:
    _die("theme-set restart-shell anchor occurs %d times, want 1" % s.count(ANCHOR_RESTART))
s = s.replace(ANCHOR_RESTART, NEW_RESTART, 1)

with open(path, "w", encoding="utf-8") as f:
    f.write(s)

print("patched: theme-set wired to bin/hexciri-theme-set-functions (splash/hooks/link/login/shutdown extracted)")
