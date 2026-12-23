import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1


edit('bin/hexciri-network-captive-portal',
     '  done\n}\n\n# Nothing on the machine changes when the sign-in completes, so ask\n# NetworkManager to re-check: often while a sign-in is likely, then gently\n# until it is done. Also exit once every isolated portal window closes so\n',
     '  done\n}\n\n# nmcli translates its answer, so read it in the C locale.\nconnectivity_state() {\n  LC_ALL=C timeout 5 nmcli networking connectivity check 2>/dev/null || true\n}\n\n# Nothing on the machine changes when the sign-in completes, so ask\n# NetworkManager to re-check: often while a sign-in is likely, then gently\n# until it is done. Also exit once every isolated portal window closes so\n',
     'bin/hexciri-network-captive-portal hunk 1')

edit('bin/hexciri-network-captive-portal',
     '  local fast_until=$(( SECONDS + 300 ))\n  local wstate=0\n\n  # nmcli translates its answer, so read it in the C locale.\n  until [[ $(LC_ALL=C timeout 5 nmcli networking connectivity check 2>/dev/null || true) == "full" ]]; do\n    wstate=0\n    portal_window_state || wstate=$?\n    if (( wstate == 2 )); then\n',
     '  local fast_until=$(( SECONDS + 300 ))\n  local wstate=0\n\n  until [[ $(connectivity_state) == "full" ]]; do\n    wstate=0\n    portal_window_state || wstate=$?\n    if (( wstate == 2 )); then\n',
     'bin/hexciri-network-captive-portal hunk 2')

edit('bin/hexciri-network-captive-portal',
     '      sleep 15\n    fi\n  done\n  return 0\n}\n\n# Serialize startup and shutdown handoff on $start_lock so a second click\n',
     '      sleep 15\n    fi\n  done\n}\n\n# Serialize startup and shutdown handoff on $start_lock so a second click\n',
     'bin/hexciri-network-captive-portal hunk 3')

print("Group C 87-wifi-scanner-defer: %d edits applied" % changed)
