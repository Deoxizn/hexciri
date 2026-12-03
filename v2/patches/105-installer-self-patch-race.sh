#!/usr/bin/env bash
# Hexciri fork patch 105: installer self-patch race (install.sh line 3288).
#
# Root cause: fork patches rewrite v2/install.sh with a truncate-and-
# rewrite (open(path, "w")) while bash is executing it. Bash reads the
# script incrementally, so a rewrite landing mid-read invalidates its
# file offset; a later read lands misaligned inside the menu-jsonc
# python heredoc and bash parses the heredoc body as shell. Both
# occurrences died at the same line with the same token:
#   install.sh line 3288, syntax error near unexpected token
#   '"menu jsonc missing root entry: %s"'
# (committed line 3275, +13 lines from patch insertions before it).
# Dec 1 2026: laptop update, retry went clean (intermittent there).
# Dec 3 2026: FRESH bootstrap install on Kitten's PC, deterministic:
# re-running the bootstrap brought the same line 3288 error right back.
# On a fresh install every patch 00-104 applies in one run in a fixed
# order, so the torn read reproduces exactly every time. Fresh installs
# are blocked until this lands; there is no retry workaround for them.
# A GitHub issue from another user (m4d3x, issue #1, 2026-12-03) reports
# the same fresh-install failure shape, so this is already hitting
# other people's fresh installs, not just his machines.
#
# Fix, two parts (both in this patch):
#   1. Atomic patch writes: every install.sh write in patches 79, 80,
#      81, 86, 91, 94, 95, 96 and 101 now goes through _write_atomic
#      (temp file in the same dir + fsync + os.replace, mode preserved).
#      os.replace swaps the inode, so the running bash keeps reading
#      the old, consistent inode instead of crashing.
#   2. Re-exec after the patch phase: atomic writes alone are NOT
#      enough, because the running bash would then run the PRE-patch
#      code for the rest of this invocation and the placement step would
#      not run. install.sh re-execs itself once, right after apply.sh
#      returns, when install.sh actually changed (sha256 before/after
#      the patch phase), guarded by HEXCIRI_INSTALL_REEXECED.
#
# Vehicle note: this patch file alone CANNOT fix a fresh install, because
# it runs last in MANIFEST order, after patches 79-95 have already
# rewritten install.sh non-atomically in that same run. The fix is the
# DIRECT EDITS to the committed files (this patch's edits applied to the
# repo); this file is the change record, and it must be an idempotent
# no-op at runtime once the direct edits are in. Verified by sim
# 2026-12-03 (patch-105 build notes): old code crashes deterministically
# on the fresh path, runtime-105 alone still crashes, direct edits fix it.
#
# Standalone: bash v2/patches/105-installer-self-patch-race.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A missing source file or anchor dies loudly.
#
# Patch 105 touches no fork files: its edits target the repo tree only
# (v2/install.sh + v2/patches/79-101). FORK_OUT is required by the patch
# contract only and is never read here.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "105-installer-self-patch-race.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
CHANGED=0
_count_patched() { grep -c '^patched: ' "$1" || true; }

# --- 1. Atomic writes + re-exec (repo tree only, no fork files) ---
step "Patch 105: atomic install.sh writes + re-exec after the patch phase"
_PY_OUT="$(mktemp)"
python3 - "$HEXCIRI_REPO_ROOT" "$INSTALLER_DIR" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 105 repo-tree edit failed"; }
import sys

repo, installer_dir = sys.argv[1], sys.argv[2]
installer = installer_dir + "/install.sh"

HELPER_MARKER = "def _write_atomic(path, text):"

HELPER_TEXT = '''def _write_atomic(path, text):
    # Patch 105: atomic write (temp file in the same dir + os.replace).
    # A truncate-and-rewrite of v2/install.sh while bash is executing it
    # invalidates bash's file offset and crashes the running installer
    # (Dec 1 2026 laptop update + Dec 3 2026 fresh bootstrap both died at
    # the menu-jsonc heredoc, install.sh line 3288). os.replace swaps the
    # inode instead, so the running bash keeps reading the old, consistent
    # inode; install.sh re-execs itself after the patch phase to pick the
    # new code up. The target's mode is preserved on the new inode.
    import os
    import tempfile
    _dir = os.path.dirname(path) or "."
    _fd, _tmp = tempfile.mkstemp(dir=_dir, prefix=".hexciri-atomic-")
    try:
        with os.fdopen(_fd, "w") as _f:
            _f.write(text)
            _f.flush()
            os.fsync(_f.fileno())
        os.chmod(_tmp, os.stat(path).st_mode & 0o7777)
        os.replace(_tmp, path)
    except BaseException:
        try:
            os.unlink(_tmp)
        except OSError:
            pass
        raise
'''

DIE_TEXT = '''def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)
'''

# install.sh insertions (patch 105 re-exec). The snapshot line goes right
# before the apply.sh invocation; the re-exec block right after the
# apply.sh if-block closes (after its fi + blank line), before the
# fork-cache save. The SAVE anchor carries the closing fi so the block
# cannot land inside the if/else by mistake.
SNAPSHOT_TEXT = '''# Patch 105: snapshot install.sh before the patch phase, so the re-exec
# below only fires when a patch actually changed this file.
_INSTALL_SH_SHA_BEFORE_PATCHES="$(sha256sum "$INSTALLER_DIR/install.sh" 2>/dev/null | cut -d' ' -f1)"
'''

REEXEC_TEXT = '''# Patch 105: re-exec after the patch phase (installer self-patch race).
# Patches rewrite v2/install.sh; they now write atomically (temp file +
# os.replace), so the running bash keeps reading the OLD inode without
# crashing -- but it would then run the PRE-patch code for the rest of
# this invocation and the placement step would not run. Re-exec the new
# install.sh exactly once so the rest of the run uses the patched code.
# Guarded by HEXCIRI_INSTALL_REEXECED (exported, so the exec'd process
# inherits it); only fires when install.sh actually changed, so runs
# where patches touch only the fork tree pay no double-run cost. "$@" /
# cwd / env are preserved by exec. The target is checked first because
# a failed exec exits the shell at once (the || die branch never runs),
# so the check is what makes a failure loud instead of silent.
# (2026-12-01 laptop update + 2026-12-03 fresh bootstrap both died at
# the menu-jsonc heredoc, install.sh line 3288, same token.)
if [ -z "${HEXCIRI_INSTALL_REEXECED:-}" ] && [ "$(sha256sum "$INSTALLER_DIR/install.sh" 2>/dev/null | cut -d' ' -f1)" != "$_INSTALL_SH_SHA_BEFORE_PATCHES" ]; then
  info "install.sh changed under the patch phase, re-execing the patched installer (once)"
  [ -f "$INSTALLER_DIR/install.sh" ] || die "re-exec target $INSTALLER_DIR/install.sh missing, refusing to continue on the stale pre-patch copy"
  exec env HEXCIRI_INSTALL_REEXECED=1 bash "$INSTALLER_DIR/install.sh" "$@"
fi

'''

APPLY_ANCHOR = 'if [ -f "$PATCHES_DIR/apply.sh" ]; then\n'
SAVE_ANCHOR = 'fi\n\n# Save the fully patched fork for the next re-run (fork cache,\n'
SAVE_REPLACEMENT = 'fi\n\n' + REEXEC_TEXT + '# Save the fully patched fork for the next re-run (fork cache,\n'


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _write_atomic(path, text):
    # Patch 105 self-hosting: this patch's own writes are atomic too, so
    # editing install.sh from inside the patch phase cannot tear the
    # running installer's read either.
    import os
    import tempfile
    _dir = os.path.dirname(path) or "."
    _fd, _tmp = tempfile.mkstemp(dir=_dir, prefix=".hexciri-atomic-")
    try:
        with os.fdopen(_fd, "w") as _f:
            _f.write(text)
            _f.flush()
            os.fsync(_f.fileno())
        os.chmod(_tmp, os.stat(path).st_mode & 0o7777)
        os.replace(_tmp, path)
    except BaseException:
        try:
            os.unlink(_tmp)
        except OSError:
            pass
        raise


def _convert_patch_file(path, write_old, write_new, label):
    try:
        with open(path) as f:
            text = f.read()
    except FileNotFoundError:
        _die("%s not found in repo, cannot convert its install.sh write (%s)" % (path, label))
    if HELPER_MARKER in text:
        print("%s: already atomic, skipping" % label)
        return 0
    if text.count(write_old) != 1:
        _die('%s: installer write occurs %d times, want exactly 1' % (label, text.count(write_old)))
    # Insert the helper after the _die def of the install.sh-editing
    # python block (the nearest _die def before the write).
    _w = text.index(write_old)
    _die_at = text.rfind(DIE_TEXT, 0, _w)
    if _die_at < 0:
        _die('%s: _die def not found before the installer write' % label)
    _after = _die_at + len(DIE_TEXT)
    text = text[:_after] + "\n" + HELPER_TEXT + text[_after:]
    text = text.replace(write_old, write_new, 1)
    _write_atomic(path, text)
    print("patched: %s" % label)
    return 1


def _convert_installer(path):
    try:
        with open(path) as f:
            text = f.read()
    except FileNotFoundError:
        _die("%s not found in repo, cannot add the patch-phase re-exec" % path)
    if "HEXCIRI_INSTALL_REEXECED" in text:
        print("install.sh re-exec already present, skipping")
        return 0
    if text.count(APPLY_ANCHOR) != 1:
        _die('apply.sh invocation anchor occurs %d times in install.sh, want exactly 1' % text.count(APPLY_ANCHOR))
    if text.count(SAVE_ANCHOR) != 1:
        _die('fork-cache-save anchor occurs %d times in install.sh, want exactly 1' % text.count(SAVE_ANCHOR))
    text = text.replace(APPLY_ANCHOR, SNAPSHOT_TEXT + APPLY_ANCHOR, 1)
    text = text.replace(SAVE_ANCHOR, SAVE_REPLACEMENT, 1)
    _write_atomic(path, text)
    print("patched: install.sh patch-phase re-exec added")
    return 1


# Every patch that writes v2/install.sh (found by grepping all of
# v2/patches/ for open(installer, "w") / open(path, "w") at HEAD
# c1b5f67). Patches 52/56/74 only READ install.sh (allowlist guards);
# all other patches write FORK_OUT files only, which bash never
# executes mid-run, so their truncate writes are harmless as-is.
PATCH_FILES = [
    ("79-etc-placement-step.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 79 install.sh write"),
    ("80-oomd-enable.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 80 install.sh write"),
    ("81-hwp-dynamic-boost.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 81 install.sh write"),
    ("86-browser-memory-saver.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 86 install.sh write"),
    ("91-zram-swappiness.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 91 install.sh write"),
    ("94-lpmd-meteor-lake.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 94 install.sh write"),
    ("95-ax211-wifi-powersave.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 95 install.sh write"),
    ("96-clock-resync.sh",
     '    with open(installer, "w") as f:\n        f.write(raw)\n',
     '    _write_atomic(installer, raw)\n',
     "patch 96 install.sh write"),
    ("101-plain-repack.sh",
     '    with open(path, "w") as f:\n        f.write(s)\n',
     '    _write_atomic(path, s)\n',
     "patch 101 install.sh + updater writes"),
]

changed = 0
changed += _convert_installer(installer)
for _name, _old, _new, _label in PATCH_FILES:
    changed += _convert_patch_file(installer_dir + "/patches/" + _name, _old, _new, _label)

print("installer self-patch race patch: %d file edits applied" % changed)
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- 2. Everything edited must still parse ---
bash -n "$HEXCIRI_REPO_ROOT/v2/install.sh" || die "bash -n failed on install.sh after the patch-105 edit"
for _pf in 79-etc-placement-step 80-oomd-enable 81-hwp-dynamic-boost 86-browser-memory-saver 91-zram-swappiness 94-lpmd-meteor-lake 95-ax211-wifi-powersave 96-clock-resync 101-plain-repack; do
  bash -n "$INSTALLER_DIR/patches/$_pf.sh" || die "bash -n failed on patches/$_pf.sh after the patch-105 edit"
done
bash -n "$INSTALLER_DIR/patches/105-installer-self-patch-race.sh" || die "bash -n failed on patch 105 itself"

printf 'installer self-patch race patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 105: install.sh writes are atomic + installer re-execs after the patch phase (fresh installs no longer die at line 3288)"
