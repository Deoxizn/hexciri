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


edit('bin/hexciri-theme-set-browser',
     "done\n$saw_any && $all_unchanged && exit 0\n\nfailed=0\n# A script's background job reads /dev/null unless told otherwise, which would\n# turn the writer's terminal sudo prompt into a pkexec dialog. Keep stdin.\n",
     'done\n$saw_any && $all_unchanged && exit 0\n\n# Chrome installs as either binary name, so take whichever exists.\nchrome=google-chrome-stable\nomarchy-cmd-present "$chrome" || chrome=google-chrome\n\n# Only these browsers read the policy. A managed directory can outlive its\n# browser, and with none installed the privileged write would stop for a\n# password to change nothing.\nany_installed=false\nfor command in chromium "$chrome" microsoft-edge-stable brave brave-origin; do\n  omarchy-cmd-present "$command" && any_installed=true && break\ndone\n$any_installed || exit 0\n\nfailed=0\n# A script\'s background job reads /dev/null unless told otherwise, which would\n# turn the writer\'s terminal sudo prompt into a pkexec dialog. Keep stdin.\n',
     'bin/hexciri-theme-set-browser hunk 1')

print("Group C 86-browser-memory-saver: %d edits applied" % changed)
