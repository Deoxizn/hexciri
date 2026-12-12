"""Docker helpers: Hexciri does not preinclude Docker.

Omarchy ships Docker, so its scripts can assume the daemon and the
docker group. Hexciri does not. The setup/TUI paths now check for the
actual docker command and read the account's group directly instead of
calling the missing hexciri-sudo-docker helper. Nothing is stubbed.
"""
import sys

root = sys.argv[1]
changed = []

REPLACEMENTS = [
    ("bin/hexciri-setup-security-sudoless-docker",
     '# Ask about the configured groups, not this session\'s: once enabled it stays\n'
     '# enabled for the account even before the reboot that lets this session use it.\n'
     'if ! hexciri-sudo-docker --configured; then\n',
     '# Docker is not preinstalled on Hexciri: nothing to configure without it.\n'
     'if ! command -v docker >/dev/null 2>&1; then\n'
     '  echo "Docker is not installed; nothing to configure (install it first: hexciri pkg add docker)."\n'
     '  exit 0\n'
     'fi\n'
     '\n'
     '# Ask about the configured groups, not this session\'s: once enabled it stays\n'
     '# enabled for the account even before the reboot that lets this session use it.\n'
     'if id -nG "$USER" 2>/dev/null | grep -qw docker; then\n',
     "setup-sudoless-docker: gate on docker, read the account group"),
    ("bin/hexciri-launch-docker-tui",
     '# sudoless Docker (hexciri-setup-security-sudoless-docker), the socket is already\n'
     '# reachable, so run lazydocker directly \u2014 hexciri-sudo-docker answers that for\n'
     '# this session, so the prompt stays until the reboot that grants the group.\n',
     '# sudoless Docker (hexciri-setup-security-sudoless-docker), the socket is already\n'
     '# reachable, so run lazydocker directly; otherwise the prompt stays until the\n'
     '# reboot that grants the group.\n',
     "launch-docker-tui: comment no longer names the removed helper"),
    ("bin/hexciri-launch-docker-tui",
     'if hexciri-sudo-docker; then\n'
     '  exec pkexec /usr/bin/env TERM="${TERM:-xterm-256color}" lazydocker\n'
     'else\n'
     '  exec lazydocker\n'
     'fi\n',
     'command -v docker >/dev/null 2>&1 || { echo "Docker is not installed." >&2; exit 1; }\n'
     'command -v lazydocker >/dev/null 2>&1 || { echo "lazydocker is not installed." >&2; exit 1; }\n'
     'if id -nG "$USER" 2>/dev/null | grep -qw docker; then\n'
     '  exec lazydocker\n'
     'else\n'
     '  exec pkexec /usr/bin/env TERM="${TERM:-xterm-256color}" lazydocker\n'
     'fi\n',
     "launch-docker-tui: gate on docker/lazydocker, read the account group"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if s.count(old) == 0 and new in s:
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
print("docker adaptation: %d edits applied" % len(changed))
