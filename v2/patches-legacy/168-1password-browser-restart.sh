#!/usr/bin/env bash
# Hexciri fork patch 168: restart the browser after installing 1Password
# (upstream #20979, commit a312732).
#
# What upstream does:
# - New bin omarchy-running-browser: returns true when a browser has
#   windows open, web apps included. Every window a browser draws
#   belongs to one of its processes, the hidden prewarmed one included;
#   when the windows can't be listed, assume some are open.
# - omarchy-restart-browser rewritten to v2: instead of only restarting
#   the prewarm unit when its own main process has no windows, it now
#   closes EVERY browser (pkill SIGTERM, waits up to 10s, fails if one
#   won't close) and restarts the prewarm unit, because a browser running
#   without the prewarm would keep the next window to itself. Gains a
#   --force flag (reopens a window after the restart) alongside --quiet.
# - omarchy-install-service-1password: after installing, if no browser
#   window is open it restarts the browser quietly so the extension
#   loads; if windows are open it asks (gum confirm) whether to restart
#   with --force, and otherwise leaves the "restart your browser"
#   message.
# - omarchy-update: the restart call becomes `|| true`, so a browser
#   slow to close must not skip boot verification.
# - Test files skipped (no test/ dir in FORK_OUT).
#
# Fork adaptations:
# - Renamed omarchy -> hexciri throughout. The running-browser bin has
#   no omarchy references at all (pure pgrep/hyprctl/jq).
# - The v2 restart-browser replaces the v1 file patch 167 created, so
#   this patch runs after 167 in MANIFEST order. The rewrite is a full
#   file replace, gated on the v1 marker so a re-run skips it and an
#   unexpected state dies loud.
# - The browser process list (chrome|chromium|brave|msedge|firefox) is
#   kept as upstream wrote it: Brave Origin's wrapper execs to a
#   process named brave, so `brave` matches it.
#
# Standalone: bash v2/patches/168-1password-browser-restart.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set; defaults below match a checkout layout.
#   Idempotent: re-running on an already-patched tree prints "already
#   present, skipping" and changes nothing. A present file whose anchor
#   is not found dies, so a real upstream drift fails loud instead of
#   shipping unpatched.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "168-1password-browser-restart.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
die() { printf 'ERROR: %s\n' "168-1password-browser-restart.sh: $1" >&2; exit 1; }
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

# --- 1. Running-browser check (upstream #20979, renamed) ---
step "Staging hexciri-running-browser (upstream #20979)"
install_new_file "bin/hexciri-running-browser" 755 <<'HEXCIRI_EOF_RUNNING_BROWSER'
#!/bin/bash

# hexciri:summary=Returns true if a browser has windows open, web apps included.

# Every window a browser draws belongs to one of its processes, the hidden
# prewarmed one included. When the windows can't be listed, assume some are open.
mapfile -t pids < <(pgrep -u "$USER" -x 'chrome|chromium|brave|msedge|firefox')
((${#pids[@]})) || exit 1

clients=$(hyprctl clients -j 2>/dev/null)
[[ $(jq --argjson pids "[$(IFS=,; echo "${pids[*]}")]" 'any(.[]; .pid as $pid | $pids | index($pid))' <<<"$clients" 2>/dev/null) != "false" ]]
HEXCIRI_EOF_RUNNING_BROWSER

# --- 2. FORK_OUT edits ---
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 168 FORK_OUT edit failed"; }
import sys
root = sys.argv[1]
changed = []

V2_RESTART = """#!/bin/bash

# hexciri:summary=Restart the browser kept running hidden, unless its windows are open
# hexciri:args=[--quiet|--force]

# The hidden browser keeps running the binary it started from, so an update
# restarts it too. Restarting under open windows would lose their tabs, so it
# waits for them to close, unless forced, and only a restart someone asked for
# says so.
if hexciri-running-browser; then
  case ${1:-} in
  --force) reopen=1 ;;
  --quiet) exit 0 ;;
  *)
    hexciri-notification-send -g \U000f059f "$(hexciri-i18n browser.restartCloseWindows)"
    exit 0
    ;;
  esac
fi

# A browser running without the prewarm would keep the next window to itself,
# so every one is closed, with SIGTERM, its own clean shutdown.
browsers='chrome|chromium|brave|msedge|firefox'
if pkill -u "$USER" -x "$browsers"; then
  for _ in {1..50}; do
    pgrep -u "$USER" -x "$browsers" >/dev/null || break
    sleep 0.2
  done
  pgrep -u "$USER" -x "$browsers" >/dev/null && exit 1
fi

systemctl --user restart hexciri-browser-prewarm.service 2>/dev/null || true

if [[ -n ${reopen:-} ]]; then
  setsid hexciri-launch-browser >/dev/null 2>&1 &
fi
"""

# restart-browser v1 (patch 167) -> v2 (upstream #20979). Full-file
# replace, gated on the v1 marker; a re-run sees v2 and skips.
rb_path = root + "/bin/hexciri-restart-browser"
try:
    rb = open(rb_path).read()
except FileNotFoundError:
    print("ERROR: bin/hexciri-restart-browser not in fork output, cannot apply restart-browser v2 (patch 167 must run first)", file=sys.stderr)
    sys.exit(1)
if "browsers='chrome|chromium|brave|msedge|firefox'" in rb:
    print("restart-browser v2: already present, skipping")
elif "unit=hexciri-browser-prewarm.service" in rb:
    with open(rb_path, "w") as f:
        f.write(V2_RESTART)
    changed.append("restart-browser v1 -> v2")
else:
    print("ERROR: bin/hexciri-restart-browser is neither v1 nor v2, refusing to rewrite it", file=sys.stderr)
    sys.exit(1)

REPLACEMENTS = [
    ("bin/hexciri-install-service-1password",
     'echo "1Password has been installed. Restart your browser to load the extension."\n',
     'echo "1Password has been installed."\n'
     '\n'
     '# The browser only picks up the extension when it starts.\n'
     'if ! hexciri-running-browser; then\n'
     '  hexciri-restart-browser --quiet && exit 0\n'
     'elif gum confirm "Restart your browser now to load the 1Password extension?"; then\n'
     '  hexciri-restart-browser --force && exit 0\n'
     'fi\n'
     '\n'
     'echo "Restart your browser to load the extension."\n',
     "1password: restart the browser so the extension loads"),
    ("bin/hexciri-update",
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  hexciri-restart-browser --quiet\n",
     "  # A hidden browser would otherwise run the version it started with until logout.\n"
     "  # Optional too: a browser slow to close must not skip boot verification.\n"
     "  hexciri-restart-browser --quiet || true\n",
     "update: restart-browser must not skip boot verification"),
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
print("1password browser restart edits: %d applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- validation ---
for _bin in hexciri-running-browser hexciri-restart-browser hexciri-install-service-1password hexciri-update; do
  bash -n "$FORK_OUT/bin/$_bin" || die "bash -n failed on $_bin"
done
grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the running-browser check"
grep -q "browsers='chrome|chromium|brave|msedge|firefox'" "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the browser process list"
grep -q -- '--force) reopen=1' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser v2 lost the --force flag"
grep -q 'hexciri-restart-browser --quiet || true' "$FORK_OUT/bin/hexciri-update" || die "update lost the || true on the restart call"
grep -q 'hexciri-restart-browser --force' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the --force restart"
grep -q 'hexciri-running-browser' "$FORK_OUT/bin/hexciri-install-service-1password" || die "1password lost the running-browser check"
if grep -q 'unit=hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "restart-browser still has the v1 unit line, v2 rewrite did not land"
fi
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-running-browser" "$FORK_OUT/bin/hexciri-restart-browser"; then
  die "upstream 'omarchy' reference survived in a 1password-restart file"
fi
printf '1password browser restart patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 168: restart the browser after installing 1Password (upstream #20979; running-browser check, restart-browser v2)"
