#!/usr/bin/env bash
# Hexciri fork patch 98: fingerprint management (omarchy PR #20348,
# open, "Manage saved fingerprints and authentication settings in the
# panel"), REWORK onto patch 97. Sim ONLY against the tree WITH 97
# applied: every edit below anchors on 97's output.
#
# What it does: opening Setup > Security > Fingerprint again (or
# --manage) now shows the saved fingerprints instead of enrolling
# again: rename a print, verify one, remove just one, add another
# finger, and two switches -- screen unlock (per-user, a
# lock-fingerprint-off toggle file) and sudo (system-wide, a second
# writer of /etc/pam.d/sudo). The switches are gated behind a
# verifying touch of any saved print.
#
# The two build-time blockers from the re-triage, both resolved:
# (1) sudo_pam.py is a second writer of /etc/pam.d/sudo, but it is
#     reconciled with patch 40's helper, not fighting it: its GATE
#     constant is the fork's gate line
#     (/usr/share/hexciri/bin/hexciri-hw-laptop-closed, byte-identical
#     to hexciri-apply-fingerprint-pam's), its PASSWORD anchor is the
#     `auth include system-auth` line both writers leave in place, and
#     it refuses anything else ("Custom sudo PAM configuration") instead
#     of editing blind. It does not touch
#     hexciri-apply-fingerprint-pam. FIDO2's
#     `auth sufficient pam_u2f.so cue authfile=/etc/fido2/fido2` line
#     (hexciri-setup-security-fido2) is recognised at either end of
#     the fingerprint pair, whichever setup ran last.
# (2) the enable-lock path's omarchy-apply-lock DOES exist upstream at
#     the pin (bin/omarchy-apply-lock, in the installer's bin
#     allowlist as apply-lock): it writes
#     /etc/pam.d/hexciri-lock-fingerprint when prints are enrolled
#     (plus the fprintd resume hook + stop-timeout the installer
#     already copies into FORK_OUT/default/systemd/). The only fork
#     adaptation is the path: upstream calls /usr/bin/omarchy-apply-
#     lock, which does not exist in the fork (bins live in
#     /usr/share/hexciri/bin), so enable-lock calls
#     "$HEXCIRI_PATH/bin/hexciri-apply-lock" and checks
#     /etc/pam.d/hexciri-lock-fingerprint. Same fixed path in
#     Management.qml's prepare-lock call to the enroll helper.
#
# Other fork adaptations (rename map already ran; this patch writes
# post-rename text directly):
# - manage.py LOCK_PAM /etc/pam.d/hexciri-lock-fingerprint; LOCK_OFF
#   ~/.local/state/hexciri/toggles/lock-fingerprint-off (the same
#   file hexciri-toggle writes; the ~/.local/state/omarchy/current/
#   compat symlink is unrelated Strata theme state, not toggles).
# - names.py store ~/.local/share/hexciri/fingerprint-names.sqlite3
#   (same path the remove script deletes).
# - sudo_pam.py tempfile prefix .hexciri-sudo-.
# - Management.qml: HEXCIRI_PATH, hexciri-toggle, hexciri-shell -q
#   hexciri.polkit expect, /usr/share/hexciri/default/fingerprint/
#   sudo_pam.py, /usr/share/hexciri/bin/hexciri-setup-security-
#   fingerprint-enroll (prepare-lock, pkexec needs the absolute path).
# - Enrollment.qml managed adds run
#   $HEXCIRI_PATH/default/fingerprint/manage.py (placed by the normal
#   default/ copy to /usr/share/hexciri/default/fingerprint/).
# - ToggleSwitch.qml gains the checkedKnobColor property 20348 needs
#   (ManagementView sets it); the knob-color line keeps patch 55's
#   `y: root.knobInset` geometry.
#
# Skipped from the PR, deliberately:
# - manual/37-hardware-authentication.md (manual/ is not in FORK_OUT).
# - test/ changes and fixtures (test/ is not in FORK_OUT). The
#   sudo_pam + names logic is fixture-tested by this patch instead
#   (below), and EnrollmentModel.js keeps its node assertions.
# - No etc/ files are staged, so patch 79's placement step needs no
#   extension. default/fingerprint/*.py land via the normal placement
#   copy (default/ -> /usr/share/hexciri/default/).
#
# Standalone: bash v2/patches/98-fingerprint-management.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the three edited bins are bash -n checked; the
# three new .py files are py_compile'd plus fixture-tested (sudo_pam
# enable/disable/FIDO/custom, names sync/rename/prune). The QML is
# balance-checked only (no qmllint in the build VM); the live PC
# checks are opening the management view and flipping both switches
# after hexciri update. manage.py needs a live fprintd + D-Bus and is
# NOT runnable in this VM; its syntax is checked, its behaviour is a
# live-PC check.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "98-fingerprint-management.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "98-fingerprint-management.sh: $1" >&2; exit 1; }
CHANGED=0
# Write a new file from stdin; idempotent via content compare, dies rather
# than clobbering a different existing file. $1 = FORK_OUT-relative path,
# $2 = mode (755 for bin/, 644 for config/drop-ins).
install_new_file() {
  local rel="$1" mode="$2" dest tmp
  dest="$FORK_OUT/$rel"
  tmp="$(mktemp)"
  cat > "$tmp"
  if [ -f "$dest" ]; then
    if cmp -s "$tmp" "$dest"; then
      printf '%s: already present, skipping\n' "$rel" >>"$_patch_log"
      rm -f "$tmp"
      return 0
    fi
    rm -f "$tmp"
    die "$rel already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created %s\n' "$rel" >>"$_patch_log"
}

# --- 1. Management backend + views, omarchy PR #20348 ---
step "Fingerprint management: backend + views"
install_new_file "default/fingerprint/manage.py" 755 <<'HEXCIRI_EOF_DEFAULT_FINGERPRINT_MANAGE_PY'
#!/usr/bin/python3 -B
"""Manage the signed-in user's prints on a specific fprintd reader."""
import json
import sqlite3
import sys
from pathlib import Path

from gi.repository import Gio, GLib

from names import FINGERS, Names
import sudo_pam

SERVICE = "net.reactivated.Fprint"
DEVICE = SERVICE + ".Device"
MANAGER = "/net/reactivated/Fprint/Manager"
APPLE = "Apple secure enclave fingerprint sensor"
LOCK_PAM = Path("/etc/pam.d/hexciri-lock-fingerprint")
LOCK_OFF = Path.home() / ".local/state/hexciri/toggles/lock-fingerprint-off"


def report(data):
  print(json.dumps(data, ensure_ascii=False), flush=True)


class Readers:
  def __init__(self):
    self.bus = Gio.bus_get_sync(Gio.BusType.SYSTEM)
    manager = Gio.DBusProxy.new_sync(self.bus, Gio.DBusProxyFlags.DO_NOT_LOAD_PROPERTIES,
                                     None, SERVICE, MANAGER, SERVICE + ".Manager", None)
    self.owner = manager.get_name_owner()
    if not self.owner:
      raise ValueError("unavailable")
    self.prefix = self.bus.get_guid() + "|" + self.owner
    self.devices = []
    for path in self.call(MANAGER, SERVICE + ".Manager", "GetDevices")[0]:
      props = self.call(path, "org.freedesktop.DBus.Properties", "GetAll", "(s)", DEVICE)[0]
      self.devices.append((path, props))

  def call(self, path, interface, method, signature=None, *args):
    params = GLib.Variant(signature, args) if signature else None
    return self.bus.call_sync(self.owner, path, interface, method, params, None,
                              Gio.DBusCallFlags.ALLOW_INTERACTIVE_AUTHORIZATION, 120000, None).unpack()

  def selected(self, token):
    for path, props in self.devices:
      if token == self.prefix + path:
        return path, props
    raise ValueError("unavailable")

  def fingers(self, path):
    try:
      return self.call(path, DEVICE, "ListEnrolledFingers", "(s)", "")[0]
    except GLib.Error as error:
      if Gio.DBusError.get_remote_error(error) == SERVICE + ".Error.NoEnrolledPrints":
        return []
      raise

  def names(self, path):
    return Names.for_device(self.devices, path, self.prefix)

  def scan(self, path, method, finger, props):
    loop = GLib.MainLoop()
    last = None
    stage = 0
    skip = int(props["name"] == APPLE)
    def signal(bus, sender, object_path, interface, name, params):
      nonlocal last, stage
      if name == "VerifyFingerSelected" and method == "Verify" and finger == "any":
        selected, = params.unpack()
        if selected == "any" or selected in FINGERS:
          print("selected", selected, flush=True)
        return
      if name != method + "Status":
        return
      result, done = params.unpack()
      if done:
        last = result
        loop.quit()
      elif result == "enroll-stage-passed":
        stage += 1
        if stage > skip:
          print("stage", stage - skip, flush=True)
      else:
        reason = {"swipe-too-short": "short", "finger-not-centered": "center",
                  "remove-and-retry": "lift", "too-fast": "fast"}.get(result.split("-", 1)[-1], "again")
        print("retry", reason, flush=True)

    sub = self.bus.signal_subscribe(self.owner, DEVICE, None, path, None,
                                    Gio.DBusSignalFlags.NONE, signal)
    watch = Gio.bus_watch_name_on_connection(self.bus, self.owner, Gio.BusNameWatcherFlags.NONE,
                                             None, lambda *_: loop.quit())
    try:
      self.call(path, DEVICE, method + "Start", "(s)", finger)
      print("step " + method.lower(), flush=True)
      if method == "Enroll":
        print("scan", props["scan-type"], flush=True)
        try:
          count = self.call(path, "org.freedesktop.DBus.Properties", "Get",
                            "(ss)", DEVICE, "num-enroll-stages")[0] - skip
        except GLib.Error:
          count = 0
        if count > 0:
          print("stages", count, flush=True)
      loop.run()
      if last is None:
        raise ValueError("disconnected")
      self.call(path, DEVICE, method + "Stop")
    finally:
      self.bus.signal_unsubscribe(sub)
      Gio.bus_unwatch_name(watch)
    if last != {"Verify": "verify-match", "Enroll": "enroll-completed"}[method]:
      raise ValueError({"verify-no-match": "no-match", "enroll-duplicate": "duplicate",
                        "enroll-data-full": "full", "verify-disconnected": "disconnected",
                        "enroll-disconnected": "disconnected"}.get(last, "stopped"))

  def operate(self, action, token, finger, label=None):
    path, props = self.selected(token)
    if finger not in FINGERS and not (action == "verify" and finger == "any"):
      raise ValueError("unavailable")
    if action == "rename":
      # Editing a local label needs no claim on the sensor or authorization prompt.
      label = label.strip()
      if len(label) > 64 or any(not c.isprintable() for c in label):
        raise ValueError("name")
      saved = self.fingers(path)
      if finger not in saved:
        raise ValueError("unavailable")
      names = self.names(path)
      names.sync(saved)
      names.rename(finger, label)
      return
    self.call(path, DEVICE, "Claim", "(s)", "")
    try:
      saved = self.fingers(path)
      if action == "add":
        if finger in saved or len(saved) >= capacity(props):
          raise ValueError("full" if len(saved) >= capacity(props) else "duplicate")
        self.scan(path, "Enroll", finger, props)
        print("enrolled", flush=True)
        self.scan(path, "Verify", finger, props)
        print("done", flush=True)
      elif not saved or (finger != "any" and finger not in saved):
        raise ValueError("unavailable")
      elif action == "verify":
        self.scan(path, "Verify", finger, props)
        print("matched", flush=True)
      elif action == "remove":
        self.call(path, DEVICE, "DeleteEnrolledFinger", "(s)", finger)
        # fprintd has already deleted the print. Local label housekeeping can
        # be retried when the next snapshot reconciles the enrolled slots.
        try:
          self.names(path).sync(self.fingers(path))
        except (OSError, sqlite3.Error, GLib.Error) as error:
          print(error, file=sys.stderr)
    finally:
      self.call(path, DEVICE, "Release")


def capacity(props):
  return 3 if props["name"] == APPLE else len(FINGERS)


def snapshot(token):
  data = {"readers": [], "reader": "", "prints": [], "capacity": 0,
          "lockPam": LOCK_PAM.exists(), "lock": LOCK_PAM.exists() and not LOCK_OFF.exists(),
          "sudo": {True: "on", False: "off", None: "custom"}[sudo_pam.enabled()]}
  try:
    readers = Readers()
    data["readers"] = [{"token": readers.prefix + path, "name": props["name"]}
                       for path, props in readers.devices]
    if not token:
      token = readers.prefix + readers.call(MANAGER, SERVICE + ".Manager", "GetDefaultDevice")[0]
    path, props = readers.selected(token)
    saved = readers.fingers(path)
    try:
      rows = readers.names(path).sync(saved)
      data["canRename"] = True
    except (OSError, sqlite3.Error) as error:
      print(error, file=sys.stderr)
      rows = {slot: (i, None) for i, slot in enumerate(FINGERS, 1) if slot in saved}
      data["canRename"] = False
    data.update(reader=token, capacity=capacity(props), scanType=props["scan-type"],
                prints=sorted(({"slot": slot, "number": number, "name": name or ""}
                               for slot, (number, name) in rows.items()), key=lambda row: row["number"]))
  except (ValueError, GLib.Error):
    data["error"] = "unavailable"
  report(data)


if __name__ == "__main__":
  args = sys.argv[1:]
  try:
    if args[:1] == ["list"] and len(args) in (1, 2):
      snapshot(args[1] if len(args) == 2 else "")
    elif ((len(args) == 3 and args[0] in ("add", "remove", "verify"))
          or (len(args) == 4 and args[0] == "rename")):
      Readers().operate(*args)
    else:
      sys.exit(2)
  except (ValueError, GLib.Error, OSError, sqlite3.Error) as error:
    print(error, file=sys.stderr)
    reason = str(error) if isinstance(error, ValueError) else "stopped"
    if isinstance(error, GLib.Error):
      remote = Gio.DBusError.get_remote_error(error)
      if remote == "org.freedesktop.PolicyKit1.Error.Cancelled":
        sys.exit(126)
      if remote in (SERVICE + ".Error.PermissionDenied", "org.freedesktop.DBus.Error.AccessDenied",
                    "org.freedesktop.PolicyKit1.Error.NotAuthorized"):
        reason = "denied"
    print("fail", reason, flush=True)
    sys.exit(3 if reason == "no-match" else 1)
HEXCIRI_EOF_DEFAULT_FINGERPRINT_MANAGE_PY

install_new_file "default/fingerprint/names.py" 644 <<'HEXCIRI_EOF_DEFAULT_FINGERPRINT_NAMES_PY'
"""User-visible names for fprintd's fixed enrollment slots."""
import os
import sqlite3
from collections import Counter
from contextlib import closing
from pathlib import Path

FINGERS = [side + "-" + finger for side in ("right", "left") for finger in
           ("index-finger", "thumb", "middle-finger", "ring-finger", "little-finger")]


class Names:
  def __init__(self, reader):
    self.reader = reader
    data = Path(os.environ.get("XDG_DATA_HOME", Path.home() / ".local/share"))
    self.path = data / "hexciri/fingerprint-names.sqlite3"

  @classmethod
  def for_device(cls, readers, path, service):
    model = dict(readers)[path]["name"]
    store = cls(model)
    # fprintd's paths last for one daemon instance. A unique model can be
    # recognized after re-enumeration. Once twins are observed, only an
    # uninterrupted object identity can identify the reader that owned a name.
    counts = Counter(props["name"] for _, props in readers)
    identity = f"{service}{path}"
    with closing(store.connect()) as db, db:
      db.execute("BEGIN IMMEDIATE")
      db.execute("CREATE TABLE IF NOT EXISTS models (model TEXT PRIMARY KEY, incumbent TEXT, twins INTEGER)")
      for name, count in counts.items():
        if count > 1:
          db.execute("""INSERT INTO models VALUES (?, NULL, 1) ON CONFLICT(model)
                        DO UPDATE SET twins=1 WHERE twins=0""", (name,))
      row = db.execute("SELECT incumbent, twins FROM models WHERE model=?", (model,)).fetchone()
      incumbent, twins = row or (None, False)
      if not twins:
        incumbent = identity
      if row != (incumbent, twins):
        db.execute("INSERT OR REPLACE INTO models VALUES (?, ?, ?)", (model, incumbent, twins))
      if twins and incumbent != identity:
        store.reader = f"{model}|{identity}"
    return store

  def connect(self):
    self.path.parent.mkdir(mode=0o700, parents=True, exist_ok=True)
    # Create the label file privately even when the containing data directory is shared.
    os.close(os.open(self.path, os.O_CREAT | os.O_RDWR, 0o600))
    db = sqlite3.connect(self.path)
    db.execute("""CREATE TABLE IF NOT EXISTS names (
      reader TEXT, slot TEXT, number INTEGER, name TEXT,
      PRIMARY KEY (reader, slot), UNIQUE (reader, number))""")
    return db

  def sync(self, slots, prune=True):
    # Reconcile only after a successful fprintd listing. Keep each number
    # stable when a different print is removed or a device lists in a new order.
    slots = set(slots)
    with closing(self.connect()) as db, db:
      db.execute("BEGIN IMMEDIATE")
      saved = {slot: (number, name) for slot, number, name in
               db.execute("SELECT slot, number, name FROM names WHERE reader=?", (self.reader,))}
      if prune:
        for slot in saved.keys() - slots:
          db.execute("DELETE FROM names WHERE reader=? AND slot=?", (self.reader, slot))
          del saved[slot]
      for slot in sorted(slots - saved.keys(), key=lambda s: FINGERS.index(s) if s in FINGERS else len(FINGERS)):
        used = {number for number, _ in saved.values()}
        number = next(n for n in range(1, len(used) + 2) if n not in used)
        db.execute("INSERT INTO names VALUES (?, ?, ?, NULL)", (self.reader, slot, number))
        saved[slot] = (number, None)
    return saved

  def rename(self, slot, name):
    with closing(self.connect()) as db, db:
      db.execute("UPDATE names SET name=? WHERE reader=? AND slot=?", (name or None, self.reader, slot))
HEXCIRI_EOF_DEFAULT_FINGERPRINT_NAMES_PY

install_new_file "default/fingerprint/sudo_pam.py" 755 <<'HEXCIRI_EOF_DEFAULT_FINGERPRINT_SUDO_PAM_PY'
#!/usr/bin/python3 -I
"""Switch the standard Hexciri sudo fingerprint rules as a single edit."""
import fcntl
import os
from pathlib import Path
import shutil
import stat
import sys
import tempfile

PAM = Path("/etc/pam.d/sudo")
GATE = b"auth      [success=1 default=ignore] pam_exec.so quiet /usr/share/hexciri/bin/hexciri-hw-laptop-closed"
FINGERPRINT = b"auth      sufficient pam_fprintd.so"
PASSWORD = b"auth include system-auth".split()
FIDO = b"auth sufficient pam_u2f.so cue authfile=/etc/fido2/fido2".split()


def rules(contents):
  """Locate the password fallback and the optional Hexciri fingerprint pair."""
  auth = []
  for index, line in enumerate(contents.splitlines(keepends=True)):
    fields = line.split(b"#", 1)[0].split()
    if not fields:
      continue
    kind = fields[0].lower()
    if kind.lstrip(b"-") not in (b"auth", b"password", b"account", b"session") or kind == b"-auth" or fields[-1].endswith(b"\\"):
      raise ValueError("Custom sudo PAM configuration")
    if kind == b"auth":
      auth.append((index, fields))
  # Hexciri can also put its independent security-key method before sudo's
  # password stack. A method between the gate and fingerprint breaks its jump.
  if auth and auth[0][1] == FIDO:
    auth.pop(0)
  if len(auth) >= 2 and auth[-2][1] == FIDO:
    auth.pop(-2)
  kinds = [fields for _, fields in auth]
  if kinds == [PASSWORD]:
    return auth[0][0], ()
  if kinds == [GATE.split(), FINGERPRINT.split(), PASSWORD]:
    return auth[-1][0], (auth[0][0], auth[1][0])
  raise ValueError("Custom sudo PAM configuration")


def enabled(path=PAM):
  try:
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
      return None
    _, pair = rules(path.read_bytes())
    return bool(pair)
  except (OSError, ValueError):
    return None


def configure(path, enable):
  # Lock the directory, since this operation replaces the target inode.
  directory = os.open(path.parent, os.O_RDONLY | os.O_DIRECTORY)
  try:
    fcntl.flock(directory, fcntl.LOCK_EX)
    info = path.lstat()
    if not stat.S_ISREG(info.st_mode) or info.st_nlink != 1:
      raise ValueError("Custom sudo PAM configuration")
    original = path.read_bytes()
    password, pair = rules(original)
    if bool(pair) == enable:
      return
    lines = original.splitlines(keepends=True)
    if enable:
      lines[password:password] = [GATE + b"\n", FINGERPRINT + b"\n"]
    else:
      for index in reversed(pair):
        del lines[index]
    fd, name = tempfile.mkstemp(dir=path.parent, prefix=".hexciri-sudo-")
    try:
      with os.fdopen(fd, "wb") as staged:
        staged.writelines(lines)
        staged.flush()
        os.fchown(fd, info.st_uid, info.st_gid)
        shutil.copystat(path, name)
        os.utime(name)
        os.fsync(fd)
      current = path.lstat()
      if (current.st_ino, current.st_ctime_ns) != (info.st_ino, info.st_ctime_ns):
        raise ValueError("The sudo PAM configuration changed. Try again.")
      os.replace(name, path)
    finally:
      Path(name).unlink(missing_ok=True)
  finally:
    os.close(directory)


if __name__ == "__main__":
  if sys.argv[1:] == ["status"]:
    print({True: "enabled", False: "disabled", None: "custom"}[enabled()])
    sys.exit(0)
  if len(sys.argv) != 2 or sys.argv[1] not in ("enable", "disable") or os.geteuid() != 0:
    sys.exit("Run as an administrator with enable or disable.")
  try:
    configure(PAM, sys.argv[1] == "enable")
  except (OSError, ValueError) as error:
    sys.exit(str(error))
HEXCIRI_EOF_DEFAULT_FINGERPRINT_SUDO_PAM_PY

install_new_file "shell/plugins/panels/fingerprint/FingerprintArt.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_FINGERPRINTART_QML'
import QtQuick
import QtQuick.Shapes
import qs.Commons
import qs.Commons as Commons

Item {
  id: whorl
  implicitWidth: Style.space(264)
  implicitHeight: implicitWidth
  property color tone: Commons.Color.accent

  // The print as five ridges on a 24-unit grid, core first, each one the
  // centre line of a ridge of the Material Design fingerprint icon (Apache
  // 2.0), drawn one unit wide, with its length in those units.
  readonly property var ridges: [
    { length: 8.82, path: "M11.94 14.66C11.94 16.25 12.75 17.7 14.1 18.63C14.9 19.17 15.85 19.44 16.92 19.44C17.2 19.44 17.6 19.4 18.05 19.33" },
    { length: 23.25, path: "M9.75 21.29C8.9 20.4 8.45 19.9 7.83 18.8C7.2 17.65 6.84 16.2 6.84 14.66C6.84 11.96 9.15 9.77 12 9.77C14.85 9.77 17.16 11.96 17.16 14.66" },
    { length: 52.72, path: "M14.91 21.5C13.4 21.08 12.4 20.5 11.4 19.5C10.1 18.2 9.39 16.5 9.39 14.66C9.39 13.3 10.55 12.22 11.97 12.22C13.39 12.22 14.55 13.3 14.55 14.66C14.55 16 15.7 17.1 17.13 17.1C18.56 17.1 19.71 16 19.71 14.66C19.71 10.6 16.25 7.33 12 7.33C8.95 7.33 6.2 9.03 4.94 11.65C4.5 12.55 4.3 13.55 4.3 14.66C4.3 15.5 4.4 16.8 5 18.4" },
    { length: 19.81, path: "M3.5 9.22C4.45 7.9 5.65 6.85 7.07 6.1C10.1 4.55 14 4.55 17 6.1C18.4 6.85 19.6 7.9 20.5 9.22" },
    { length: 12.11, path: "M6.2 3.97C7.9 3 9.9 2.5 12.01 2.5C14.1 2.5 15.9 2.95 17.81 3.97" }
  ]
  readonly property real ridgeTotal: {
    var total = 0
    for (var i = 0; i < ridges.length; i++) total += ridges[i].length
    return total
  }
  // How much of the print is lit, 0 to 1, drawn along the ridges from the
  // core outward. Every accepted touch lights the same length of ridge,
  // however many touches this reader asks for.
  property real filled: 0

  Behavior on filled {
    NumberAnimation { duration: Style.duration(280); easing.type: Easing.OutCubic }
  }

  Repeater {
    model: whorl.ridges

    Shape {
      id: ridge
      required property var modelData
      required property int index
      // The length of ridge before this one, and how much of this one is lit.
      readonly property real before: {
        var sum = 0
        for (var i = 0; i < index; i++) sum += whorl.ridges[i].length
        return sum
      }
      readonly property real lit: Math.max(0, Math.min(modelData.length, whorl.filled * whorl.ridgeTotal - before))

      // Drawn on the 24-unit grid and scaled up, stroke and all.
      width: 24
      height: 24
      transform: Scale { xScale: whorl.width / 24; yScale: whorl.height / 24 }
      preferredRendererType: Shape.CurveRenderer

      ShapePath {
        strokeWidth: 1
        strokeColor: Qt.rgba(1, 1, 1, 0.3)
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathSvg { path: ridge.modelData.path }
      }
      // The lit length, as the first dash of a pattern whose gap outruns
      // the ridge. Dashes are measured in stroke widths, here one unit.
      ShapePath {
        strokeWidth: 1
        strokeColor: ridge.lit > 0.01 ? whorl.tone : "transparent"
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        strokeStyle: ShapePath.DashLine
        dashPattern: [Math.max(0.01, ridge.lit), 1000]
        PathSvg { path: ridge.modelData.path }
      }
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_FINGERPRINTART_QML

install_new_file "shell/plugins/panels/fingerprint/Management.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANAGEMENT_QML'
import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons as Commons
import "EnrollmentModel.js" as Model

Item {
  id: root
  visible: false
  readonly property string helper: Quickshell.env("HEXCIRI_PATH") + "/default/fingerprint/manage.py"
  property var state: ({ readers: [], reader: "", prints: [], capacity: 0, lock: false, sudo: "custom" })
  property string reader: ""
  property string action: ""
  property var verification: null
  property bool mismatch: false
  property bool matched: false
  property string notice: ""
  readonly property bool busy: list.running || action !== ""
  property bool scanning: false
  property string verifyFinger: ""
  readonly property bool authorizing: (action === "verify" && !scanning) || action === "remove" || action === "sudo-on" || action === "sudo-off" || action === "prepare-lock"
  signal refreshed()
  signal renamed()

  function refresh(token) {
    reader = token || ""
    list.command = [helper, "list", reader]
    list.running = true
  }
  Component.onCompleted: refresh(reader)

  function run(name, command) {
    matched = false
    action = name
    worker.command = command
    worker.running = true
  }

  function verify(slot, next) {
    mismatch = false
    verification = { reader: state.reader, slot: slot, next: next || "" }
    scanning = false
    verifyFinger = slot
    notice = Commons.I18n.t("fingerprint.preparing")
    run("verify", [helper, "verify", state.reader, slot])
  }

  function cancelVerify() {
    verification = null
    action = "cancel"
    worker.running = false
  }

  function clearMismatch() {
    mismatch = false
    verification = null
    notice = ""
  }

  function changeLock(on) {
    notice = ""
    if (on) verify("any", "lock-on")
    else run("lock-off", ["hexciri-toggle", "lock-fingerprint-off", "on"])
  }

  function changeSudo(on) {
    notice = ""
    if (on) verify("any", "sudo-on")
    else sudoPam(false)
  }

  function runAuthorized(name, command, reason) {
    run(name, ["bash", "-c", 'hexciri-shell -q hexciri.polkit expect "$*" "$0"; exec pkexec "$@"', reason].concat(command))
  }

  function sudoPam(on) {
    // pkexec must always execute the root-owned copy, including in a dev shell.
    const reason = on ? Commons.I18n.t("fingerprint.authorizeSudoEnable") : Commons.I18n.t("fingerprint.authorizeSudoDisable")
    runAuthorized(on ? "sudo-on" : "sudo-off", ["/usr/share/hexciri/default/fingerprint/sudo_pam.py", on ? "enable" : "disable"], reason)
  }

  Process {
    id: list
    stdout: StdioCollector { id: result; waitForEnd: true }
    onExited: function(code) {
      try {
        if (code !== 0) throw new Error()
        root.state = JSON.parse(result.text)
        root.reader = root.state.reader
        if (root.state.error) root.notice = Commons.I18n.t("fingerprint.failNoReader")
      } catch (e) {
        root.state = { readers: [], reader: "", prints: [], capacity: 0, lock: false, sudo: "custom" }
        root.notice = Commons.I18n.t("fingerprint.manageFailed")
      }
      // A retry belongs to one reader and one slot, even after a hot unplug.
      if (root.mismatch && (root.state.reader !== root.verification.reader ||
            !root.state.prints.some(p => root.verification.slot === "any" || p.slot === root.verification.slot))) {
        root.clearMismatch()
        root.notice = Commons.I18n.t("fingerprint.manageFailed")
      }
      root.refreshed()
    }
  }

  Process {
    id: worker
    stdout: SplitParser {
      onRead: function(line) {
        if (root.action !== "verify") return
        const event = Model.parseEvent(line)
        if (!event) return
        if (event.kind === "step" && event.value === "verify") {
          root.scanning = true
          root.notice = root.state.scanType === "swipe" ? Commons.I18n.t("fingerprint.swipe") : Commons.I18n.t("fingerprint.touch")
        } else if (event.kind === "selected") {
          root.verifyFinger = event.value
        } else if (event.kind === "retry") {
          root.notice = Model.retryText(event.value, Commons.I18n)
        }
      }
    }
    onExited: function(code) {
      const action = root.action
      root.action = ""
      if (action === "cancel") root.notice = ""
      else if (code !== 0) {
        root.mismatch = action === "verify" && code === 3
        if (!root.mismatch) root.verification = null
        root.notice = root.mismatch
          ? Commons.I18n.t("fingerprint.savedNoMatch") : Commons.I18n.t("fingerprint.manageFailed")
      } else if (action === "verify") {
        const next = root.verification.next
        root.verification = null
        root.matched = true
        root.notice = Commons.I18n.t("fingerprint.matched")
        if (next === "sudo-on") { root.sudoPam(true); return }
        if (next === "lock-on") {
          if (!root.state.lockPam) {
            root.runAuthorized("prepare-lock", ["/usr/share/hexciri/bin/hexciri-setup-security-fingerprint-enroll", "enable-lock"], Commons.I18n.t("fingerprint.authorizeScreenUnlock"))
          } else {
            root.run("lock-on", ["hexciri-toggle", "lock-fingerprint-off", "off"])
          }
          return
        }
      } else if (action === "prepare-lock") {
        root.run("lock-on", ["hexciri-toggle", "lock-fingerprint-off", "off"])
        return
      } else {
        root.notice = ""
        if (action === "rename") root.renamed()
      }
      root.refresh(root.reader)
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANAGEMENT_QML

install_new_file "shell/plugins/panels/fingerprint/ManagementView.qml" 644 <<'HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANAGEMENTVIEW_QML'
import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "EnrollmentModel.js" as Model

FocusScope {
  id: view
  property string initialReader: ""
  signal closeRequested()
  signal addRequested(string reader, string finger)
  readonly property bool authorizing: ctl.authorizing
  // Enrollment and management share the same dark layer over the desktop.
  readonly property color ink: Qt.rgba(1, 1, 1, 0.86)
  readonly property color muted: Qt.rgba(1, 1, 1, 0.64)
  // Even a light theme draws this panel over a mostly black scrim.
  readonly property color visibleAccent: Util.luminance(Commons.Color.accent) >= 0.2 ? Commons.Color.accent : ink
  property string selected: ""
  property bool confirming: false
  property bool renaming: false
  readonly property bool verifying: ctl.action === "verify" || ctl.mismatch
  readonly property bool home: !entry && !verifying
  readonly property var entry: ctl.state.prints.find(p => p.slot === selected)
  readonly property bool hasPrints: ctl.state.prints.length > 0

  function label(entry) {
    return entry.name || Commons.I18n.t("fingerprint.numbered").arg(Commons.I18n.formatNumber(entry.number))
  }
  function reveal(item) {
    const flick = scroll.contentItem
    let ancestor = item
    while (ancestor && ancestor !== flick.contentItem) ancestor = ancestor.parent
    if (!ancestor || !item.visible) return
    const y = item.mapToItem(flick.contentItem, 0, 0).y
    const target = item.height > flick.height || y < flick.contentY ? y
                 : Math.max(flick.contentY, y + item.height - flick.height)
    flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, target))
  }
  function revealFocus() {
    if (view.Window.window && scroll.activeFocus) reveal(view.Window.window.activeFocusItem)
  }
  onSelectedChanged: if (scroll.contentItem) scroll.contentItem.contentY = 0

  function back() {
    if (ctl.mismatch) ctl.clearMismatch()
    else if (confirming) confirming = false
    else if (renaming) renaming = false
    else selected = ""
    forceActiveFocus()
    ctl.notice = ""
  }

  component Action: Button {
    onActiveFocusChanged: if (activeFocus) view.reveal(this)
    opacity: enabled ? 1 : 0.55
    focusable: true
    foreground: view.ink
    accent: view.ink
    borderSpec: activeFocus ? Border.flat(view.ink, 1) : bordered ? Border.flat(Qt.rgba(1, 1, 1, 0.25), 1) : Border.none()
    color: hot || activeFocus ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
    Layout.alignment: Qt.AlignHCenter
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (enabled) clicked()
  }
  component Setting: Controls.CheckBox {
    id: setting
    // A match or administrator approval can fail. Only the refreshed backend
    // state changes the native checkbox, including for accessibility actions.
    nextCheckState: () => checkState
    indicator: null
    required property string label
    property string description: ""
    Layout.fillWidth: true
    implicitHeight: Math.max(Style.space(36), contentItem.implicitHeight + 2 * verticalPadding)
    horizontalPadding: Style.space(12)
    verticalPadding: Style.space(6)
    focusPolicy: Qt.StrongFocus
    opacity: enabled ? 1 : 0.55
    onActiveFocusChanged: if (activeFocus) view.reveal(this)
    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onEnterPressed: if (enabled) clicked()
    Accessible.role: Accessible.CheckBox
    Accessible.name: label
    Accessible.description: description
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.onToggleAction: if (enabled) clicked()

    background: Rectangle {
      color: setting.hovered || setting.activeFocus ? Qt.rgba(1, 1, 1, 0.07) : "transparent"
      border.width: setting.activeFocus ? 1 : 0
      border.color: view.muted
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    contentItem: RowLayout {
      spacing: Style.space(12)
      ColumnLayout {
        Layout.fillWidth: true
        spacing: Style.space(3)
        Line {
          text: setting.label
          horizontalAlignment: Text.AlignLeft
          color: view.ink
        }
        Line {
          visible: setting.description !== ""
          text: setting.description
          horizontalAlignment: Text.AlignLeft
          color: view.muted
          font.pixelSize: Style.font.body
        }
      }
      Line {
        Layout.fillWidth: false
        text: setting.checked ? Commons.I18n.t("fingerprint.on") : Commons.I18n.t("fingerprint.off")
        color: setting.checked ? view.ink : view.muted
      }
      ToggleSwitch {
        interactive: false
        opacity: checked ? 1 : 0.48
        foreground: view.ink
        accent: view.visibleAccent
        checkedKnobColor: view.visibleAccent
        checked: setting.checked
        trackHeight: Style.space(16)
      }
    }
  }
  component Line: Text {
    Layout.fillWidth: true
    textFormat: Text.PlainText
    wrapMode: Text.Wrap
    horizontalAlignment: Text.AlignHCenter
    color: view.muted
    font.family: Style.font.family
    font.pixelSize: Style.font.body
  }

  focus: true
  Keys.onEscapePressed: {
    if (ctl.action === "verify") ctl.cancelVerify()
    else if (ctl.mismatch) back()
    else if (ctl.busy || selected === "") closeRequested()
    else back()
  }

  Management {
    id: ctl
    reader: view.initialReader
    onRenamed: { view.renaming = false; view.forceActiveFocus() }
    onRefreshed: {
      if (!view.entry) {
        view.selected = ""
        view.confirming = false
        editor.text = ""
      }
      if (!view.entry || !state.canRename) view.renaming = false
    }
  }

  Item {
    id: stage
    anchors.centerIn: parent
    width: Math.min(parent.width - Style.space(32), Style.space(396))
    readonly property real topGap: view.verifying ? Style.space(28) : Style.space(10)
    readonly property real bottomGap: view.verifying ? 0 : Style.space(12)
    readonly property real availableHeight: Math.max(0, parent.height - Style.space(24))
    // Pin the settings when a whole fingerprint row still fits above them.
    readonly property real fixedHomeHeight: Style.space(40) + header.spacing + heading.implicitHeight + topGap + bottomGap
        + homeActions.implicitHeight + footer.spacing + retryActions.implicitHeight
        + (status.visible ? status.implicitHeight + footer.spacing : 0)
    readonly property bool scrollSettings: view.home && availableHeight < fixedHomeHeight + Style.space(38)
    height: Math.min(availableHeight, header.height + topGap + content.implicitHeight + bottomGap + footer.implicitHeight)

    Column {
      id: header
      width: parent.width
      spacing: Style.space(12)

      FingerprintArt {
        anchors.horizontalCenter: parent.horizontalCenter
        // Reserve the instruction and exit action first on short screens.
        readonly property real available: stage.availableHeight - footer.implicitHeight - stage.topGap
        readonly property real controlsHeight: heading.implicitHeight + header.spacing + content.implicitHeight + stage.bottomGap
        width: Math.max(0, Math.min(implicitWidth, parent.width, view.verifying ? available : Math.max(Style.space(40), available - controlsHeight)))
        height: width
        tone: view.visibleAccent
        // These are saved prints. The ridges light on an actual match.
        filled: !view.verifying && !!view.entry && ctl.matched && ctl.verifyFinger === view.selected && ctl.notice !== "" ? 1 : 0
      }

      Line {
        id: heading
        width: parent.width
        visible: !view.verifying
        text: view.entry ? view.label(view.entry) : Commons.I18n.t("fingerprint.saved")
        font.pixelSize: Style.font.heading
      }
    }

    Controls.ScrollView {
      id: scroll
      onHeightChanged: Qt.callLater(view.revealFocus)
      onWidthChanged: Qt.callLater(view.revealFocus)
      anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: footer.top }
      anchors.topMargin: stage.topGap
      anchors.bottomMargin: stage.bottomGap
      readonly property bool overflows: contentHeight > height + 1
      leftPadding: overflows && mirrored ? Style.space(8) : 0
      rightPadding: overflows && !mirrored ? Style.space(8) : 0
      Controls.ScrollBar.horizontal.policy: Controls.ScrollBar.AlwaysOff
      Controls.ScrollBar.vertical: Controls.ScrollBar {
        parent: scroll
        anchors { top: parent.top; bottom: parent.bottom; right: parent.right }
        visible: scroll.overflows
        policy: scroll.overflows ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
        active: scroll.overflows
        implicitWidth: Style.space(4)
        minimumSize: Math.min(1, Style.space(14) / Math.max(1, height))
        padding: 0
        contentItem: Rectangle { color: view.muted; radius: width / 2 }
        background: null
      }
      contentWidth: availableWidth
      clip: true
      ColumnLayout {
        id: content
        width: scroll.availableWidth
        spacing: Style.space(10)

        ColumnLayout {
          visible: view.home
          Layout.fillWidth: true
          spacing: Style.space(2)
          Repeater {
            model: ctl.state.readers.length > 1 || !ctl.state.reader ? ctl.state.readers : []
            Action {
              required property var modelData
              Layout.fillWidth: true
              text: modelData.name
              selected: modelData.token === ctl.state.reader
              enabled: !ctl.busy
              onClicked: { ctl.notice = ""; ctl.refresh(modelData.token) }
            }
          }
          Repeater {
            model: ctl.state.prints
            Action {
              required property var modelData
              Layout.fillWidth: true
              text: view.label(modelData)
              leftAlign: true
              enabled: !ctl.busy
              Text {
                anchors { right: parent.right; rightMargin: Style.space(12); verticalCenter: parent.verticalCenter }
                textFormat: Text.PlainText
                text: view.LayoutMirroring.enabled ? "‹" : "›"
                color: view.muted
                font.family: Style.font.family
                font.pixelSize: Style.font.heading
                Accessible.ignored: true
              }
              // Leave the trailing chevron clear when a long name elides.
              horizontalPadding: Style.space(40)
              leftPadding: Style.space(12)
              onClicked: {
                view.selected = modelData.slot
                editor.text = modelData.name
                ctl.notice = ""
                view.forceActiveFocus()
              }
            }
          }

        }

        LayoutItemProxy {
          target: homeActions
          visible: stage.scrollSettings
          Layout.fillWidth: true
        }

        ColumnLayout {
          visible: !!view.entry && !view.confirming && !view.verifying
          Layout.alignment: Qt.AlignHCenter
          Layout.fillWidth: true
          enabled: !ctl.busy
          ColumnLayout {
            visible: view.renaming
            Layout.fillWidth: true
            TextField {
              id: editor
              Layout.fillWidth: true
              foreground: view.ink
              accent: view.ink
              onActiveFocusChanged: if (activeFocus) view.reveal(this)
              maximumLength: 64
              placeholderText: Commons.I18n.t("fingerprint.name")
              Accessible.name: placeholderText
              onAccepted: save.clicked()
            }
            Action {
              id: save
              bordered: true
              text: Commons.I18n.t("fingerprint.saveName")
              onClicked: ctl.run("rename", [ctl.helper, "rename", ctl.state.reader, view.selected, editor.text])
            }
          }
          GridLayout {
            Layout.fillWidth: false
            visible: !view.renaming
            Layout.alignment: Qt.AlignHCenter
            columnSpacing: Style.space(4)
            rowSpacing: Style.space(2)
            columns: rename.visible && verify.implicitWidth + rename.implicitWidth + columnSpacing <= stage.width ? 2 : 1
            Action {
              id: verify
              bordered: true
              text: Commons.I18n.t("fingerprint.verifySaved")
              onClicked: ctl.verify(view.selected)
            }
            Action {
              id: rename
              visible: !!ctl.state.canRename
              bordered: true
              text: Commons.I18n.t("fingerprint.rename")
              onClicked: {
                ctl.notice = ""
                editor.text = view.entry.name
                view.renaming = true
                editor.forceActiveFocus()
                editor.selectAll()
              }
            }
            Action {
              Layout.columnSpan: parent.columns
              Layout.topMargin: Style.space(6)
              foreground: "#ffc2bb"
              bordered: true
              text: Commons.I18n.t("fingerprint.removeSaved")
              onClicked: { ctl.notice = ""; view.confirming = true }
            }
          }
        }

        Line {
          visible: !!view.entry && view.confirming
          text: view.entry ? Commons.I18n.t("fingerprint.confirmRemove").arg(view.label(view.entry)) : ""
        }
        Action {
          visible: view.confirming
          foreground: "#ff6b6b"
          bordered: true
          enabled: !ctl.busy
          text: Commons.I18n.t("fingerprint.removeSaved")
          onClicked: ctl.run("remove", [ctl.helper, "remove", ctl.state.reader, view.selected])
        }
      }
    }

    ColumnLayout {
      id: homeActions
      spacing: Style.space(2)
      Layout.fillWidth: true
      Action {
        Layout.fillWidth: true
        leftAlign: true
        readonly property bool full: ctl.state.capacity > 0 && ctl.state.prints.length >= ctl.state.capacity
        iconText: full ? "" : "+"
        text: full ? Commons.I18n.t("fingerprint.readerFull") : Commons.I18n.t("fingerprint.add")
        enabled: !ctl.busy && ctl.state.reader !== "" && !full
        onClicked: view.addRequested(ctl.state.reader, Model.suggestFinger(ctl.state.prints.map(p => p.slot)))
      }
      Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(7)
        Layout.bottomMargin: Style.space(4)
        implicitHeight: 1
        color: Qt.rgba(1, 1, 1, 0.16)
      }
      Setting {
        label: Commons.I18n.t("fingerprint.unlockSetting")
        checked: ctl.state.lock
        enabled: !ctl.busy && (checked || view.hasPrints)
        onClicked: ctl.changeLock(!checked)
      }
      Setting {
        label: Commons.I18n.t("fingerprint.sudoSetting")
        description: ctl.state.sudo === "custom" ? Commons.I18n.t("fingerprint.customSudo") : Commons.I18n.t("fingerprint.sudoScope")
        checked: ctl.state.sudo === "on"
        enabled: !ctl.busy && ctl.state.sudo !== "custom" && (checked || view.hasPrints)
        onClicked: ctl.changeSudo(!checked)
      }
    }

    ColumnLayout {
      id: footer
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
      spacing: Style.space(10)
      LayoutItemProxy {
        target: homeActions
        visible: view.home && !stage.scrollSettings
        Layout.fillWidth: true
      }

      Line {
        id: status
        visible: ctl.notice !== ""
        font.pixelSize: view.verifying ? Style.font.heading : Style.font.body
        readonly property var requestedPrint: view.verifying && ctl.state.prints.find(p => p.slot === ctl.verifyFinger)
        color: ctl.mismatch ? "#ff9999" : view.muted
        text: ctl.mismatch && requestedPrint ? Commons.I18n.t("fingerprint.namedNoMatch").arg(view.label(requestedPrint))
              : requestedPrint && ctl.verification && ctl.verification.slot === "any" ? Commons.I18n.t("fingerprint.useSaved").arg(view.label(requestedPrint)).arg(ctl.notice) : ctl.notice
      }
      RowLayout {
        id: retryActions
        Layout.alignment: Qt.AlignHCenter
        Action {
          visible: ctl.mismatch
          bordered: true
          text: Commons.I18n.t("fingerprint.tryAgain")
          enabled: !ctl.busy
          onClicked: ctl.verify(ctl.verification.slot, ctl.verification.next)
        }
        Action {
          bordered: true
          text: ctl.action === "verify" ? Commons.I18n.t("common.cancel")
                : view.entry || ctl.mismatch ? Commons.I18n.t("fingerprint.back") : Commons.I18n.t("fingerprint.close")
          enabled: !ctl.busy || ctl.action === "verify"
          onClicked: {
            if (ctl.action === "verify") ctl.cancelVerify()
            else if (view.entry || ctl.mismatch) view.back()
            else view.closeRequested()
          }
        }
      }
    }
  }
}
HEXCIRI_EOF_SHELL_PLUGINS_PANELS_FINGERPRINT_MANAGEMENTVIEW_QML


# --- 2. Setup script: --manage opens the management view ---
step "Fingerprint management: setup --manage"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 setup --manage edit failed"; }
import sys

root = sys.argv[1]
SETUP_REL = "bin/hexciri-setup-security-fingerprint"
try:
    with open(root + "/" + SETUP_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (setup --manage)" % SETUP_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


applied = 0
old_args = "# omarchy:args=[--terminal]\n"
new_args = "# omarchy:args=[--terminal | --manage]\n"
if new_args in s:
    print("setup: --manage arg already declared, skipping")
elif s.count(old_args) != 1:
    _die("setup args anchor occurs %d times, want exactly 1" % s.count(old_args))
else:
    s = s.replace(old_args, new_args, 1)
    applied += 1
old_branch = 'if [[ ${1:-} != "--terminal" ]]; then'
new_branch = """if [[ ${1:-} == "--manage" ]]; then
  exec hexciri-shell shell summon hexciri.fingerprint '{"manage":true}'
fi

if [[ ${1:-} != "--terminal" ]]; then"""
if "'{\"manage\":true}'" in s:
    print("setup: --manage branch already present, skipping")
elif s.count(old_branch) != 1:
    _die("setup --manage anchor occurs %d times, want exactly 1" % s.count(old_branch))
else:
    s = s.replace(old_branch, new_branch, 1)
    applied += 1
if applied:
    with open(root + "/" + SETUP_REL, "w") as f:
        f.write(s)
    print("patched: setup --manage opens the management view")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 3. Enroll backend: enable-lock mode + configured status ---
step "Fingerprint management: enroll enable-lock + configured"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 enroll edit failed"; }
import sys

root = sys.argv[1]
ENROLL_REL = "bin/hexciri-setup-security-fingerprint-enroll"
try:
    with open(root + "/" + ENROLL_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (enroll enable-lock)" % ENROLL_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


applied = 0
old_args = "# omarchy:args=status | enroll <finger> | demo <finger> | demo-fail <finger>\n"
new_args = "# omarchy:args=status | enable-lock | enroll <finger> | demo <finger> | demo-fail <finger>\n"
if new_args in s:
    print("enroll: enable-lock arg already declared, skipping")
elif s.count(old_args) != 1:
    _die("enroll args anchor occurs %d times, want exactly 1" % s.count(old_args))
else:
    s = s.replace(old_args, new_args, 1)
    applied += 1
old_status = '  emit "ready"\n}'
new_status = '  [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] && emit "configured"\n  emit "ready"\n}'
if 'emit "configured"' in s:
    print("enroll: status already reports configured, skipping")
elif s.count(old_status) != 1:
    _die("enroll status anchor occurs %d times, want exactly 1" % s.count(old_status))
else:
    s = s.replace(old_status, new_status, 1)
    applied += 1
# enable-lock: called after a match when an existing enrollment needs the
# lock PAM service. Upstream calls /usr/bin/omarchy-apply-lock; Hexciri
# bins live in /usr/share/hexciri/bin, so call it by its placed path.
old_mode = 'finger=${2:-}\n\nif [[ $mode == "status" ]]; then'
new_mode = """finger=${2:-}

# Called after a match when an existing enrollment needs the lock PAM service.
if [[ $mode == "enable-lock" && $# == 1 ]]; then
  (( EUID == 0 )) && [[ ${PKEXEC_UID:-} =~ ^[0-9]+$ ]] || fail not-root
  export HEXCIRI_PATH=/usr/share/hexciri
  export PATH=/usr/share/hexciri/bin:/usr/local/sbin:/usr/local/bin:/usr/bin:/usr/sbin:/bin:/sbin
  cd / || fail secure
  "$HEXCIRI_PATH/bin/hexciri-apply-lock" && [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] || fail secure
  exit 0
fi

if [[ $mode == "status" ]]; then"""
if '"$HEXCIRI_PATH/bin/hexciri-apply-lock" && [[ -f /etc/pam.d/hexciri-lock-fingerprint ]]' in s:
    print("enroll: enable-lock already present, skipping")
elif s.count(old_mode) != 1:
    _die("enroll mode anchor occurs %d times, want exactly 1" % s.count(old_mode))
else:
    s = s.replace(old_mode, new_mode, 1)
    applied += 1
if applied:
    with open(root + "/" + ENROLL_REL, "w") as f:
        f.write(s)
    print("patched: enroll enable-lock + configured status")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 4. Remove script: drop the saved display names too ---
# A freshly enrolled print can reuse any slot, so the names must go with
# the prints, as their owner (including through sudo).
step "Fingerprint management: remove drops saved names"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 remove edit failed"; }
import sys

root = sys.argv[1]
REMOVE_REL = "bin/hexciri-remove-security-fingerprint"
try:
    with open(root + "/" + REMOVE_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (remove names)" % REMOVE_REL)
    sys.exit(0)


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


old = 'sudo rm -rf -- "/var/lib/fprint/$fingerprint_user"\n'
new = """sudo rm -rf -- "/var/lib/fprint/$fingerprint_user"

# A freshly enrolled print can reuse any of these slots. Remove the display
# names as their owner, including when this command came through sudo.
if (( EUID == 0 )); then
  sudo -H -u "#${SUDO_UID:-0}" -- /bin/sh -c 'exec /usr/bin/rm -f -- "${1:-$HOME/.local/share}/hexciri/fingerprint-names.sqlite3"' sh "${XDG_DATA_HOME:-}" ||
    echo "Could not remove the saved fingerprint names." >&2
else
  rm -f -- "${XDG_DATA_HOME:-$HOME/.local/share}/hexciri/fingerprint-names.sqlite3" ||
    echo "Could not remove the saved fingerprint names." >&2
fi
"""
if "fingerprint-names.sqlite3" in s:
    print("remove: saved names already removed, skipping")
elif s.count(old) != 1:
    _die("remove names anchor occurs %d times, want exactly 1" % s.count(old))
else:
    s = s.replace(old, new, 1)
    with open(root + "/" + REMOVE_REL, "w") as f:
        f.write(s)
    print("patched: remove drops the saved fingerprint names")
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 5. i18n: management keys (insert after patch 97's keys) ---
step "Fingerprint management: i18n keys"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 shell.json edit failed"; }
import json
import sys

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"
# (anchor line, block to insert after it); order is the PR's alphabetical
# order, each anchor is a line patch 97 already wrote.
INSERTS = [
    # "add" sorts before "allEnrolled", so it goes before patch 97's
    # block, after the agents key 97 anchored on.
    ('  "agents.windowWeekly": "Weekly",',
     '  "fingerprint.add": "Add fingerprint",'),
    ('  "fingerprint.authorize": "Set up fingerprint authentication",',
     '  "fingerprint.authorizeScreenUnlock": "Enable fingerprint screen unlock",\n'
     '  "fingerprint.authorizeSudoDisable": "Disable fingerprint authentication for sudo",\n'
     '  "fingerprint.authorizeSudoEnable": "Enable fingerprint authentication for sudo",\n'
     '  "fingerprint.back": "Back",\n'
     '  "fingerprint.backToSaved": "Back to saved fingerprints",\n'
     '  "fingerprint.close": "Done",\n'
     '  "fingerprint.confirmRemove": "Remove %1 from this reader?",\n'
     '  "fingerprint.customSudo": "Your administrator manages the sudo authentication rules.",'),
    ('  "fingerprint.failStopped": "Fingerprint setup stopped unexpectedly",',
     '  "fingerprint.manageFailed": "The change could not be completed.",\n'
     '  "fingerprint.matched": "Fingerprint matched",\n'
     '  "fingerprint.name": "Fingerprint name",\n'
     '  "fingerprint.namedNoMatch": "No match for %1",\n'
     '  "fingerprint.numbered": "Finger %1",\n'
     '  "fingerprint.off": "Off",\n'
     '  "fingerprint.on": "On",'),
    ('  "fingerprint.preparing": "Getting the reader ready",',
     '  "fingerprint.readerFull": "Reader full",\n'
     '  "fingerprint.removeSaved": "Remove fingerprint",\n'
     '  "fingerprint.rename": "Rename",'),
    ('  "fingerprint.retryShort": "Too short, try again",',
     '  "fingerprint.saveName": "Save name",\n'
     '  "fingerprint.saved": "Saved fingerprints",\n'
     '  "fingerprint.savedNoMatch": "That fingerprint didn\u2019t match.",'),
    ('  "fingerprint.secure": "Securing your system",',
     '  "fingerprint.sudoScope": "Applies to all users with saved prints.",\n'
     '  "fingerprint.sudoSetting": "Use for sudo",'),
    ('  "fingerprint.touchAgain": "Lift and touch again",',
     '  "fingerprint.tryAgain": "Try again",\n'
     '  "fingerprint.unlockSetting": "Use for screen unlock",\n'
     '  "fingerprint.useSaved": "Use %1. %2",\n'
     '  "fingerprint.verifySaved": "Verify fingerprint",'),
]
WANT_KEYS = ["fingerprint.add", "fingerprint.authorizeScreenUnlock",
             "fingerprint.authorizeSudoDisable", "fingerprint.authorizeSudoEnable",
             "fingerprint.back", "fingerprint.backToSaved", "fingerprint.close",
             "fingerprint.confirmRemove", "fingerprint.customSudo",
             "fingerprint.manageFailed", "fingerprint.matched", "fingerprint.name",
             "fingerprint.namedNoMatch", "fingerprint.numbered", "fingerprint.off",
             "fingerprint.on", "fingerprint.readerFull", "fingerprint.removeSaved",
             "fingerprint.rename", "fingerprint.saveName", "fingerprint.saved",
             "fingerprint.savedNoMatch", "fingerprint.secure", "fingerprint.sudoScope",
             "fingerprint.sudoSetting", "fingerprint.tryAgain",
             "fingerprint.unlockSetting", "fingerprint.useSaved",
             "fingerprint.verifySaved"]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
for anchor, block in INSERTS:
    if block.split("\n")[0] in text:
        print("i18n: %s already present, skipping" % block.split('"')[1])
        continue
    if text.count(anchor) != 1:
        _die("i18n anchor occurs %d times, want exactly 1: %s" % (text.count(anchor), anchor))
    text = text.replace(anchor, anchor + "\n" + block, 1)
    applied += 1
try:
    parsed = json.loads(text)
except Exception as e:  # noqa: BLE001 - any parse failure is fatal here
    _die("shell.json does not parse after edit: %s" % e)
missing = [k for k in WANT_KEYS if k not in parsed]
if missing:
    _die("shell.json missing management keys after edit: %s" % ", ".join(missing))
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d management key blocks)" % (target, applied))
print("shell.json parses (%d keys, fingerprint.* management keys present)" % len(parsed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 6. ToggleSwitch: checkedKnobColor for the management switches ---
# ManagementView sets checkedKnobColor on its switches; the property
# must exist. The knob-color line keeps patch 55's `y: root.knobInset`.
step "Fingerprint management: ToggleSwitch checkedKnobColor"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 ToggleSwitch edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/Ui/ToggleSwitch.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
old_prop = "  property color accent: Commons.Color.accent\n"
new_prop = old_prop + "  property color checkedKnobColor: Style.selectedStateColor(foreground, accent)\n"
if "checkedKnobColor" in text and new_prop in text:
    print("ToggleSwitch: checkedKnobColor already present, skipping")
elif text.count(old_prop) != 1:
    _die("ToggleSwitch accent anchor occurs %d times, want exactly 1" % text.count(old_prop))
else:
    text = text.replace(old_prop, new_prop, 1)
    applied += 1
old_knob = "      color: root.checked ? Style.selectedStateColor(root.foreground, root.accent) : Qt.darker(root.foreground, 1.25)\n"
new_knob = "      color: root.checked ? root.checkedKnobColor : Qt.darker(root.foreground, 1.25)\n"
if new_knob in text:
    print("ToggleSwitch: knob already uses checkedKnobColor, skipping")
elif text.count(old_knob) != 1:
    _die("ToggleSwitch knob anchor occurs %d times, want exactly 1" % text.count(old_knob))
else:
    text = text.replace(old_knob, new_knob, 1)
    applied += 1
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (checkedKnobColor)" % target)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 7. Lock service: per-user unlock choice, probe generations ---
# The management view's unlock switch is a per-user toggle file; the
# lock probe must honour it, and a probe that started before a
# re-lock must not settle the new lock (generation guard).
step "Fingerprint management: lock service generations + unlock toggle"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 lock Service edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/lock/Service.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ('  property bool passwordPamConfigured: false\n  property bool fingerprintConfigured: false',
     '  property bool passwordPamConfigured: false\n  property int fingerprintLockGeneration: 0\n  property bool fingerprintChoiceChecked: false\n  property bool fingerprintConfigured: false',
     'lock: generation + choice-checked properties'),
    ("""  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) fingerprintCheckProc.running = true
  }""",
     """  function refreshFingerprintStatus() {
    if (!fingerprintCheckProc.running) {
      fingerprintCheckProc.generation = fingerprintLockGeneration
      fingerprintCheckProc.running = true
    }
  }""",
     'lock: probe carries its generation'),
    ("""  function applyFingerprintProbe(text) {
    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      if (fingerprintConfigured) return""",
     """  function applyFingerprintProbe(text, generation = fingerprintLockGeneration) {
    if (generation !== fingerprintLockGeneration) {
      if (lockRequested) Qt.callLater(root.refreshFingerprintStatus)
      return
    }
    const firstProbe = !fingerprintChoiceChecked
    fingerprintChoiceChecked = true
    var status = FingerprintModel.classifyProbe(text)
    if (status === "unknown") {
      if (fingerprintConfigured) {
        if (firstProbe && lockRequested && !fingerprintRetryTimer.running) startFingerprint()
        return
      }""",
     'lock: stale probes re-probe, first probe may start fingerprint'),
    ('    resetAuthenticationState()\n    lockRequested = true',
     '    resetAuthenticationState()\n    fingerprintLockGeneration += 1\n    fingerprintChoiceChecked = false\n    lockRequested = true',
     'lock: new lock bumps the generation'),
    ('    if (!lockRequested || !sessionLock.secure || !fingerprintConfigured || fingerprintPaused) return',
     '    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused) return',
     'lock: fingerprint waits for the choice check'),
    ("""  Process {
    id: fingerprintCheckProc
    command: ["bash", "-c", "if [[ -f /etc/pam.d/hexciri-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1; then LC_ALL=C fprintd-list \\"$USER\\" 2>&1; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: root.applyFingerprintProbe(fingerprintCheckStdout.text)
  }""",
     """  Process {
    id: fingerprintCheckProc
    property int generation: 0
    command: ["bash", "-c", "if [[ ! -f $HOME/.local/state/hexciri/toggles/lock-fingerprint-off && -f /etc/pam.d/hexciri-lock-fingerprint ]] && command -v fprintd-list >/dev/null 2>&1; then LC_ALL=C fprintd-list \\"$USER\\" 2>&1; else echo no; fi"]
    stdout: StdioCollector { id: fingerprintCheckStdout; waitForEnd: true }
    onExited: root.applyFingerprintProbe(fingerprintCheckStdout.text, generation)
  }""",
     'lock: probe honours the unlock toggle + generation'),
    ('        fingerprint: root.fingerprintConfigured,\n        fingerprintUnavailable: root.fingerprintUnavailable,',
     '        fingerprint: root.fingerprintConfigured,\n        fingerprintPreferenceSupported: true,\n        fingerprintUnavailable: root.fingerprintUnavailable,',
     'lock: status reports fingerprintPreferenceSupported'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ("fingerprintLockGeneration", "fingerprintChoiceChecked",
               "fingerprintPreferenceSupported: true",
               "lock-fingerprint-off"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 8. EnrollView: share the art + the managed-add back button ---
# The whorl drawing moves to FingerprintArt.qml (shared with the
# management view); the retry text moves to EnrollmentModel.retryText.
step "Fingerprint management: EnrollView rework"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 EnrollView edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/EnrollView.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ('import QtQuick\nimport QtQuick.Shapes\nimport qs.Commons\nimport qs.Commons as Commons',
     'import QtQuick\nimport qs.Commons\nimport qs.Commons as Commons\nimport qs.Ui as Ui\nimport "EnrollmentModel.js" as Model',
     'EnrollView: imports (Ui + Model, no Shapes)'),
    ("""  readonly property string retryText: {
    switch (ctl.hint) {
    case "short": return Commons.I18n.t("fingerprint.retryShort")
    case "center": return Commons.I18n.t("fingerprint.retryCenter")
    case "lift": return Commons.I18n.t("fingerprint.retryLift")
    case "fast": return Commons.I18n.t("fingerprint.retryFast")
    case "nomatch": return Commons.I18n.t("fingerprint.retryNoMatch")
    case "again": return Commons.I18n.t("fingerprint.retryAgain")
    }
    return ""
  }""",
     '  readonly property string retryText: Model.retryText(ctl.hint, Commons.I18n)',
     'EnrollView: retryText from the model'),
    ("""  // Enter tries again after a failure. A finished run signs off by itself.
  Keys.onReturnPressed: if (view.ctl.phase === "failed") view.ctl.begin()
  Keys.onEnterPressed: if (view.ctl.phase === "failed") view.ctl.begin()""",
     """  // Enter follows the same recovery action as the button for a managed add.
  Keys.onReturnPressed: if (view.ctl.phase === "failed") view.ctl.resumeAfterFailure()
  Keys.onEnterPressed: if (view.ctl.phase === "failed") view.ctl.resumeAfterFailure()""",
     'EnrollView: Enter resumes after failure'),
    ('  Column {\n    anchors.centerIn: parent',
     '  Column {\n    id: stack\n    anchors.centerIn: parent',
     'EnrollView: stack id'),
    ('      width: Style.space(264)\n      height: width',
     '      width: backButton.visible ? Math.max(0, Math.min(whorl.implicitWidth, view.width - Style.space(32),\n                 view.height - statusLine.implicitHeight - backButton.implicitHeight - 2 * stack.spacing - Style.space(32)))\n             : whorl.implicitWidth\n      height: width',
     'EnrollView: stage shrinks for the back button'),
    ("""    Text {
      textFormat: Text.PlainText""",
     """    Text {
      id: statusLine
      textFormat: Text.PlainText""",
     'EnrollView: statusLine id'),
    ("""      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
    }
  }
}""",
     """      horizontalAlignment: Text.AlignHCenter
      wrapMode: Text.Wrap
    }

    Ui.Button {
      id: backButton
      anchors.horizontalCenter: parent.horizontalCenter
      visible: view.ctl.phase === "failed" && !!view.ctl.managedReader
      text: Commons.I18n.t("fingerprint.backToSaved")
      foreground: "white"
      bordered: true
      focusable: true
      Accessible.role: Accessible.Button
      Accessible.name: text
      Accessible.onPressAction: clicked()
      onClicked: view.ctl.resumeAfterFailure()
    }
  }
}""",
     'EnrollView: back-to-saved button'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
# The whorl drawing itself moves to FingerprintArt.qml: replace the whole
# Item block (start marker to the transmission comment) with the shared
# component. Guarded: the span must hold the ridge table.
start_marker = "    Item {\n      id: whorl\n"
end_marker = "\n      // The transmission:"
if "FingerprintArt {" in text:
    print("EnrollView: whorl already FingerprintArt, skipping")
else:
    si = text.find(start_marker)
    ei = text.find(end_marker)
    if si == -1 or ei == -1 or ei <= si:
        _die("EnrollView whorl span markers not found (start %d, end %d)" % (si, ei))
    span = text[si:ei]
    if "readonly property var ridges:" not in span or "preferredRendererType: Shape.CurveRenderer" not in span:
        _die("EnrollView whorl span does not hold the ridge table, refusing to replace")
    art = """      FingerprintArt {
        id: whorl
        anchors.fill: parent
        tone: view.tone
        filled: view.ctl.phase === "failed" ? 1 : view.ctl.progress
      }"""
    text = text[:si] + art + text[ei:]
    applied += 1
for marker in ("FingerprintArt {", "Model.retryText", "resumeAfterFailure",
               "id: statusLine", "id: backButton"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if "QtQuick.Shapes" in text:
    _die("EnrollView still imports QtQuick.Shapes after the rework")
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 9. Enrollment: managed adds run as the owner, first run stays pkexec ---
step "Fingerprint management: Enrollment rework"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 Enrollment edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/Enrollment.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ("""// The state of one fingerprint registration, driven by
// hexciri-setup-security-fingerprint-enroll. The view only reads this: which
// step, how many touches are in, and how it ended. Everything privileged
// happens in the one pkexec'd run of that helper.""",
     """// The state of one fingerprint registration, driven by
// hexciri-setup-security-fingerprint-enroll. The view only reads this: which
// step, how many touches are in, and how it ended. The first enrollment runs
// privileged setup. Additional enrollments run as the owner against one reader.""",
     'Enrollment: managed-add comment'),
    ('  property string finger: ""\n',
     '  property string finger: ""\n  property string managedReader: ""\n',
     'Enrollment: managedReader property'),
    ('  property bool cancelling: false\n  property bool pendingStart: false',
     '  property bool cancelling: false\n  signal managementRequested()\n  property bool configured: false\n  property bool pendingStart: false',
     'Enrollment: managementRequested + configured'),
    ('    pendingStart = true\n    pendingEnrolled = []',
     '    pendingStart = true\n    configured = false\n    pendingEnrolled = []',
     'Enrollment: begin resets configured'),
    ("""  function ready() {
    if (!pendingStart) return
    pendingStart = false
    enrolled = pendingEnrolled
    start()
  }""",
     """  function ready() {
    if (!pendingStart) return
    pendingStart = false
    enrolled = pendingEnrolled
    if (!demo && (enrolled.length || configured)) {
      managementRequested()
      return
    }
    start()
  }""",
     'Enrollment: existing enrollments go to management'),
    ("""  function cancel() {
    if (run.running) {""",
     """  function cancel() {
    managedReader = ""
    if (run.running) {""",
     'Enrollment: cancel clears managedReader'),
    ("""  function fail(code) {""",
     """  function resumeAfterFailure() {
    // A failed verifying touch may follow a successful enrollment. List the
    // same reader again so its newly saved print is available to verify.
    if (managedReader) {
      phase = "idle"
      managementRequested()
    } else begin()
  }

  function fail(code) {""",
     'Enrollment: resumeAfterFailure'),
    ("""        if (event.kind === "scan") root.scanType = event.value
        else if (event.kind === "finger") root.pendingEnrolled = root.pendingEnrolled.concat([event.value])""",
     """        if (event.kind === "configured") root.configured = true
        else if (event.kind === "scan") root.scanType = event.value
        else if (event.kind === "finger") root.pendingEnrolled = root.pendingEnrolled.concat([event.value])""",
     'Enrollment: status reports configured'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
# start(reader, slot): the whole function is replaced (span markers).
start_marker = "  function start() {"
end_marker = "\n  function cancel() {"
if "function start(reader, slot)" in text:
    print("Enrollment: start(reader, slot) already present, skipping")
else:
    si = text.find(start_marker)
    ei = text.find(end_marker)
    if si == -1 or ei == -1 or ei <= si:
        _die("Enrollment start() span markers not found (start %d, end %d)" % (si, ei))
    span = text[si:ei]
    if 'Model.suggestFinger(enrolled)' not in span or 'helper + " enroll " + finger' not in span:
        _die("Enrollment start() span does not hold the 97 body, refusing to replace")
    new_start = """  function start(reader, slot) {
    if (run.running) return
    managedReader = reader || ""
    if (reader) {
      stage = 0
      stages = 0
      scanType = ""
      hint = ""
      failure = ""
      dismissed = false
    }
    finger = slot || Model.suggestFinger(enrolled)
    if (finger === "") {
      phase = "full"
      return
    }
    cancelling = false
    phase = demo ? "setup" : "auth"
    var command = demo ? [helper, demoFails ? "demo-fail" : "demo", finger] : ["pkexec", helper, "enroll", finger]
    // The polkit agent labels the prompt for this exact command line with the
    // reason. The helper's stderr, and pkexec's own, is the log of this run.
    if (reader) {
      command = [Quickshell.env("HEXCIRI_PATH") + "/default/fingerprint/manage.py", "add", reader, finger]
    }
    run.command = ["bash", "-c", 'mkdir -p "${0%/*}"; [[ -z $1 ]] || hexciri-shell -q hexciri.polkit expect "$1" "$2"; shift 2; exec "$@" 2>"$0"',
      logPath, (demo || reader) ? "" : helper + " enroll " + finger, reason].concat(command)
    run.running = true
  }"""
    text = text[:si] + new_start + text[ei:]
    applied += 1
for marker in ("managedReader", "managementRequested", "resumeAfterFailure",
               "function start(reader, slot)", "manage.py"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 10. EnrollmentModel: configured + selected events, shared retryText ---
step "Fingerprint management: EnrollmentModel rework"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 EnrollmentModel edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/EnrollmentModel.js"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ('  var bare = ["enrolled", "matched", "done", "ready"].indexOf(kind) !== -1',
     '  var bare = ["enrolled", "matched", "done", "ready", "configured"].indexOf(kind) !== -1',
     'Model: configured is a bare event'),
    ("""  case "fail":
    return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
  case "finger":""",
     """  case "fail":
    return /^[a-z][a-z-]*$/.test(value) ? { kind: kind, value: value } : null
  case "selected":
    return value === "any" || FINGERS.indexOf(value) !== -1 ? { kind: kind, value: value } : null
  case "finger":""",
     'Model: selected event'),
    ("""  case "enrolled":
  case "matched":
  case "done":
  case "ready":""",
     """  case "enrolled":
  case "matched":
  case "done":
  case "configured":
  case "ready":""",
     'Model: configured parses'),
    ("""// How a failure is shown:""",
     """// Shared by enrollment and a separate verification of a saved print.
function retryText(hint, I18n) {
  switch (hint) {
  case "short": return I18n.t("fingerprint.retryShort")
  case "center": return I18n.t("fingerprint.retryCenter")
  case "lift": return I18n.t("fingerprint.retryLift")
  case "fast": return I18n.t("fingerprint.retryFast")
  case "nomatch": return I18n.t("fingerprint.retryNoMatch")
  case "again": return I18n.t("fingerprint.retryAgain")
  }
  return ""
}

// How a failure is shown:""",
     'Model: shared retryText'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ('"configured"', 'case "selected":', 'function retryText'):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 11. Panel: managing mode + management loader ---
step "Fingerprint management: Panel managing mode"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 98 Panel edit failed"; }
import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/panels/fingerprint/Panel.qml"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _apply(text, old, new, label):
    if new in text:
        print("%s: already present, skipping" % label)
        return text, 0
    if text.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (label, text.count(old)))
    return text.replace(old, new, 1), 1


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
REPLACEMENTS = [
    ('// status line. Summoning it registers the next free finger, running the whole',
     '// status line. Existing enrollments open the management view. First-time users\n// register the next free finger, running the whole',
     'Panel: managing comment'),
    ('  property bool opened: false\n',
     '  property bool opened: false\n  property bool managing: false\n',
     'Panel: managing property'),
    ("""    root.veil = 1
    root.opened = true
    enrollment.begin()""",
     """    root.veil = 1
    root.managing = false
    root.opened = true
    if (payload.manage === true) root.managing = true
    else enrollment.begin()""",
     'Panel: open honours {"manage":true}'),
    ("""  function close() {
    root.opened = false
    enrollment.cancel()""",
     """  function close() {
    root.opened = false
    root.managing = false
    enrollment.cancel()""",
     'Panel: close clears managing'),
    ("""  Enrollment {
    id: enrollment
    reason: Commons.I18n.t("fingerprint.authorize")""",
     """  Enrollment {
    id: enrollment
    onManagementRequested: root.managing = true
    reason: Commons.I18n.t("fingerprint.authorize")""",
     'Panel: enrollment routes to management'),
    ('      if (!root.opened || failureKind === "" || failureKind === "line") return',
     '      if (!root.opened || managedReader || failureKind === "" || failureKind === "line") return',
     'Panel: managed failures stay in the view'),
    ("""    visible: root.opened && enrollment.phase !== "idle" && enrollment.phase !== "auth\"""",
     """    visible: root.opened && (root.managing ? !(manager.item && manager.item.authorizing)
                                          : enrollment.phase !== "idle" && enrollment.phase !== "auth")""",
     'Panel: window shows for managing too'),
    ("""    onVisibleChanged: {
      if (visible) Qt.callLater(function() {
        if (root.opened && window.visible) view.transmit()
      })
    }""",
     """    onVisibleChanged: {
      if (visible) Qt.callLater(function() {
        if (!root.opened || !window.visible) return
        if (root.managing && manager.item) manager.item.forceActiveFocus()
        else if (!root.managing) view.transmit()
      })
    }""",
     'Panel: focus follows the mode'),
    ('        onClicked: if (!enrollment.busy) root.dismiss()',
     '        onClicked: if (!root.managing && !enrollment.busy) root.dismiss()',
     'Panel: no stray-click dismiss while managing'),
    ("""    }

    EnrollView {
      id: view
      anchors.fill: parent
      ctl: enrollment""",
     """    }

    Loader {
      id: manager
      focus: active
      onLoaded: if (window.visible) item.forceActiveFocus()
      anchors.fill: parent
      active: root.opened && root.managing
      sourceComponent: ManagementView {
        initialReader: enrollment.managedReader
        onCloseRequested: root.dismiss()
        onAddRequested: function(reader, finger) {
          root.managing = false
          enrollment.start(reader, finger)
        }
      }
    }

    EnrollView {
      id: view
      anchors.fill: parent
      visible: !root.managing
      ctl: enrollment""",
     'Panel: management loader + EnrollView hides while managing'),
]
for _old, _new, _label in REPLACEMENTS:
    text, _n = _apply(text, _old, _new, _label)
    applied += _n
for marker in ("property bool managing", "onManagementRequested",
               "id: manager", "visible: !root.managing",
               "payload.manage === true"):
    if marker not in text:
        _die("marker missing after edit: %s" % marker)
if applied:
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (%d edits)" % (target, applied))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation: syntax + backend fixtures + panel event model ---
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint" || die "bash -n failed on bin/hexciri-setup-security-fingerprint"
bash -n "$FORK_OUT/bin/hexciri-setup-security-fingerprint-enroll" || die "bash -n failed on bin/hexciri-setup-security-fingerprint-enroll"
bash -n "$FORK_OUT/bin/hexciri-remove-security-fingerprint" || die "bash -n failed on bin/hexciri-remove-security-fingerprint"
python3 -c "import json,sys; json.load(open(sys.argv[1], encoding='utf-8'))" "$FORK_OUT/default/i18n/en/shell.json" || die "JSON invalid after edit: default/i18n/en/shell.json"
# The three new .py files: syntax only for manage.py (it needs gi + a
# live fprintd/D-Bus, neither present here); sudo_pam + names get the
# upstream fixture behaviour run against temp files, no root needed.
for _py in default/fingerprint/manage.py default/fingerprint/names.py default/fingerprint/sudo_pam.py; do
  python3 -c "import py_compile,sys; py_compile.compile(sys.argv[1], cfile='/tmp/hexciri98-pycheck.pyc', doraise=True)" "$FORK_OUT/$_py" || die "py_compile failed on $_py"
done
rm -f /tmp/hexciri98-pycheck.pyc
python3 - "$FORK_OUT" <<'PY' || die "fingerprint backend fixture tests failed"
import importlib.util
import os
import sqlite3
import sys
import tempfile
from pathlib import Path

root = sys.argv[1]


def load(rel, name):
    spec = importlib.util.spec_from_file_location(name, root + "/" + rel)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


sudo_pam = load("default/fingerprint/sudo_pam.py", "sudo_pam")
names = load("default/fingerprint/names.py", "names")

# sudo_pam: a stock Arch sudo stack gains the gate + fprintd pair, and
# loses them again; a FIDO2 line at either end is recognised; anything
# else is "custom" and never edited. (Upstream fixtures: sudo-test.py.)
with tempfile.TemporaryDirectory() as d:
    pam = Path(d) / "sudo"
    pam.write_bytes(b"#%PAM-1.0\nauth            include         system-auth\naccount         include         system-auth\npassword        include         system-auth\nsession         include         system-auth\n")
    assert sudo_pam.enabled(pam) is False
    sudo_pam.configure(pam, True)
    assert sudo_pam.enabled(pam) is True
    lines = pam.read_bytes().splitlines()
    # The #%PAM-1.0 header stays first; the gate + fprintd pair follow it.
    assert lines[1] == sudo_pam.GATE and lines[2] == sudo_pam.FINGERPRINT
    sudo_pam.configure(pam, True)  # already on: no-op, same bytes
    assert sudo_pam.enabled(pam) is True
    sudo_pam.configure(pam, False)
    assert sudo_pam.enabled(pam) is False
    assert b"pam_fprintd" not in pam.read_bytes()
    # FIDO2 first (setup-security-fido2 ran after fingerprint)...
    pam.write_bytes(b"auth    sufficient pam_u2f.so cue authfile=/etc/fido2/fido2\n"
                    + sudo_pam.GATE + b"\n" + sudo_pam.FINGERPRINT + b"\n"
                    b"auth include system-auth\naccount include system-auth\n")
    assert sudo_pam.enabled(pam) is True
    # ...and FIDO2 last (fingerprint ran after FIDO2).
    pam.write_bytes(sudo_pam.GATE + b"\n" + sudo_pam.FINGERPRINT + b"\n"
                    b"auth    sufficient pam_u2f.so cue authfile=/etc/fido2/fido2\n"
                    b"auth include system-auth\naccount include system-auth\n")
    assert sudo_pam.enabled(pam) is True
    # Custom stack: recognised as custom, never edited.
    pam.write_bytes(b"auth required pam_unix.so\n")
    assert sudo_pam.enabled(pam) is None
    try:
        sudo_pam.configure(pam, True)
        raise SystemExit("custom stack was edited, refusing")
    except ValueError as e:
        assert "Custom sudo PAM" in str(e)
    # Gate path is the fork's, identical to patch 40's helper line.
    helper = (root + "/bin/hexciri-apply-fingerprint-pam")
    assert sudo_pam.GATE.decode() in open(helper).read(), "gate drifted from hexciri-apply-fingerprint-pam"

# names: slots get stable numbers, renames stick, removed slots prune.
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"] = d
    store = names.Names("Goodix")
    rows = store.sync(["right-index-finger", "left-thumb"])
    assert rows == {"right-index-finger": (1, None), "left-thumb": (2, None)}, rows
    store.rename("right-index-finger", "Index")
    rows = store.sync(["right-index-finger", "left-thumb", "right-thumb"])
    assert rows["right-index-finger"] == (1, "Index"), rows
    assert rows["right-thumb"][0] == 3, rows
    rows = store.sync(["left-thumb"])  # the other two slots pruned
    assert rows == {"left-thumb": (2, None)}, rows
    db = sqlite3.connect(Path(d) / "hexciri/fingerprint-names.sqlite3")
    assert db.execute("SELECT COUNT(*) FROM names").fetchone()[0] == 1
print("fingerprint backend fixtures passed (sudo_pam enable/disable/FIDO/custom + names sync/rename/prune)")
PY
# EnrollmentModel.js: node --check plus the 97 assertions and the 98
# additions (configured + selected events, shared retryText).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "node --check failed on EnrollmentModel.js"
  node -e '
const fs = require("fs");
// Upstream does not export retryText (QML exposes every top-level
// function of an imported .js file), so load the file as a function
// body and pull the top-level names out instead of require()ing it.
const m = new Function(fs.readFileSync(process.argv[1], "utf8") + "; return { FINGERS, STEPS, parseEvent, failureKind, progress, suggestFinger, retryText };")();
const eq = (a, b, w) => { if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(w + ": got " + JSON.stringify(a) + ", want " + JSON.stringify(b)); };
eq(m.parseEvent("configured"), {kind:"configured",value:""}, "configured is a bare event");
eq(m.parseEvent("selected any"), {kind:"selected",value:"any"}, "verify-any selects");
eq(m.parseEvent("selected right-thumb"), {kind:"selected",value:"right-thumb"}, "a saved finger selects");
eq(m.parseEvent("selected nose"), null, "an unknown finger never selects");
eq(m.parseEvent("stage 4"), {kind:"stage",value:4}, "a touch is a count");
eq(m.parseEvent("step <img src=x>"), null, "an unknown step is dropped");
eq(m.failureKind("no-match"), "line", "a failed verify is explained on the panel");
eq(m.failureKind("packages"), "log", "a failed install opens the log");
eq(m.failureKind("platform"), "terminal", "a reader its platform keeps off goes to the terminal setup");
const I18n = { t: (k) => k };
eq(m.retryText("short", I18n), "fingerprint.retryShort", "short retry text");
eq(m.retryText("center", I18n), "fingerprint.retryCenter", "center retry text");
eq(m.retryText("lift", I18n), "fingerprint.retryLift", "lift retry text");
eq(m.retryText("fast", I18n), "fingerprint.retryFast", "fast retry text");
eq(m.retryText("nomatch", I18n), "fingerprint.retryNoMatch", "no-match retry text");
eq(m.retryText("again", I18n), "fingerprint.retryAgain", "plain retry text");
eq(m.retryText("sideways", I18n), "", "an unknown hint reads as no retry text");
eq(m.progress("enroll", 6, 12), 0.5, "the print fills with the touches");
eq(m.suggestFinger([]), "right-index-finger", "the first finger is the right index");
eq(m.suggestFinger(m.FINGERS), "", "ten enrolled fingers leave none to register");
console.log("fingerprint management event model: 20 assertions passed");
' "$FORK_OUT/shell/plugins/panels/fingerprint/EnrollmentModel.js" || die "EnrollmentModel.js assertions failed"
else
  warn "node not found, skipping EnrollmentModel.js checks"
fi
# QML brace-balance smoke check (no qmllint in this VM): strip // and /* */
# comments and quoted strings, then {} () [] must balance per file.
python3 - "$FORK_OUT" <<'PY' || die "QML balance check failed"
import re
import sys

root = sys.argv[1]
files = ["shell/plugins/panels/fingerprint/Panel.qml",
         "shell/plugins/panels/fingerprint/EnrollView.qml",
         "shell/plugins/panels/fingerprint/Enrollment.qml",
         "shell/plugins/panels/fingerprint/FingerprintArt.qml",
         "shell/plugins/panels/fingerprint/Management.qml",
         "shell/plugins/panels/fingerprint/ManagementView.qml"]
for rel in files:
    with open(root + "/" + rel, encoding="utf-8") as f:
        text = f.read()
    text = re.sub(r"/\*.*?\*/", "", text, flags=re.S)
    text = re.sub(r"//[^\n]*", "", text)
    text = re.sub(r'"(?:\\.|[^"\\])*"', '""', text)
    text = re.sub(r"'(?:\\.|[^'\\])*'", "''", text)
    for a, b in (("{", "}"), ("(", ")"), ("[", "]")):
        if text.count(a) != text.count(b):
            print("ERROR: %s: unbalanced %s/%s (%d vs %d)" % (rel, a, b, text.count(a), text.count(b)), file=sys.stderr)
            sys.exit(1)
print("QML balance check passed (%d files)" % len(files))
PY

printf 'fingerprint management patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  fingerprint management: saved prints, rename/verify/remove, unlock + sudo switches (PR #20348 rework onto 97)"
