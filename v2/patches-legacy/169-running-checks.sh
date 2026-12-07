#!/usr/bin/env bash
# Hexciri fork patch 169: gather running checks under hexciri-runs-*
# (upstream #20985, commit c587bba).
#
# What upstream does:
# - omarchy-running-browser becomes omarchy-runs-browser (pure rename).
# - The two installed-service checks, which only ever checked whether
#   Dropbox and Tailscale were running, become omarchy-runs-dropbox and
#   omarchy-runs-tailscale (rename + summary line updated to
#   "Returns true if X is running.").
# - New omarchy-runs-hyprsunset replaces the pgrep in the nightlight
#   toggle and the nightlight bar service.
# - Callers updated: bar (installed-service-$service -> runs-$service),
#   install-service-1password, restart-browser, toggle-nightlight,
#   nightlight Service.qml.
# - Test files skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - Renamed omarchy -> hexciri throughout.
# - The two installed-service bins were NEVER in the fork's FORK_OUT:
#   the fork phase only copies bin/ scripts the shell actually calls
#   (is_allowed_bin), and installed-service-dropbox/tailscale are not
#   in that list, so the bar's hexciri-installed-service-$service check
#   could never succeed and the Dropbox/Tailscale bar widgets never
#   appeared. This patch creates hexciri-runs-dropbox and
#   hexciri-runs-tailscale directly in FORK_OUT (content from the pin's
#   installed-service files, renamed, summary updated), so the bar
#   widgets work for the first time. There is nothing to delete for
#   those two.
# - hexciri-running-browser (created by patch 168) is renamed to
#   hexciri-runs-browser: same content, old file removed from FORK_OUT.
#   Note the installed copy at /usr/share/hexciri/bin/hexciri-running-
#   browser lingers on machines that already ran patch 168, because
#   placement is a plain cp -a with no delete of stale bins. It is dead
#   (nothing calls it after this rename) and harmless; a fresh install
#   never gets it.
#
# Standalone: bash v2/patches/169-running-checks.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "169-running-checks.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "169-running-checks.sh: $1" >&2; exit 1; }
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

# --- 1. New runs-* checks (upstream #20985, renamed) ---
# Content from the pin's installed-service files, renamed, summary updated.
step "Staging hexciri-runs-dropbox (upstream #20985)"
install_new_file "bin/hexciri-runs-dropbox" 755 <<'HEXCIRI_EOF_RUNS_DROPBOX'
#!/bin/bash

# hexciri:summary=Returns true if Dropbox is running.
# hexciri:hidden=true

set -euo pipefail

if hexciri-cmd-present dropbox-cli && dropbox-cli running >/dev/null 2>&1; then
  exit 0
fi

pgrep -x dropbox >/dev/null 2>&1
HEXCIRI_EOF_RUNS_DROPBOX

step "Staging hexciri-runs-tailscale (upstream #20985)"
install_new_file "bin/hexciri-runs-tailscale" 755 <<'HEXCIRI_EOF_RUNS_TAILSCALE'
#!/bin/bash

# hexciri:summary=Returns true if Tailscale is running.
# hexciri:hidden=true

set -euo pipefail

if hexciri-cmd-present tailscale && tailscale status --json >/dev/null 2>&1; then
  exit 0
fi

systemctl is-active --quiet tailscaled.service >/dev/null 2>&1 || pgrep -x tailscaled >/dev/null 2>&1
HEXCIRI_EOF_RUNS_TAILSCALE

step "Staging hexciri-runs-hyprsunset (upstream #20985)"
install_new_file "bin/hexciri-runs-hyprsunset" 755 <<'HEXCIRI_EOF_RUNS_HYPRSUNSET'
#!/bin/bash

# hexciri:summary=Returns true if hyprsunset is running.
# hexciri:hidden=true

pgrep -u "$USER" -x hyprsunset >/dev/null
HEXCIRI_EOF_RUNS_HYPRSUNSET

# --- 2. FORK_OUT edits ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 169 FORK_OUT edit failed"; }
import os, sys
root = sys.argv[1]
changed = []

# running-browser -> runs-browser (pure rename, same content). The old file
# is removed from FORK_OUT; see the header for the lingering installed copy.
old_rb = root + "/bin/hexciri-running-browser"
new_rb = root + "/bin/hexciri-runs-browser"
if os.path.exists(new_rb) and not os.path.exists(old_rb):
    print("running-browser -> runs-browser: already present, skipping")
elif os.path.exists(old_rb):
    content = open(old_rb).read()
    if "pgrep -u" not in content or "hyprctl clients" not in content:
        print("ERROR: bin/hexciri-running-browser does not look like the running-browser check, refusing to rename it", file=sys.stderr)
        sys.exit(1)
    with open(new_rb, "w") as f:
        f.write(content)
    os.chmod(new_rb, 0o755)
    os.remove(old_rb)
    changed.append("running-browser -> runs-browser")
else:
    print("ERROR: bin/hexciri-running-browser not in fork output, cannot rename it to runs-browser (patch 168 must run first)", file=sys.stderr)
    sys.exit(1)

REPLACEMENTS = [
    ("bin/hexciri-bar",
     '    if "hexciri-installed-service-$service"; then\n',
     '    if "hexciri-runs-$service"; then\n',
     "bar: runs-$service check"),
    ("bin/hexciri-install-service-1password",
     'if ! hexciri-running-browser; then\n',
     'if ! hexciri-runs-browser; then\n',
     "1password: runs-browser check"),
    ("bin/hexciri-restart-browser",
     'if hexciri-running-browser; then\n',
     'if hexciri-runs-browser; then\n',
     "restart-browser: runs-browser check"),
    ("bin/hexciri-toggle-nightlight",
     'if ! pgrep -x hyprsunset >/dev/null; then\n',
     'if ! hexciri-runs-hyprsunset; then\n',
     "toggle-nightlight: runs-hyprsunset check"),
    ("shell/plugins/services/nightlight/Service.qml",
     '      "pgrep -x hyprsunset >/dev/null || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & sleep 1; }; " +\n',
     '      "hexciri-runs-hyprsunset || { setsid uwsm-app -- hyprsunset >/dev/null 2>&1 & sleep 1; }; " +\n',
     "nightlight Service.qml: runs-hyprsunset check"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("ERROR: %s not in fork output, cannot apply %s" % (rel, label), file=sys.stderr)
        sys.exit(1)
    if new in s:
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
print("running checks edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
for _bin in hexciri-runs-browser hexciri-runs-dropbox hexciri-runs-tailscale hexciri-runs-hyprsunset hexciri-bar hexciri-install-service-1password hexciri-restart-browser hexciri-toggle-nightlight; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
[ -f "$FORK_OUT/bin/hexciri-running-browser" ] && die "hexciri-running-browser still in FORK_OUT, rename did not remove it"
[ -x "$FORK_OUT/bin/hexciri-runs-browser" ] || die "hexciri-runs-browser is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-dropbox" ] || die "hexciri-runs-dropbox is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-tailscale" ] || die "hexciri-runs-tailscale is not executable"
[ -x "$FORK_OUT/bin/hexciri-runs-hyprsunset" ] || die "hexciri-runs-hyprsunset is not executable"
grep -q 'hexciri-runs-$service' "$FORK_OUT/bin/hexciri-bar" || die "bar lost the runs-\$service check"
grep -q 'hexciri-runs-browser' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the runs-browser check"
grep -q 'hexciri-runs-browser' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the runs-browser check"
grep -q 'hexciri-runs-hyprsunset' "$FORK_OUT/bin/hexciri-toggle-nightlight" || die "toggle-nightlight lost the runs-hyprsunset check"
grep -q 'hexciri-runs-hyprsunset' "$FORK_OUT/shell/plugins/services/nightlight/Service.qml" || die "nightlight Service.qml lost the runs-hyprsunset check"
if grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-install-service-1password" "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "a caller still uses the old hexciri-running-browser name"
fi
if grep -q 'hexciri-installed-service' "$FORK_OUT/bin/hexciri-bar"; then
  die "bar still uses the old hexciri-installed-service name"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-runs-browser" "$FORK_OUT/bin/hexciri-runs-dropbox" "$FORK_OUT/bin/hexciri-runs-tailscale" "$FORK_OUT/bin/hexciri-runs-hyprsunset"; then
  die "upstream 'omarchy' reference survived in a runs-* file"
fi
printf 'running checks patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 169: gather running checks under hexciri-runs-* (upstream #20985; runs-browser/dropbox/tailscale/hyprsunset)"
