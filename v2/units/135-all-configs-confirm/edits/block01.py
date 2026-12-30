import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-update-pacman"

with open(fp, encoding="utf-8") as f:
    s = f.read()

MARKER = "# The system scope still has a controlling terminal."
if MARKER in s:
    print("update-pacman HUP block: already present, skipping")
    sys.exit(0)

old = 'exec sudo env "${env_args[@]}" "${scope[@]}" pacman "$@"\n'
new = ('# The system scope still has a controlling terminal. Pacman handles a hangup\n'
       '# like Ctrl-C, so block it unless someone needs to answer a prompt.\n'
       'for arg in "$@"; do\n'
       '  if [[ $arg == "--noconfirm" ]]; then\n'
       '    env_args=(--block-signal=HUP "${env_args[@]}")\n'
       '    break\n'
       '  fi\n'
       'done\n'
       '\n'
       'exec sudo env "${env_args[@]}" "${scope[@]}" pacman "$@"\n')
if s.count(old) != 1:
    sys.exit("ERROR: update-pacman exec anchor occurs %d times, want 1" % s.count(old))
s = s.replace(old, new, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: update-pacman blocks SIGHUP for --noconfirm transactions (#24865)")
