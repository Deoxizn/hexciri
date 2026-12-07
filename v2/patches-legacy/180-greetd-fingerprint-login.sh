#!/usr/bin/env bash
# Hexciri fork patch 180: fingerprint login at the greetd greeter.
#
# Upstream Omarchy 4.6 has no fingerprint support at the greeter at all:
# its fingerprint work is the lock screen (hexciri-lock, D-Bus fprintd
# probing) and the sudo/polkit PAM stacks (hexciri-apply-fingerprint-pam).
# Patch 179 ported the greetd greeter, whose only PAM conversation was the
# single password prompt, so pam_fprintd had no prompt to answer there.
# This patch wires it, reusing the order the old SDDM login proved
# (2026-11-24, install.sh "SDDM fingerprint"): pam_unix FIRST, so a
# correct password logs in at once and never waits on the reader; only an
# empty or wrong password falls through to the reader. The greeter submits
# an empty password when the user presses Enter on an empty field, which
# is the fingerprint attempt: touch the reader within 10 seconds.
#
# What it does:
#   * Replaces FORK_OUT/etc/pam.d/hexciri-login (patch 179's version) with
#     a stack that tries, in order: faillock preauth, pam_unix (success
#     skips the gate, the reader and the greetd include), the fingerprint
#     skip gate, pam_fprintd (sufficient, timeout=10, max-tries=1), then
#     the greetd include (system-auth: password again via try_first_pass,
#     which fails silently on the already-tried password) and the keyring
#     lines, unchanged. faillock preauth runs before the first pam_unix
#     because the success jump skips system-auth (and its preauth) on a
#     correct password; without it a locked-out account could still log in
#     with the right password.
#   * New bin/hexciri-greeter-fingerprint-skip: the pam_exec gate. Exits 0
#     (skip pam_fprintd) when there is no reader, no enrolled prints for
#     $PAM_USER, the lid is shut, or fprintd is unavailable; exits 1
#     (attempt the reader) only when a reader is present AND prints are
#     enrolled AND the lid is open. It runs as root inside PAM, so
#     fprintd-list can list the login user's prints. Any failure degrades
#     to password-only, never to a login failure. Machines without a
#     reader never wait on it: the gate skips the reader before PAM ever
#     asks it anything, so password login is byte-identical to patch 179.
#   * Greeter (default/splash/ui/greeter.qml): the pending-password
#     sentinel becomes null, because "" is now a real submission (the
#     empty-password fingerprint attempt); PAM info messages (pam_fprintd's
#     "place your finger" note, retry notes) are shown under the field
#     through the existing message slot; an unexpected later prompt is
#     answered with "" (the reader ignores the answer and waits for a
#     finger; a real second password prompt fails cleanly on it) instead
#     of cancelling the session; and a fingerprint hint shows while the
#     field is up when /var/lib/hexciri/login/fingerprint exists.
#   * install.sh edit: a flag step after the SDDM fingerprint step writes
#     (or removes) /var/lib/hexciri/login/fingerprint from the same
#     reader+enrolled probes, on every install/update. The greeter runs as
#     the greeter user and cannot ask fprintd about another user's prints,
#     so the flag is what it reads; the PAM gate is the live check, so a
#     stale flag only hides or shows the hint. Enrolling prints takes
#     effect for the PAM path at once; the hint appears at the next
#     update.
#
# Not changed:
#   * fprintd is already in CORE_PKGS (install.sh), so no package change.
#   * The SDDM fingerprint and keyring steps stay as they are (patch 179
#     left them alone; they no-op when /etc/pam.d/sddm is gone). The
#     fingerprint setup script is untouched: enrollment works as before,
#     the hint just refreshes at the next update.
#   * A fingerprint login carries no password, so the login keyring stays
#     locked that session (same limit the SDDM keyring step documents):
#     log in with the password to unlock it.
#   * Autologin is unaffected: it calls pam_setcred with no
#     pam_authenticate, so the auth stack never runs there.
#   * No hardcoded hardware, no machine-specific paths. The reader probe
#     is fprintd-list for $PAM_USER; the lid check reuses
#     hexciri-hw-laptop-closed like sudo/polkit do.
#
# Standalone: bash v2/patches/180-greetd-fingerprint-login.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. Requires patch 179 already applied (greeter.qml and
#   etc/pam.d/hexciri-login must exist); dies otherwise.
#
# Sim: ~/workspace/greetd-port-work/sim/sim180.py

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "180-greetd-fingerprint-login.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
fork_detail() {
  : >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  printf '[hexciri] %s\n' "$1" >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  if [[ "${HEXCIRI_INSTALL_VERBOSE:-0}" == "1" || "${HEXCIRI_UPDATE_VERBOSE:-0}" == "1" ]]; then
    printf '[hexciri] %s\n' "$1"
  fi
}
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
# Replace a file this patch owns (patch 179's hexciri-login): skip when the
# content is already the new one, overwrite when it is the old one (or any
# other content: FORK_OUT is regenerated every install, so there is no
# user content to preserve here).
replace_file() {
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
    printf 'patched: replaced %s\n' "$rel" >>"$_patch_log"
  else
    printf 'patched: created %s\n' "$rel" >>"$_patch_log"
  fi
  mkdir -p "$(dirname "$dest")"
  mv "$tmp" "$dest"
  chmod "$mode" "$dest"
  CHANGED=$((CHANGED + 1))
}
# --- Fingerprint login at the greetd greeter (patch 180) ---

# 1. The skip gate: exit 0 means "no usable reader, skip pam_fprintd",
# exit 1 means "reader + enrolled prints + lid open, attempt it".
install_new_file "bin/hexciri-greeter-fingerprint-skip" 755 <<'HEXCIRI_EOF_180_BIN_HEXCIRI_GREETER_FINGERPRINT_SKIP'
#!/bin/bash
# hexciri:summary=Skip fingerprint at the greetd login screen when no reader or prints
# hexciri:hidden=true
#
# pam_exec gate for /etc/pam.d/hexciri-login (patch 180): PAM runs this as
# root, so fprintd-list can list the login user's prints. Exit 0 skips
# pam_fprintd, exit 1 attempts it. Any failure degrades to password-only,
# never to a login failure. HEXCIRI_LID_CLOSED_BIN overrides the lid
# helper path (tests); default is the fork's renamed upstream helper.
set -euo pipefail

LID_CLOSED_BIN="${HEXCIRI_LID_CLOSED_BIN:-/usr/share/hexciri/bin/hexciri-hw-laptop-closed}"

# Lid shut: the reader is unreachable (same gate as sudo/polkit).
if [ -x "$LID_CLOSED_BIN" ] && "$LID_CLOSED_BIN" 2>/dev/null; then
  exit 0
fi

# No fprintd tooling, or no login user named: no attempt.
command -v fprintd-list >/dev/null 2>&1 || exit 0
[ -n "${PAM_USER:-}" ] || exit 0

# Enrolled prints for the login user? fprintd-list prints one
# " - #N: <finger>" line per enrolled print (same shape install.sh's
# hexciri_finger_enrolled greps for). Anything else (no device, no
# prints, a wedged daemon) means password-only. Bounded: a stalled
# fprintd must not hold up the login screen.
if timeout 5 fprintd-list "$PAM_USER" 2>/dev/null | grep -qE '^[[:space:]]*-[[:space:]]*#[0-9]+:'; then
  exit 1
fi
exit 0
HEXCIRI_EOF_180_BIN_HEXCIRI_GREETER_FINGERPRINT_SKIP

# 2. The login PAM service, with the fingerprint path (replaces 179's).
replace_file "etc/pam.d/hexciri-login" 644 <<'HEXCIRI_EOF_180_ETC_PAM_D_HEXCIRI_LOGIN'
#%PAM-1.0
# The sessions greetd starts, from the login screen and as autologin
# (hexciri-system-login names this service): greetd's own stack, after the
# session type and desktop, which pam_systemd records with logind. greetd sets
# neither, and pam_systemd would otherwise take the VT's type, tty.
# pam_gnome_keyring unlocks an existing login.keyring on password logins (guarded
# so passwordless Default_keyring installs never create one) and socket-activates
# gnome-keyring-daemon during session open (after pam_systemd) before apps start.
# ignore=ignore on the guard: autologin calls pam_setcred with no pam_authenticate, and
# pam_exec's PAM_IGNORE there, taken by default=1, would become the stack's result.
#
# Fingerprint (patch 180), same order as the old SDDM login (2026-11-24):
# pam_unix first, so a correct password logs in at once and never waits on
# the reader; only an empty or wrong password falls through to the reader.
# The greeter submits an empty password when the user presses Enter on an
# empty field, which is the fingerprint attempt: touch the reader within
# 10 seconds (timeout=10, max-tries=1). faillock preauth runs before the
# first pam_unix because the success=3 jump skips system-auth (and its
# preauth) on a correct password; without it a locked-out account could
# still log in with the right password. The skip gate exits 0 when there
# is no reader, no enrolled prints for $PAM_USER, or the lid is shut, so
# machines without fingerprint hardware never wait on the reader. A
# fingerprint login carries no password, so the login keyring stays locked
# that session (same limit the SDDM keyring step documents).
auth      requisite                   pam_faillock.so preauth silent
auth      [success=3 new_authtok_reqd=3 default=ignore] pam_unix.so try_first_pass likeauth nullok
auth      [success=1 default=ignore]  pam_exec.so quiet /usr/share/hexciri/bin/hexciri-greeter-fingerprint-skip
auth      sufficient                  pam_fprintd.so timeout=10 max-tries=1
auth      include                     greetd
auth      [success=ignore ignore=ignore default=1]  pam_exec.so quiet quiet_log /bin/sh -c [PATH=/usr/bin; test -n "$PAM_USER" && home=$(getent passwd "$PAM_USER" | cut -d: -f6) && test -n "$home" && test -f "$home/.local/share/keyrings/login.keyring"]
-auth     optional                    pam_gnome_keyring.so
account   include                     greetd
session   required                    pam_env.so conffile=/usr/share/hexciri/default/splash/login-session.env readenv=0
session   include                     greetd
-session  optional                    pam_gnome_keyring.so auto_start
HEXCIRI_EOF_180_ETC_PAM_D_HEXCIRI_LOGIN

# 3. Greeter QML edits (patch-178 pattern: python anchored exact-once
# edits). Requires patch 179's greeter.qml; dies if it is not there.
_GREETER="$FORK_OUT/default/splash/ui/greeter.qml"
[ -f "$_GREETER" ] || die "default/splash/ui/greeter.qml not in FORK_OUT, patch 179 must run first"
[ -f "$FORK_OUT/etc/pam.d/hexciri-login" ] || die "etc/pam.d/hexciri-login not in FORK_OUT, patch 179 must run first"
_PY_OUT="$(mktemp)"
python3 - "$_GREETER" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 180 greeter.qml edit failed"; }
import sys

path = sys.argv[1]
s = open(path).read()


def _die(msg):
    print("patch 180: " + msg, file=sys.stderr)
    sys.exit(1)


def edit(label, old, new, marker):
    global s
    # Idempotent (patch 178 pattern): if the marker (a string only the new
    # text has) is already present and the old text is gone, skip it.
    if marker in s and old not in s:
        print("%s: already present, skipping" % label)
        return False
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (label, path, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)
    return True


# G1. Pending sentinel null ("" is a real submission now), the PAM note,
# the fingerprint flag, and the message line Splash.qml already draws.
edit("greeter pending sentinel + fingerprint hint",
     """  // password: the field. progress: while greetd checks it and starts the
  // session.
  property string phase: "password"
  readonly property Password password: Password {
    editable: root.phase === "password"
  }
  property real progress: 0
  property string pending: ""
""",
     """  // password: the field. progress: while greetd checks it and starts the
  // session.
  property string phase: "password"
  readonly property Password password: Password {
    editable: root.phase === "password"
  }
  property real progress: 0
  // The submitted password, null while none is in flight: null is the
  // sentinel, because an empty string is a real submission (an empty
  // password is the fingerprint attempt: PAM tries the reader after
  // pam_unix fails on it).
  property var pending: null
  // PAM's last info message while an attempt runs (pam_fprintd's "place
  // your finger" note, retry notes), shown under the field; empty when
  // nothing is running.
  property string authNote: ""
  // Whether a fingerprint reader with enrolled prints was seen at
  // install/update time (/var/lib/hexciri/login/fingerprint, written by
  // install.sh). Only the hint reads it; the PAM gate in hexciri-login
  // is the live check, so a stale flag only hides or shows the hint.
  readonly property bool fingerprintAvailable: fingerprintFlag.text().trim() === "fingerprint"
  // The line under the field or the progress bar: the PAM note while an
  // attempt runs, else the fingerprint hint while the field is up.
  // Splash.qml already draws shell.message there.
  readonly property string message: authNote !== "" ? authNote
    : (fingerprintAvailable && phase === "password"
      ? "Press Enter on an empty password to use the fingerprint reader" : "")
""",
     "property var pending: null")

# G2. The flag file reader (same FileView shape SplashColors.qml uses).
# The anchor runs through the following function line, so the old text is
# gone after the first run: a pure insertion after pointerOn would match
# again and duplicate the FileView on every re-run.
edit("greeter fingerprint flag FileView",
     """  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  function refuse() {
""",
     """  Process {
    id: pointerOn
    command: ["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"]
  }

  FileView {
    id: fingerprintFlag
    path: "/var/lib/hexciri/login/fingerprint"
    blockLoading: true
    printErrors: false
  }

  function refuse() {
""",
     'path: "/var/lib/hexciri/login/fingerprint"')

# G3. Dismiss clears a stale PAM note with the field.
edit("greeter dismiss clears authNote",
     """  function dismiss() {
    password.clear()
  }
""",
     """  function dismiss() {
    password.clear()
    authNote = ""
  }
""",
     'password.clear()\n    authNote = ""')

# G4. Refuse resets the sentinel and the note, so the hint comes back.
edit("greeter refuse resets pending + authNote",
     """  function refuse() {
    pending = ""
    password.failed = true
    phase = "password"
    fakeProgress.stop()
    progress = 0
  }
""",
     """  function refuse() {
    pending = null
    authNote = ""
    password.failed = true
    phase = "password"
    fakeProgress.stop()
    progress = 0
  }
""",
     'pending = null\n    authNote = ""')

# G5. Answer PAM's messages: info text is shown, password prompts are
# answered with the submission, and anything asked after that gets an
# empty answer (pam_fprintd's own prompt, which it ignores while it waits
# for a finger; a real second password prompt fails cleanly on it).
edit("greeter onAuthMessage shows PAM notes + empty fallback",
     """    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) return
      // PAM asks for the password once. Anything it asks after that (a new
      // password for an expired one, say) has no answer here.
      if (root.pending === "") {
        Greetd.cancelSession()
        root.refuse()
        return
      }
      Greetd.respond(root.pending)
      root.pending = ""
    }
""",
     """    function onAuthMessage(message, error, responseRequired, echoResponse) {
      if (!responseRequired) {
        // PAM info/error text while an attempt runs: pam_fprintd's
        // "place your finger" note and retry notes, faillock notes.
        root.authNote = message
        return
      }
      // PAM asks for the password. Anything it asks after the submitted
      // one gets an empty answer: pam_fprintd's own prompt ignores it
      // and waits for a finger, and a real second password prompt fails
      // cleanly on it.
      if (root.pending === null) {
        Greetd.respond("")
        return
      }
      Greetd.respond(root.pending)
      root.pending = null
    }
""",
     'Greetd.respond("")')

open(path, "w").write(s)
print("patch 180: greeter.qml edits applied")
PY
rm -f "$_PY_OUT"

# 4. install.sh edit: the fingerprint flag step, after the SDDM fingerprint
# step (same probes), before the SDDM keyring step.
_PY_OUT="$(mktemp)"
python3 - "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 180 install.sh edit failed"; }
import sys

installer_dir = sys.argv[1]
path = installer_dir + "/install.sh"
s = open(path).read()
orig = s

seen = []


def _die(msg):
    print("patch 180: " + msg, file=sys.stderr)
    sys.exit(1)


def edit(label, old, new, marker):
    global s
    # Idempotent (patch 178 pattern): if the marker (a string only the new
    # text has) is already present, this edit already applied; skip it.
    if marker in s:
        print("%s: already present, skipping" % label)
        seen.append(label)
        return False
    if s.count(old) != 1:
        _die("%s anchor not found exactly once in %s (count %d)" % (label, path, s.count(old)))
    s = s.replace(old, new, 1)
    print("patched: %s" % label)
    seen.append(label)
    return True


edit("greetd-fingerprint-flag-step",
     'fi\n# --- SDDM keyring auto-unlock (Brave password prompt, 2026-11-24) ---',
     '# --- Greetd fingerprint hint (patch 180) ---\n'
     '# The greetd login screen shows its fingerprint hint only when a reader\n'
     '# is present and prints are enrolled for the login user; the flag file is\n'
     '# what the greeter reads, because it runs as the greeter user and cannot\n'
     '# ask fprintd about another user\'s prints. The PAM gate in\n'
     '# /etc/pam.d/hexciri-login is the live check, so a stale flag only ever\n'
     '# hides or shows the hint: fingerprint login itself still works through\n'
     '# an empty-password Enter, and a machine without a reader is unaffected.\n'
     '# Runs on every install/update, so enrolling or removing prints takes\n'
     '# effect at the next update (enrollment itself needs no update: the PAM\n'
     '# gate checks the live state on every login).\n'
     'step "Writing the greetd fingerprint flag"\n'
     'sudo mkdir -p /var/lib/hexciri/login 2>/dev/null || true\n'
     'if hexciri_has_fingerprint_reader && hexciri_finger_enrolled; then\n'
     '  if printf \'fingerprint\n\' | sudo tee /var/lib/hexciri/login/fingerprint >/dev/null 2>&1 && sudo chmod 644 /var/lib/hexciri/login/fingerprint 2>/dev/null; then\n'
     '    info "Greetd fingerprint hint on: reader + enrolled prints found"\n'
     '  else\n'
     '    warn "could not write /var/lib/hexciri/login/fingerprint, greetd fingerprint hint stays off"\n'
     '  fi\n'
     'else\n'
     '  sudo rm -f /var/lib/hexciri/login/fingerprint 2>/dev/null || true\n'
     '  info "Greetd fingerprint hint off: no reader or no enrolled prints"\n'
     'fi\n'
     'fi\n'
     '# --- SDDM keyring auto-unlock (Brave password prompt, 2026-11-24) ---',
     'Greetd fingerprint hint (patch 180)')

if not seen:
    _die("no install.sh edits applied or present")
open(path, "w").write(s)
print("patch 180: install.sh edits applied")
PY
rm -f "$_PY_OUT"
bash -n "$INSTALLER_DIR/install.sh" || die "bash -n failed on edited install.sh"
info "  greetd-fingerprint-login: install.sh edit applied (fingerprint flag step)"

# Syntax + shape checks: bash -n on the new bin, QML brace balance on the
# edited greeter, and the key paths on the staged files.
bash -n "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" || die "bash -n failed on patched bin/hexciri-greeter-fingerprint-skip"
_open=$(tr -cd '{' < "$_GREETER" | wc -c)
_close=$(tr -cd '}' < "$_GREETER" | wc -c)
[ "$_open" = "$_close" ] || die "unbalanced braces in $_GREETER ($_open open, $_close close)"
grep -q 'auth      requisite                   pam_faillock.so preauth silent' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no faillock preauth line"
grep -q 'pam_unix.so try_first_pass likeauth nullok' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no pam_unix-first line"
grep -q 'hexciri-greeter-fingerprint-skip' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service does not name the fingerprint skip gate"
grep -q 'pam_fprintd.so timeout=10 max-tries=1' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service has no pam_fprintd line"
grep -q 'auth      include                     greetd' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service lost its greetd include"
grep -q '/usr/share/hexciri/default/splash/login-session.env' "$FORK_OUT/etc/pam.d/hexciri-login" || die "hexciri-login PAM service does not point at /usr/share/hexciri/default/splash/login-session.env"
grep -q 'property var pending: null' "$_GREETER" || die "greeter.qml has no null pending sentinel"
grep -q 'Greetd.respond("")' "$_GREETER" || die "greeter.qml has no empty-answer fallback"
grep -q '/var/lib/hexciri/login/fingerprint' "$_GREETER" || die "greeter.qml does not read /var/lib/hexciri/login/fingerprint"
grep -q 'fprintd-list "$PAM_USER"' "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" || die "skip gate does not probe fprintd-list for \$PAM_USER"
if grep -rn '/usr/share/omarchy\|/var/lib/omarchy\|/run/omarchy\|omarchy-[a-z]' "$FORK_OUT/bin/hexciri-greeter-fingerprint-skip" "$FORK_OUT/etc/pam.d/hexciri-login" 2>/dev/null | grep -q .; then
  die "an omarchy-named path or bin survived the rename in the staged fingerprint files"
fi
printf 'greetd-fingerprint-login patch: done (%d new files staged, greeter + install.sh edited)\n' "$CHANGED" >>"$_patch_log"
