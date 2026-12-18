import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-install-and-launch"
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


# Upstream #23652: Cursor's clipboard keybindings are installed as part of
# installing it, and a failure there must not stop the app from opening.
edit("""printf -v packages_arg '%q ' "${package_list[@]}"
packages_arg="${packages_arg% }"

# The subshell keeps & from backgrounding the package installation too.
""",
     """printf -v packages_arg '%q ' "${package_list[@]}"
packages_arg="${packages_arg% }"

setup_app=""
if [[ $desktop_id == "cursor" ]]; then
  # An extension installation failure should still let the installed app open.
  setup_app="(hexciri-setup-cursor-clipboard || true) && "
fi

# The subshell keeps & from backgrounding the package installation too.
""",
     "Cursor gets its clipboard setup on install")

edit('  "echo ${install_message}; (hexciri-pkg-add ${packages_arg} || hexciri-pkg-aur-add ${packages_arg}) && (setsid uwsm-app -- gtk-launch ${desktop_id_arg} >/dev/null 2>&1 &)"\n',
     '  "echo ${install_message}; (hexciri-pkg-add ${packages_arg} || hexciri-pkg-aur-add ${packages_arg}) && ${setup_app}(setsid uwsm-app -- gtk-launch ${desktop_id_arg} >/dev/null 2>&1 &)"\n',
     "launch runs the clipboard setup first")

print("Cursor clipboard hook: %d edits applied" % changed)
