import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-browser"
changed = 0


def edit(old, new, label):
    global changed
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
    print("patched: %s" % label)


edit('wait "$policy_pid" || failed=1\n\n# Refresh each running browser in parallel, so one slow launch doesn\'t\n# serialize the rest.\nrefresh_pids=()\nfor command in "${browsers_to_refresh[@]}"; do\n  "$command" --refresh-platform-policy --no-startup-window &>/dev/null &\n  refresh_pids+=("$!")\ndone\n\nfor pid in "${refresh_pids[@]}"; do\n  wait "$pid"\ndone\n\nexit "$failed"\n',
     'wait "$policy_pid" || failed=1\n\n# Refresh each running browser in parallel, so one slow launch doesn\'t\n# serialize the rest. The policy file is already written, so a browser that\n# never takes the handoff still gets the colour on its next launch. Bound the\n# handoff instead of waiting forever: a launch that fails to hand off becomes\n# a long-lived windowless browser, and waiting on it would hold this retint\n# -- and the theme-set retint lock behind it -- indefinitely (#23512). `-k`\n# because a browser that ignores TERM would otherwise keep a plain timeout\n# waiting as long as it does.\nrefresh_pids=()\nfor command in "${browsers_to_refresh[@]}"; do\n  timeout -k 2s 10s "$command" --refresh-platform-policy --no-startup-window &>/dev/null &\n  refresh_pids+=("$!")\ndone\n\nfor pid in "${refresh_pids[@]}"; do\n  wait "$pid" || true\ndone\n\nexit "$failed"\n',
     'theme-set-browser hunk 1')

print("bounded browser policy refresh: %d edits applied" % changed)
