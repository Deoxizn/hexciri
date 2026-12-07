import sys
root = sys.argv[1]
changed = []

V2_RESTART = """#!/bin/bash

# hexciri:summary=Restart the browser kept running hidden, unless its windows are open
# hexciri:args=[--quiet|--force]

# The hidden browser keeps running the binary it started from, so an update
# restarts it too. Restarting under open windows would lose their tabs, so it
# waits for them to close, unless forced, and only a restart someone asked for
# says so.
if hexciri-running-browser; then
  case ${1:-} in
  --force) reopen=1 ;;
  --quiet) exit 0 ;;
  *)
    hexciri-notification-send -g \U000f059f "$(hexciri-i18n browser.restartCloseWindows)"
    exit 0
    ;;
  esac
fi

# A browser running without the prewarm would keep the next window to itself,
# so every one is closed, with SIGTERM, its own clean shutdown.
browsers='chrome|chromium|brave|msedge|firefox'
if pkill -u "$USER" -x "$browsers"; then
  for _ in {1..50}; do
    pgrep -u "$USER" -x "$browsers" >/dev/null || break
    sleep 0.2
  done
  pgrep -u "$USER" -x "$browsers" >/dev/null && exit 1
fi

systemctl --user restart hexciri-browser-prewarm.service 2>/dev/null || true

if [[ -n ${reopen:-} ]]; then
  setsid hexciri-launch-browser >/dev/null 2>&1 &
fi
"""

# restart-browser v1 (patch 167) -> v2 (upstream #20979). Full-file
# replace, gated on the v1 marker; a re-run sees v2 and skips.
rb_path = root + "/bin/hexciri-restart-browser"
try:
    rb = open(rb_path).read()
except FileNotFoundError:
    print("ERROR: bin/hexciri-restart-browser not in fork output, cannot apply restart-browser v2 (patch 167 must run first)", file=sys.stderr)
    sys.exit(1)
if "browsers='chrome|chromium|brave|msedge|firefox'" in rb:
    print("restart-browser v2: already present, skipping")
elif "unit=hexciri-browser-prewarm.service" in rb:
    with open(rb_path, "w") as f:
        f.write(V2_RESTART)
    changed.append("restart-browser v1 -> v2")
else:
    print("ERROR: bin/hexciri-restart-browser is neither v1 nor v2, refusing to rewrite it", file=sys.stderr)
    sys.exit(1)

REPLACEMENTS = [
    ("bin/hexciri-install-service-1password",
     'echo "1Password has been installed. Restart your browser to load the extension."\n',
     'echo "1Password has been installed."\n'
     '\n'
     '# The browser only picks up the extension when it starts.\n'
     'if ! hexciri-running-browser; then\n'
     '  hexciri-restart-browser --quiet && exit 0\n'
     'elif gum confirm "Restart your browser now to load the 1Password extension?"; then\n'
     '  hexciri-restart-browser --force && exit 0\n'
     'fi\n'
     '\n'
     'echo "Restart your browser to load the extension."\n',
     "1password: restart the browser so the extension loads"),
    ("bin/hexciri-update",
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  hexciri-restart-browser --quiet\n",
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  # Optional too: a browser slow to close must not skip boot verification.\n"
     "  hexciri-restart-browser --quiet || true\n",
     "update: restart-browser must not skip boot verification"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("1password browser restart edits: %d applied" % len(changed))
