#!/bin/bash
# Focused test for the theme-apply browser retint (unit 86).
#
# Runs hexciri-theme-set-browser from a Hexciri tree with a fake theme color,
# a fake managed policy directory, a stub privileged policy writer and a fake
# runnable Brave Origin binary. The browser process is simulated with a sleep
# binary under an /opt/brave-origin-bin/ path so the process scan sees it.
#
# Run: bash v2/tests/theme-set-browser-retint-test.sh [HEXCIRI_TREE]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tree="${1:-/usr/share/hexciri}"
tree="$(cd "$tree" && pwd)"
script="$tree/bin/hexciri-theme-set-browser"
[ -f "$script" ] || { echo "ERROR: $script not found" >&2; exit 1; }
[ -f "$tree/install/helpers/browser-policy.sh" ] || { echo "ERROR: $tree/install/helpers/browser-policy.sh not found" >&2; exit 1; }
[ -x "$tree/bin/hexciri-cmd-present" ] || { echo "ERROR: $tree/bin/hexciri-cmd-present not found" >&2; exit 1; }

tmp="$(mktemp -d)"
browser_pid=""
cleanup() {
  [ -n "$browser_pid" ] && kill "$browser_pid" 2>/dev/null || true
  rm -rf "$tmp"
}
trap cleanup EXIT

home="$tmp/home"
theme_dir="$home/.local/state/hexciri/current/theme"
mkdir -p "$theme_dir" "$tmp/stub" "$tmp/managed" "$tmp/opt/brave-origin-bin"
printf '10,15,20\n' > "$theme_dir/chromium.theme"

cp "$tree/bin/hexciri-cmd-present" "$tmp/stub/hexciri-cmd-present"
chmod +x "$tmp/stub/hexciri-cmd-present"

policy_log="$tmp/policy.log"
browser_log="$tmp/browser.log"
cat > "$tmp/stub/hexciri-theme-set-browser-policy" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "$POLICY_LOG"
EOF
cat > "$tmp/stub/brave-origin" <<'EOF'
#!/bin/bash
printf '%s\n' "$*" >> "$BROWSER_LOG"
EOF
chmod +x "$tmp/stub/hexciri-theme-set-browser-policy" "$tmp/stub/brave-origin"

# A running browser whose argv[1] contains /opt/brave-origin-bin/.
ln -s /bin/sleep "$tmp/opt/brave-origin-bin/brave"
"$tmp/opt/brave-origin-bin/brave" 30 &
browser_pid=$!

set +e
env HOME="$home" HEXCIRI_PATH="$tree" PATH="$tmp/stub:/usr/bin:/bin" \
  HEXCIRI_BROWSER_POLICY_DIRS="$tmp/managed" \
  POLICY_LOG="$policy_log" BROWSER_LOG="$browser_log" \
  bash "$script" >"$tmp/stdout" 2>"$tmp/stderr"
rc=$?
set -e

fail=0
check() { if eval "$2"; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }

if [ "$rc" -ne 0 ]; then
  echo "FAIL: hexciri-theme-set-browser exited $rc"
  cat "$tmp/stderr" >&2
  fail=1
fi
check "no missing omarchy-* command in stderr" '! grep -q "omarchy-cmd-present\|command not found" "$tmp/stderr"'
check "policy writer called with theme hex" 'grep -qx "0a0f14" "$policy_log"'
check "running browser got refresh flag" 'grep -qx -- "--refresh-platform-policy --no-startup-window" "$browser_log"'

if [ "$fail" -ne 0 ]; then
  echo "--- stdout ---"; cat "$tmp/stdout"
  echo "--- stderr ---"; cat "$tmp/stderr"
  echo "--- policy log ---"; cat "$policy_log" 2>/dev/null || true
  echo "--- browser log ---"; cat "$browser_log" 2>/dev/null || true
  exit 1
fi
echo "browser retint test passed"
