import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-update"

# Upstream PR #21719 (35f3e12f2), UPDATE HALF ONLY: pause
# archlinux-keyring-wkd-sync.timer around the keyring and package steps,
# so it cannot fire mid-transaction and break package trust. The timer is
# restarted only if it was active beforehand, and any in-flight oneshot
# run is waited out (never killed mid-write). The keyring half of that PR
# (stray pubring.kbx repair, trustdb rebuild, signing-key trust check) is
# deliberately NOT ported: unit 08 wholly rewrites
# bin/hexciri-update-keyring with no Hexciri signing key, so it has
# nowhere to land.
#
# Anchors are POST-187 text: 188 runs after 187, so the globals anchor
# sits on 187's sudo_keepalive_dir line and the pause call sits on 187's
# ensure-before-keyring call.

OLD_0 = r"""sudo_keepalive_dir=""

notify_authorization_lost() {
"""

NEW_0 = r"""sudo_keepalive_dir=""
wkd_sync_timer=archlinux-keyring-wkd-sync.timer
wkd_sync_service=archlinux-keyring-wkd-sync.service
wkd_sync_timer_paused=0

# archlinux-keyring-wkd-sync runs gpg --locate-external-keys against
# /etc/pacman.d/gnupg in a loop. GnuPG replaces pubring.gpg by renaming it to
# pubring.gpg~ before moving the new file into place; a concurrent pacman or
# pacman-key startup during that gap creates a stray pubring.kbx that shadows
# pubring.gpg and drops the local master key. Pause the timer around package
# operations and let any in-flight oneshot run finish (never kill gpg mid-write).
pause_keyring_wkd_sync() {
  [[ -d /run/systemd/system && ! -L /run/systemd/system ]] || return 0

  if systemctl is-active --quiet "$wkd_sync_timer" 2>/dev/null; then
    wkd_sync_timer_paused=1
    sudo systemctl stop "$wkd_sync_timer"
  fi

  local show_out key val state sub_state job waited=0 announced=0
  while :; do
    show_out=$(systemctl show --property=ActiveState,SubState,Job "$wkd_sync_service")
    state=""
    sub_state=""
    job=""
    while IFS='=' read -r key val; do
      case "$key" in
        ActiveState) state=$val ;;
        SubState) sub_state=$val ;;
        Job) job=$val ;;
      esac
    done <<<"$show_out"

    # Restart=on-failure holds the unit in auto-restart for 5 minutes with no
    # gpg process running; stop it so it cannot fire mid-update.
    if [[ $sub_state == "auto-restart" ]]; then
      sudo systemctl stop "$wkd_sync_service"
      break
    fi

    if [[ -z $job && $state != "activating" && $state != "active" && $state != "deactivating" ]]; then
      break
    fi

    if (( announced == 0 )); then
      printf '%s\n' "$(hexciri-i18n update.waitingKeyringSync "$wkd_sync_service")" >&2
      announced=1
    fi

    if (( waited >= 180 )); then
      printf '%s\n' "$(hexciri-i18n update.keyringSyncTimeout "$wkd_sync_service")" >&2
      return 1
    fi

    sleep 1
    waited=$((waited + 1))
  done
}

resume_keyring_wkd_sync() {
  (( wkd_sync_timer_paused )) || return 0
  sudo -n true 2>/dev/null || return 0
  if sudo -n systemctl start "$wkd_sync_timer"; then
    wkd_sync_timer_paused=0
  fi
}

notify_authorization_lost() {
"""

# Cleanup resume goes AFTER end_update_authorization and the unit-08
# marker removal, not before end_update_authorization as upstream has
# it: upstream's order would split unit 08's cleanup edit (trap ->
# end_update_authorization -> rm marker) and break 08's replay. The
# sudo timestamp is still fresh here (the just-killed keepalive was
# refreshing it every 60s), so resume's `sudo -n true` still succeeds.
OLD_1 = r"""cleanup_update() {
  local status=$?
  trap - EXIT HUP INT TERM
  end_update_authorization
  rm -f "${HEXCIRI_UPDATE_EOS_MARKER:-}" 2>/dev/null || true
"""

NEW_1 = r"""cleanup_update() {
  local status=$?
  trap - EXIT HUP INT TERM
  end_update_authorization
  rm -f "${HEXCIRI_UPDATE_EOS_MARKER:-}" 2>/dev/null || true
  resume_keyring_wkd_sync
"""

OLD_2 = r"""  ensure_update_authorization
  hexciri-update-keyring
"""

NEW_2 = r"""  ensure_update_authorization
  pause_keyring_wkd_sync
  hexciri-update-keyring
"""

OLD_3 = r"""  hexciri-update-boot || boot_verified=0
  end_update_authorization
"""

NEW_3 = r"""  hexciri-update-boot || boot_verified=0
  resume_keyring_wkd_sync
  end_update_authorization
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".pause-wkd.188.", suffix=".tmp")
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

# (old, new, label), file order top-to-bottom; applied bottom-to-top so
# no replacement disturbs a later anchor.
pairs = [
    (OLD_0, NEW_0, "pause/resume_keyring_wkd_sync helpers"),
    (OLD_1, NEW_1, "cleanup resumes wkd-sync"),
    (OLD_2, NEW_2, "pause wkd-sync before keyring"),
    (OLD_3, NEW_3, "resume wkd-sync after boot verification"),
]
applied = 0
out = raw
for old, new, label in reversed(pairs):
    if new in out:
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
    for _m in (
        "pause_keyring_wkd_sync() {",
        "resume_keyring_wkd_sync() {",
        "wkd_sync_timer=archlinux-keyring-wkd-sync.timer",
        "wkd_sync_service=archlinux-keyring-wkd-sync.service",
    ):
        if out.count(_m) != 1:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly 1" % (_m, out.count(_m)))
    if out.count("pause_keyring_wkd_sync\n") != 1:
        _die(target + ": pause call occurs %d times after edit, want exactly 1" % out.count("pause_keyring_wkd_sync\n"))
    if out.count("resume_keyring_wkd_sync\n") != 2:
        _die(target + ": resume calls occur %d times after edit, want exactly 2" % out.count("resume_keyring_wkd_sync\n"))
