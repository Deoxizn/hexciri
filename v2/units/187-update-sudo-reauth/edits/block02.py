import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]

# Upstream PR #21879 (b0365a626), three targets:
# 1. default/i18n/en/cli.json: the three auth-expired strings.
# 2. bin/hexciri-migrate: re-authenticate once when an older hexciri-update
#    stays in memory across pacman -Syu and its sudo grant was revoked.
# 3. shell/plugins/notifications/Service.qml: dismissBySummary() so the
#    auth-expired alert is dismissed once re-authenticated or on exit
#    (end_update_authorization calls hexciri-notification-dismiss, which
#    routes to this dismiss()).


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


def _edit(path, old, new, label):
    try:
        with open(path, encoding="utf-8") as f:
            raw = f.read()
    except FileNotFoundError:
        _die("%s not found in fork output" % path)
    if new in raw:
        if raw.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (path, raw.count(new), label))
        print("%s %s: already present, skipping" % (os.path.relpath(path, fork), label))
        return False
    if raw.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (path, raw.count(old), label))
    out = raw.replace(old, new, 1)
    _atomic_write(path, out)
    print("patched: %s %s" % (os.path.relpath(path, fork), label))
    return out


# 1. cli.json strings, inserted after update.bootNotVerified (upstream order).
_cli = fork + "/default/i18n/en/cli.json"
_old_cli = r"""  "update.bootNotVerified": "The boot files were not verified. This machine predates its platform's boot package; updates verify them once it is installed.",
"""
_new_cli = r"""  "update.bootNotVerified": "The boot files were not verified. This machine predates its platform's boot package; updates verify them once it is installed.",
  "update.authExpired": "Sudo authorization expired during the update; re-authentication is required to continue.",
  "update.authExpiredTitle": "Update needs your password",
  "update.authExpiredBody": "Sudo authorization expired during the update. Return to the update terminal to continue.",
"""
_out = _edit(_cli, _old_cli, _new_cli, "update.authExpired strings")
try:
    json.loads(open(_cli, encoding="utf-8").read())
except Exception as e:
    _die("%s does not parse after the authExpired edit: %s" % (_cli, e))

# 2. hexciri-migrate guard. HEXCIRI_UPDATE_LOGGED is the fork's name for
# the flag (the rename turns the upstream UPDATE_LOGGED name into it;
# hexciri-update sets it to 1 when it re-execs under script).
_mig = fork + "/bin/hexciri-migrate"
_old_mig = r"""wait_for_pacman_transaction

mkdir -p "$STATE_DIR"
[[ -d $MIGRATIONS_DIR ]] || exit 0
"""
_new_mig = r"""mkdir -p "$STATE_DIR"
[[ -d $MIGRATIONS_DIR ]] || exit 0

# Upstream #12906 (2026-12-11): direct runs and updates share the markers,
# even outside a graphical session. Keep their lock beside that state and
# separate from the update lock, which hexciri-update already holds when it
# calls us. Leave the file in place so waiters always lock the same inode;
# closing the descriptor releases it.
exec {migration_lock_fd}>"$STATE_DIR/.lock"
if ! flock -n "$migration_lock_fd"; then
  echo "Waiting for another Hexciri migration run to finish..."
  flock "$migration_lock_fd"
fi

# Bash defers these traps until its foreground migration exits. If only the
# runner is terminated, keep the lock while that migration is still active.
# Leave its marker pending so the interrupted queue can be retried safely.
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM

wait_for_pacman_transaction

# An older hexciri-update stays in memory across pacman -Syu when a package
# upgrade revokes a temporary passwordless sudo grant, so re-authenticate once
# here before running pending migrations. The lock is held around this wait on
# purpose: it serialises migrations, not the updater's pacman transaction.
if [[ ${HEXCIRI_UPDATE_LOGGED:-} == "1" ]] && [[ -n $(pending_migrations) ]] && ! sudo -n true 2>/dev/null; then
  sudo true || exit 1
fi
"""
_out = _edit(_mig, _old_mig, _new_mig, "serialize migrations and re-authenticate before pending migrations")
if _out is not False and _out.count("HEXCIRI_UPDATE_LOGGED") != 1:
    _die("%s: HEXCIRI_UPDATE_LOGGED occurs %d times after edit, want exactly 1" % (_mig, _out.count("HEXCIRI_UPDATE_LOGGED")))

# The migration child must not inherit the lock, or a background service it
# starts would keep the queue locked after the runner exits.
_out = _edit(_mig,
    r'''    HEXCIRI_PATH="$HEXCIRI_PATH" bash -euo pipefail "$file" 3<&- || status=$?''',
    r'''    HEXCIRI_PATH="$HEXCIRI_PATH" bash -euo pipefail "$file" 3<&- {migration_lock_fd}>&- || status=$?''',
    "migration child does not inherit the lock")
# Release the lock once the queue is done (the descriptor also closes on exit).
_edit(_mig,
    r'''done 3< <(migration_entries)

# Clear a login-time notification''',
    r'''done 3< <(migration_entries)

exec {migration_lock_fd}>&-

# Clear a login-time notification''',
    "release the migration lock after the queue")

# 3. Service.qml: dismissBySummary() plus the dismiss() rewrite.
_svc = fork + "/shell/plugins/notifications/Service.qml"
_old_fn = r"""  function dismissNewest(instant) {
    var key = newestLive()
    if (!key) return false
    closeToast(key, "dismissed", instant)
    return true
  }

  // The newest card, by what it offers, its click counting as one: with
"""
_new_fn = r"""  function dismissNewest(instant) {
    var key = newestLive()
    if (!key) return false
    closeToast(key, "dismissed", instant)
    return true
  }

  function dismissBySummary(summary) {
    var needle = String(summary || "")
    if (!needle) return false
    var seen = Object.create(null)
    var keys = []
    for (var i = 0; i < toasts.count; i++) {
      var row = toasts.get(i)
      if (String(row.summary || "").indexOf(needle) !== -1) {
        var key = String(row.key)
        seen[key] = true
        keys.push(key)
      }
    }
    for (var liveKey in liveKeys) {
      if (seen[liveKey]) continue
      var pending = liveKeys[liveKey]
      if (pending && pending.row && String(pending.row.summary || "").indexOf(needle) !== -1) {
        seen[liveKey] = true
        keys.push(liveKey)
      }
    }
    if (!keys.length) return false
    for (var m = 0; m < keys.length; m++)
      if (liveKeys[keys[m]]) liveKeys[keys[m]].row = null
    closeToasts(keys, "dismissed")
    return true
  }

  // The newest card, by what it offers, its click counting as one: with
"""
_out = _edit(_svc, _old_fn, _new_fn, "dismissBySummary()")
_old_dismiss = r"""    function dismiss(summary: string): string {
      var needle = String(summary || "")
      if (!needle) return "none"
      var keys = []
      for (var i = 0; i < toasts.count; i++)
        if (String(toasts.get(i).summary || "").indexOf(needle) !== -1)
          keys.push(String(toasts.get(i).key))
      for (var k = 0; k < keys.length; k++) service.closeToast(keys[k], "dismissed")
      return keys.length ? "ok" : "none"
    }
"""
_new_dismiss = r"""    function dismiss(summary: string): string {
      return service.dismissBySummary(summary) ? "ok" : "none"
    }
"""
_out = _edit(_svc, _old_dismiss, _new_dismiss, "dismiss() routes to dismissBySummary()")
if _out is not False:
    if _out.count("function dismissBySummary(summary)") != 1:
        _die("%s: dismissBySummary occurs %d times after edit, want exactly 1" % (_svc, _out.count("function dismissBySummary(summary)")))
    if _out.count('return service.dismissBySummary(summary) ? "ok" : "none"') != 1:
        _die("%s: dismiss() rewrite marker occurs %d times after edit, want exactly 1" % (_svc, _out.count('return service.dismissBySummary(summary) ? "ok" : "none"')))
