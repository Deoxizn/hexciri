import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #22512: set XDG_SESSION_CLASS=user for greetd sessions, as
# SDDM did. SDDM set XDG_SESSION_CLASS=user for the desktop session.
# Under greetd, PAM still gives logind the right class, but greetd
# removes XDG_SESSION_CLASS from the environment before it starts the
# session, so uwsm never exports it to the user manager. User services
# that check it, like localsearch-3.service with
# ConditionEnvironment=XDG_SESSION_CLASS=user, are skipped, so content
# search in the file manager has no index. The fix exports
# XDG_SESSION_CLASS=user in default/splash/login-session before it
# starts uwsm.
#
# Anchor is written against unit 179's files/ payload as mirrored into
# the fork (hexciri-session identifier). The upstream fork's own
# login-session (omarchy-session identifier) is replaced by 179's
# payload before this unit runs, so the anchor matches exactly once.
# The docs hunk (docs/boot-splash.md) has nowhere to land: Hexciri
# carries no boot-splash.md, so it is not ported.
REPLACEMENTS = [
    # greetd clears the session class after PAM, so restore it for
    # uwsm to export.
    ("default/splash/login-session",
     "# journal instead of onto the screen while Hyprland starts.\n"
     "exec systemd-cat --identifier=hexciri-session uwsm start -g -1 -e -D Hyprland hyprland.desktop\n",
     "# journal instead of onto the screen while Hyprland starts.\n"
     "# greetd clears the session class after PAM, so restore it for uwsm to export.\n"
     "export XDG_SESSION_CLASS=user\n"
     "\n"
     "exec systemd-cat --identifier=hexciri-session uwsm start -g -1 -e -D Hyprland hyprland.desktop\n",
     "login-session: export XDG_SESSION_CLASS=user",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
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
print("greetd-session-class patch: %d file edits applied" % len(changed))
