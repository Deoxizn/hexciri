import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-update"

# Upstream PR #21879 (b0365a626): re-authenticate at privileged step
# boundaries. Fork deviations, all deliberate: there is no
# hexciri-update-legacy-mac-check and no hexciri-update-apple-graphics at
# the pinned commit, so those two ensure calls have nowhere to land; the
# boot ensure is ungated (upstream gates it on lifecycle-dispatch
# resolving update-verify, which the fork deliberately does not ship,
# while hexciri-update-boot always verifies via bootctl). The AUR anchor
# is the POST-173 text (aur_updated guard); the restart-browser tail
# added by 167/168 sits below it and is untouched.

OLD_0 = r"""  hexciri-update-dev
  hexciri-update-keyring
"""

NEW_0 = r"""  hexciri-update-dev
  ensure_update_authorization
  hexciri-update-keyring
"""

OLD_1 = r"""  # takes the update with it rather than migrating against what is still on disk.
  hexciri-update-system-pkgs
"""

NEW_1 = r"""  # takes the update with it rather than migrating against what is still on disk.
  ensure_update_authorization
  hexciri-update-system-pkgs
"""

OLD_2 = r"""  hexciri-update-system-pkgs

  # Migrations call the shell over IPC, so give them one running current code.
"""

NEW_2 = r"""  hexciri-update-system-pkgs
  ensure_update_authorization

  # Migrations call the shell over IPC, so give them one running current code.
"""

OLD_3 = r"""  # Migrations call the shell over IPC, so give them one running current code.
  if hexciri-migrate --pending >/dev/null; then
    hexciri-restart-shell || true
  fi
  hexciri-migrate
  hexciri-update-orphan-pkgs -y
"""

NEW_3 = r"""  # Migrations call the shell over IPC, so give them one running current code.
  ensure_update_authorization
  if hexciri-migrate --pending >/dev/null; then
    hexciri-restart-shell || true
  fi
  hexciri-migrate
  ensure_update_authorization
  hexciri-update-orphan-pkgs -y
"""

OLD_4 = r"""  # Service restart helpers can need sudo. The reboot-only phase below
  # performs no privileged work.
  hexciri-update-restart --services-only
"""

NEW_4 = r"""  # Service restart helpers can need sudo. The reboot-only phase below
  # performs no privileged work.
  ensure_update_authorization
  hexciri-update-restart --services-only
"""

OLD_5 = r"""  # AUR packages build against the upgraded system, so they go after it, and
  # share the update's one authorization like every step before them. One
  # broken AUR package must not skip boot verification or the reboot prompt.
  aur_updated=1
  hexciri-update-aur-pkgs || aur_updated=0
"""

NEW_5 = r"""  # AUR packages build against the upgraded system, so they go after it, and
  # share the update's one authorization like every step before them. One
  # failure to authorize or update them must not skip boot verification.
  aur_updated=1
  if pacman -Qem >/dev/null; then
    if ensure_update_authorization; then
      hexciri-update-aur-pkgs || aur_updated=0
    else
      aur_updated=0
    fi
  fi
"""

OLD_6 = r"""  boot_verified=1
  hexciri-update-boot || boot_verified=0
"""

NEW_6 = r"""  # No lifecycle-dispatch gate here: upstream gates this ensure on
  # lifecycle-dispatch resolving update-verify, which the fork does not
  # ship, while hexciri-update-boot always verifies via bootctl, so
  # authorization is always required before this step.
  ensure_update_authorization
  boot_verified=1
  hexciri-update-boot || boot_verified=0
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".sudo-reauth.187.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

# (old, new, label, skip_alts), file order top-to-bottom; applied
# bottom-to-top so no replacement disturbs a later anchor. skip_alts is
# a list of short markers whose presence means "already applied": the
# default is whole-NEW containment, but pair 0's NEW block is split by
# unit 188 (its pause call lands between the ensure call and the keyring
# call), so pair 0 skips on either the plain or the paused adjacency.
pairs = [
    (OLD_0, NEW_0, "ensure before keyring",
     ["  ensure_update_authorization\n  hexciri-update-keyring\n",
      "  ensure_update_authorization\n  pause_keyring_wkd_sync\n  hexciri-update-keyring\n"]),
    (OLD_1, NEW_1, "ensure before system-pkgs", None),
    (OLD_2, NEW_2, "ensure after system-pkgs", None),
    (OLD_3, NEW_3, "ensure around migrate", None),
    (OLD_4, NEW_4, "ensure before service restarts", None),
    (OLD_5, NEW_5, "AUR skips on failed re-auth, keeps boot verification", None),
    (OLD_6, NEW_6, "ensure before boot verification", None),
]
applied = 0
out = raw
for old, new, label, skip_alts in reversed(pairs):
    if skip_alts is not None:
        if any(s in out for s in skip_alts):
            print("bin/hexciri-update %s: already present, skipping" % label)
            continue
    elif new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (target, out.count(new), label))
        print("bin/hexciri-update %s: already present, skipping" % label)
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (target, out.count(old), label))
    out = out.replace(old, new, 1)
    applied += 1
    print("patched: bin/hexciri-update %s" % label)

if applied:
    _atomic_write(target, out)
    # Seven ensure calls in the pipeline plus the two inside
    # ensure_update_authorization itself (authorize_update calls) is
    # wrong to count naively: count the bare step-boundary calls.
    if out.count("  ensure_update_authorization\n") != 7:
        _die(target + ": step-boundary ensure calls occur %d times after edit, want exactly 7" % out.count("  ensure_update_authorization\n"))
    if out.count("if ensure_update_authorization; then") != 1:
        _die(target + ": AUR ensure guard occurs %d times after edit, want exactly 1" % out.count("if ensure_update_authorization; then"))
    if out.count("hexciri-update-aur-pkgs || aur_updated=0") != 1:
        _die(target + ": AUR call occurs %d times after edit, want exactly 1" % out.count("hexciri-update-aur-pkgs || aur_updated=0"))
