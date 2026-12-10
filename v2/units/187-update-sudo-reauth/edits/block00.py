import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-update"

# Upstream PR #21879 (b0365a626): when sudo authorization dies mid-update
# (NTP clock step, or a package upgrade revoking the temporary passwordless
# sudoers grant), the keepalive used to exit silently and later privileged
# steps (e.g. migrations) failed with no explanation. Now the loss is
# recorded in a keepalive dir, a warning plus a critical sticky desktop
# notification is sent, and ensure_update_authorization() re-authenticates
# at privileged step boundaries (block01). The authorize_update anchor
# below is the POST-08 text: unit 08 added the re-exec guard at the top
# of the function, so the plain upstream anchor does not occur here.

OLD_0 = r"""update_stay_awake_stopped=0
sudo_keepalive_pid=""
"""

NEW_0 = r"""update_stay_awake_stopped=0
sudo_keepalive_pid=""
sudo_keepalive_dir=""

notify_authorization_lost() {
  echo -e "\e[33m\n$(hexciri-i18n update.authExpired)\e[0m" >&2
  hexciri-notification-send -u critical --sticky --transient \
    "$(hexciri-i18n update.authExpiredTitle)" \
    "$(hexciri-i18n update.authExpiredBody)" \
    >/dev/null 2>&1 || true
}
"""

OLD_1 = r"""authorize_update() {
  # Re-exec after self-update: the first pass already authorized
  # and its sudo keepalive is still running (same PID after exec).
  # Do not start a second keepalive the cleanup never kills.
  if [[ ${HEXCIRI_UPDATE_REEXECED:-0} == "1" ]]; then
    return 0
  fi
  sudo true || return 1

  local update_pid=$$
  (
    [[ -z ${HEXCIRI_UPDATE_LOCK_FD:-} ]] || exec {HEXCIRI_UPDATE_LOCK_FD}>&-
    sleep_pid=""
    trap - EXIT HUP INT
    trap '[[ -z $sleep_pid ]] || kill "$sleep_pid" 2>/dev/null; exit 0' TERM
    while :; do
      sleep 60 &
      sleep_pid=$!
      wait "$sleep_pid"
      kill -0 "$update_pid" 2>/dev/null || exit 0
      sudo -n true 2>/dev/null || exit 0
    done
  ) &
  sudo_keepalive_pid=$!
}
"""

NEW_1 = r"""authorize_update() {
  # Re-exec after self-update: the first pass already authorized
  # and its sudo keepalive is still running (same PID after exec).
  # Do not start a second keepalive the cleanup never kills.
  if [[ ${HEXCIRI_UPDATE_REEXECED:-0} == "1" ]]; then
    return 0
  fi
  sudo true || return 1
  # A re-authentication after a lost keepalive restarts the keepalive
  # below, so stop any still-running one first: two keepalives would
  # race on the timestamp and the cleanup would only kill the newest.
  # This sits after `sudo true` on purpose: unit 08's re-exec-guard
  # block ends with that line, so keeping it intact keeps 08's edit
  # replayable. The old keepalive can only refresh the timestamp
  # while `sudo true` runs, which is harmless.
  if [[ -n $sudo_keepalive_pid ]]; then
    kill "$sudo_keepalive_pid" 2>/dev/null || true
    wait "$sudo_keepalive_pid" 2>/dev/null || true
    sudo_keepalive_pid=""
  fi
  end_update_authorization

  sudo_keepalive_dir=$(mktemp -d) || return 1
  local lost_file="$sudo_keepalive_dir/lost"
  local update_pid=$$
  (
    [[ -z ${HEXCIRI_UPDATE_LOCK_FD:-} ]] || exec {HEXCIRI_UPDATE_LOCK_FD}>&-
    sleep_pid=""
    trap - EXIT HUP INT
    trap '[[ -z $sleep_pid ]] || kill "$sleep_pid" 2>/dev/null; exit 0' TERM
    while :; do
      sleep 60 &
      sleep_pid=$!
      wait "$sleep_pid"
      kill -0 "$update_pid" 2>/dev/null || exit 0
      if ! sudo -n true 2>/dev/null; then
        kill -0 "$update_pid" 2>/dev/null || exit 0
        : >"$lost_file" 2>/dev/null || true
        notify_authorization_lost
        exit 1
      fi
    done
  ) &
  sudo_keepalive_pid=$!
}
"""

OLD_2 = r"""end_update_authorization() {
  if [[ -n $sudo_keepalive_pid ]]; then
    kill "$sudo_keepalive_pid" 2>/dev/null || true
    wait "$sudo_keepalive_pid" 2>/dev/null || true
    sudo_keepalive_pid=""
  fi
}
"""

NEW_2 = r"""# Re-authenticate at a safe step boundary if the keepalive lost sudo (for
# example after an NTP clock step or revoked passwordless grant invalidated
# sudo's timestamp) or if the cached credential already expired before the next
# keepalive tick.
ensure_update_authorization() {
  if [[ -n $sudo_keepalive_dir && -e $sudo_keepalive_dir/lost ]]; then
    authorize_update
  elif ! sudo -n true 2>/dev/null; then
    [[ -z $sudo_keepalive_dir ]] || : >"$sudo_keepalive_dir/lost" 2>/dev/null || true
    notify_authorization_lost
    authorize_update
  fi
}

end_update_authorization() {
  if [[ -n $sudo_keepalive_pid ]]; then
    kill "$sudo_keepalive_pid" 2>/dev/null || true
    wait "$sudo_keepalive_pid" 2>/dev/null || true
    sudo_keepalive_pid=""
  fi
  if [[ -n $sudo_keepalive_dir ]]; then
    if [[ -e $sudo_keepalive_dir/lost ]]; then
      hexciri-notification-dismiss "$(hexciri-i18n update.authExpiredTitle)" >/dev/null 2>&1 || true
    fi
    rm -rf "$sudo_keepalive_dir"
    sudo_keepalive_dir=""
  fi
}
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
# unit 188 (its wkd-sync helpers land between the keepalive-dir line and
# notify_authorization_lost), so pair 0 skips on the function definition
# alone instead of the whole block.
pairs = [
    (OLD_0, NEW_0, "keepalive dir + notify_authorization_lost",
     ["notify_authorization_lost() {"]),
    (OLD_1, NEW_1, "authorize_update records keepalive loss", None),
    (OLD_2, NEW_2, "ensure_update_authorization + dismiss on end", None),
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
    for _m, _want in (
        ('sudo_keepalive_dir=""', 2),  # global init + reset in end_update_authorization
        ('notify_authorization_lost() {', 1),
        ('ensure_update_authorization() {', 1),
        ('hexciri-notification-dismiss "$(hexciri-i18n update.authExpiredTitle)"', 1),
        (': >"$lost_file" 2>/dev/null || true', 1),
    ):
        if out.count(_m) != _want:
            _die(target + ": validation marker %r occurs %d times after edit, want exactly %d" % (_m, out.count(_m), _want))
