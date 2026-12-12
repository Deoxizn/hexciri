#!/usr/bin/env bash
# v2/lib/unit-lib.sh — THE one helper library every unit sources.
# Phase 1 (design §2.4): step/info/warn/die, install_file (+strict),
# edit_file (the ONE anchor primitive left). Sourced by run.sh and by
# v2/units/apply.sh; NOT copied per unit. The ~70 lines of env defaults
# + step/info/die + atomic-write + CHANGED counting duplicated in
# 157-159 of 161 legacy patches live here exactly once.
#
# Conventions (same as the legacy patches, so the fork log classifies
# identically): a successful change prints "patched: ...", a no-op
# prints "already present, skipping". Callers redirect unit output to
# $_patch_log (the runner does this for run.sh).
#
# Env the caller sets: FORK_OUT, INSTALLER_DIR, HEXCIRI_PATH,
# HEXCIRI_REPO_ROOT, _patch_log (optional; defaults to stdout).
# shellcheck disable=SC2317
set -euo pipefail

step() { printf '\n==> %s\n' "$1"; }
info() { printf '[hexciri] %s\n' "$1"; }
warn() { printf 'WARN: %s\n' "$1"; }

# warn_once <key> <msg>: warn at most once per installer run. Units run
# as separate processes, so a shell variable cannot dedupe across them;
# the marker lives in a run-scoped temp dir. HEXCIRI_RUN_ID is the
# installer (or sim harness) pid, exported by units/apply.sh, so both
# replay passes of one install share it. Falls back to $PPID standalone.
warn_once() {
  local key="$1"; shift
  local dir="${HEXCIRI_ONCE_DIR:-${TMPDIR:-/tmp}/hexciri-unit-once-${HEXCIRI_RUN_ID:-$PPID}}"
  [ -e "$dir/$key" ] && return 0
  mkdir -p "$dir" 2>/dev/null || true
  : > "$dir/$key" 2>/dev/null || true
  warn "$*"
}

# info_once <key> <msg>: same dedupe, but an informational line. For a
# deliberately skipped check (qmllint is intentionally not in PATH), the
# fact belongs in the detail log without counting as a warning.
info_once() {
  local key="$1"; shift
  local dir="${HEXCIRI_ONCE_DIR:-${TMPDIR:-/tmp}/hexciri-unit-once-${HEXCIRI_RUN_ID:-$PPID}}"
  [ -e "$dir/$key" ] && return 0
  mkdir -p "$dir" 2>/dev/null || true
  : > "$dir/$key" 2>/dev/null || true
  info "$*"
}
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }

# unit_die <unit-id> <msg>: die naming the unit (design §2.6: a unit
# failure dies naming the unit id).
unit_die() { printf 'ERROR: [hexciri] unit %s: %s\n' "$1" "$2" >&2; exit 1; }

# install_file <src> <dst> [mode] — atomic file mirror (design §2.4).
# Identical content + mode: skip. Different content: overwrite atomically
# (the unit OWNS the file; mirroring is authoritative). Missing parent
# dirs are created. Prints "patched: ..." / "already present, skipping".
install_file() {
  local src="$1" dst="$2" mode="${3:-644}" tmp
  [ -f "$src" ] || die "install_file: source missing: $src"
  if [ -f "$dst" ] && cmp -s "$src" "$dst" && [ "$(stat -c %a "$dst")" = "$mode" ]; then
    printf '%s: already present, skipping\n' "$dst"
    return 0
  fi
  mkdir -p "$(dirname "$dst")"
  tmp="$(mktemp "$(dirname "$dst")/.unit-install.XXXXXX")"
  cp -a "$src" "$tmp"
  chmod "$mode" "$tmp"
  mv "$tmp" "$dst"
  printf 'patched: created %s\n' "$dst"
}

# install_file_strict <src> <dst> [mode] — like install_file, but an
# existing destination with DIFFERENT content dies instead of being
# overwritten (legacy install_new_file semantics), and identical
# content skips entirely WITHOUT touching the mode (the legacy patch
# skips an existing hook file as-is; the deployment loop chmods the
# deployed copy +x anyway, so the source mode is irrelevant and must
# not dirty the checkout). Used where the destination is a repo-tracked
# file a user may have hand-edited (unit 134's hook file in v2/).
install_file_strict() {
  local src="$1" dst="$2" mode="${3:-644}"
  [ -f "$src" ] || die "install_file_strict: source missing: $src"
  if [ -f "$dst" ]; then
    if cmp -s "$src" "$dst"; then
      printf '%s: already present, skipping\n' "$dst"
      return 0
    fi
    die "install_file_strict: $dst already exists with different content, refusing to clobber it"
  fi
  install_file "$src" "$dst" "$mode"
}

# edit_file <target> <anchor-file> <replacement-file> <marker> — the ONE
# anchor primitive left (design §2.4), for upstream-owned files where
# Hexciri does not own the whole file. In Phase 1 the pilot units also
# use it for their install.sh splices (transitional: the splices move to
# steps/ in Phase 2, and the units declare anchor_edit = true).
# Semantics (legacy _once pattern): marker present -> skip; anchor count
# != 1 -> die naming the target; else atomic replace, mode preserved.
edit_file() {
  local target="$1" anchor_file="$2" repl_file="$3" marker="$4"
  [ -f "$target" ] || die "edit_file: target missing: $target"
  [ -f "$anchor_file" ] || die "edit_file: anchor file missing: $anchor_file"
  [ -f "$repl_file" ] || die "edit_file: replacement file missing: $repl_file"
  python3 - "$target" "$anchor_file" "$repl_file" "$marker" <<'PYEOF'
import os, stat, sys, tempfile
target, anchor_file, repl_file, marker = sys.argv[1:5]
s = open(target, encoding="utf-8").read()
anchor = open(anchor_file, encoding="utf-8").read()
repl = open(repl_file, encoding="utf-8").read()
if marker in s:
    print("edit_file: already present, skipping (%s)" % marker[:70])
    sys.exit(0)
if s.count(anchor) != 1:
    print("ERROR: edit_file anchor not found exactly once in %s (count %d)" % (target, s.count(anchor)), file=sys.stderr)
    sys.exit(1)
s = s.replace(anchor, repl, 1)
d = os.path.dirname(target)
mode = stat.S_IMODE(os.stat(target).st_mode)
fd, tmp = tempfile.mkstemp(dir=d, prefix=".unit-edit.", suffix=".tmp")
try:
    with os.fdopen(fd, "w", encoding="utf-8") as f:
        f.write(s)
    os.chmod(tmp, mode)
    os.replace(tmp, target)
except OSError as e:
    try:
        os.unlink(tmp)
    except OSError:
        pass
    print("ERROR: edit_file could not write %s: %s" % (target, e), file=sys.stderr)
    sys.exit(1)
print("patched: edit_file %s" % target)
PYEOF
}
