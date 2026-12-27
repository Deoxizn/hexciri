import sys

root = sys.argv[1]
fp = root + "/etc/pam.d/hexciri-login"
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


edit('# gnome-keyring-daemon during session open (after pam_systemd) before apps start.\n# ignore=ignore on the guard: autologin calls pam_setcred with no pam_authenticate, and\n# pam_exec\'s PAM_IGNORE there, taken by default=1, would become the stack\'s result.\nauth      include                     greetd\nauth      [success=ignore ignore=ignore default=1]  pam_exec.so quiet quiet_log /bin/sh -c [PATH=/usr/bin; test -n "$PAM_USER" && home=$(getent passwd "$PAM_USER" | cut -d: -f6) && test -n "$home" && test -f "$home/.local/share/keyrings/login.keyring"]\n-auth     optional                    pam_gnome_keyring.so\naccount   include                     greetd\nsession   required                    pam_env.so conffile=/usr/share/hexciri/default/splash/login-session.env readenv=0\n',
     "# gnome-keyring-daemon during session open (after pam_systemd) before apps start.\n# ignore=ignore on the guard: autologin calls pam_setcred with no pam_authenticate, and\n# pam_exec's PAM_IGNORE there, taken by default=1, would become the stack's result.\n# Note: auth include greetd still traverses system-auth on autologin, so locally\n# customized stacks (e.g. pam_fprintd + pam_faillock authsucc) can return PERM_DENIED.\nauth      include                     greetd\nauth      [success=ignore ignore=ignore default=1]  pam_exec.so quiet quiet_log /usr/share/hexciri/bin/hexciri-keyring-has-login\n-auth     optional                    pam_gnome_keyring.so\naccount   include                     greetd\nsession   required                    pam_env.so conffile=/usr/share/hexciri/default/splash/login-session.env readenv=0\n",
     'pam hunk 1')

print("keyring login gate: %d edits applied" % changed)
