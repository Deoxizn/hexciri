#!/usr/bin/env bash
# Legacy apply test for the #8720 orchestrator merge (legacy colors.toml path).
#
# Usage: theme-set-legacy-apply-test.sh <FORK_OUT> [splash-hook-path]
#
# Runs bin/hexciri-theme-set in an isolated HOME with stubbed desktop commands:
#   1. legacy colors.toml stock theme applies (staged tree, theme.name,
#      applied-state, templates, visible/other commands, hook, herdr, restart)
#   2. link trust: symlinked theme keeps Lua, git-clone theme drops denied files
#   3. 92-hexciri-splash hook goes through hexciri-theme-set-functions
#      (login/shutdown sync + background boot-splash rebuild, warnings kept)
# Nothing touches the real user config or system.
set -euo pipefail

FORK_OUT="${1:?usage: theme-set-legacy-apply-test.sh <FORK_OUT> [splash-hook]}"
SPLASH_HOOK="${2:-$(cd "$(dirname "$0")/.." && pwd)/hexciri-theme-hook-splash.sh}"
FORK_OUT="$(cd "$FORK_OUT" && pwd)"
TEST_DIR="$(cd "$(dirname "$0")" && pwd)"
V2_DIR="$(cd "$TEST_DIR/.." && pwd)"
[ -x "$FORK_OUT/bin/hexciri-theme-set" ] || { echo "test: missing $FORK_OUT/bin/hexciri-theme-set" >&2; exit 1; }
[ -f "$V2_DIR/hexciri-theme-applied-state" ] || { echo "test: missing $V2_DIR/hexciri-theme-applied-state" >&2; exit 1; }
[ -r "$FORK_OUT/bin/hexciri-theme-set-functions" ] || { echo "test: missing $FORK_OUT/bin/hexciri-theme-set-functions" >&2; exit 1; }
[ -r "$SPLASH_HOOK" ] || { echo "test: missing splash hook $SPLASH_HOOK" >&2; exit 1; }

TMP="$(mktemp -d)"
trap 'sleep 0.2; rm -rf "$TMP" 2>/dev/null || true' EXIT

STUB="$TMP/bin"
HOME_TMP="$TMP/home"
RUNDIR="$TMP/run"
STUB_LOG="$TMP/calls.log"
mkdir -p "$STUB" "$HOME_TMP/.config/hexciri/themes" "$RUNDIR" "$TMP/state" "$TMP/cache"
chmod 700 "$RUNDIR"
: > "$STUB_LOG"

export HOME="$HOME_TMP"
export XDG_STATE_HOME="$TMP/state"
export XDG_CACHE_HOME="$TMP/cache"
export XDG_RUNTIME_DIR="$RUNDIR"
export HEXCIRI_PATH="$FORK_OUT"
export HEXCIRI_THEME_SKIP_BACKGROUND=1
export HEXCIRI_THEME_WAIT=1
export STUB_LOG STUB_FORK_OUT="$FORK_OUT" STUB_V2_DIR="$V2_DIR"
unset HEXCIRI_THEME_HEADLESS HEXCIRI_THEME_OFFLINE || true

make_stub() {
  local name="$1"
  cat > "$STUB/$name" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
{
  printf '%s' "${0##*/}"
  if (( $# > 0 )); then printf ' %s' "$@"; fi
  printf '\n'
} >&9
flock -u 9
exit 0
EOF
  chmod +x "$STUB/$name"
}

# Desktop retint commands + helpers the orchestrator invokes.
for _cmd in \
  hexciri-theme-set-icons hexciri-restart-terminal hexciri-theme-set-foot \
  hexciri-theme-set-tmux hexciri-restart-btop hexciri-restart-opencode \
  hexciri-restart-helix hexciri-theme-set-hunk hexciri-restart-hyprctl \
  hexciri-theme-set-gnome hexciri-theme-set-qt hexciri-theme-set-pi \
  hexciri-theme-set-claude hexciri-theme-set-hermes hexciri-theme-set-t3code \
  hexciri-theme-set-herdr-app hexciri-theme-set-browser \
  hexciri-theme-set-vscode hexciri-theme-set-obsidian \
  hexciri-theme-set-retroarch hexciri-theme-set-keyboard \
  hexciri-theme-set-fcitx5 hexciri-theme-set-cursors hexciri-icons-sync hexciri-theme-bg-cache \
  hexciri-restart-shell hexciri-theme-set-herdr-machines \
  hexciri-theme-set-splash hexciri-boot-sync-dracut; do
  make_stub "$_cmd"
done

# hexciri-hook: record the hook name/args; do not run real user hooks.
make_stub hexciri-hook
# hexciri-shell: shell IPC sink (used with HEXCIRI_THEME_SKIP_BACKGROUND=1).
make_stub hexciri-shell
# pgrep: report a running quickshell so the restart-shell path is exercised.
cat > "$STUB/pgrep" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'pgrep %s\n' "$*" >&9
flock -u 9
exit 0
EOF
chmod +x "$STUB/pgrep"
# setsid: run the wrapped command synchronously so the herdr mirror logs.
cat > "$STUB/setsid" <<'EOF'
#!/usr/bin/env bash
exec "$@"
EOF
chmod +x "$STUB/setsid"
# sudo: log privileged helper invocation, never run real sudo.
make_stub sudo

# hexciri-theme-set-templates: log and run the real forked template renderer.
cat > "$STUB/hexciri-theme-set-templates" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-set-templates\n' >&9
flock -u 9
exec "$STUB_FORK_OUT/bin/hexciri-theme-set-templates" "$@"
EOF
chmod +x "$STUB/hexciri-theme-set-templates"

# hexciri-theme-applied-state: log and run the real repo state helper (the
# installer copies it to /usr/share/hexciri/bin, not the fork output).
cat > "$STUB/hexciri-theme-applied-state" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-applied-state %s\n' "$*" >&9
flock -u 9
exec bash "$STUB_V2_DIR/hexciri-theme-applied-state" "$@"
EOF
chmod +x "$STUB/hexciri-theme-applied-state"

# hexciri-theme-set-layout: log and run the real forked layout bin (legacy
# theme has no unpacked/layout -> it exits 0; the call itself is verified).
cat > "$STUB/hexciri-theme-set-layout" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-set-layout\n' >&9
flock -u 9
exec "$STUB_FORK_OUT/bin/hexciri-theme-set-layout" "$@"
EOF
chmod +x "$STUB/hexciri-theme-set-layout"

export PATH="$STUB:$FORK_OUT/bin:$PATH"

fail() {
  echo "FAIL: $*" >&2
  echo "--- calls ---" >&2
  cut -c1-160 "$STUB_LOG" >&2
  exit 1
}

# --- direct function checks: link trust + library syntax --------------------
# shellcheck disable=SC1091
. "$FORK_OUT/bin/hexciri-theme-set-functions"
mkdir -p "$TMP/link-plain" "$TMP/link-repo/.git"
ln -s "$TMP/link-plain" "$TMP/link-symlink"
hexciri_theme_set_is_repo_clone "$TMP/link-repo" || fail "is_repo_clone false for git clone"
! hexciri_theme_set_is_repo_clone "$TMP/link-plain" || fail "is_repo_clone true for plain dir"
! hexciri_theme_set_is_repo_clone "$TMP/link-symlink" || fail "is_repo_clone true for symlink"
hexciri_theme_set_link_trusted "$TMP/link-symlink" || fail "link_trusted false for symlink"
! hexciri_theme_set_link_trusted "$TMP/link-repo" || fail "link_trusted true for git clone"

# --- 1. legacy stock theme apply -------------------------------------------
: > "$STUB_LOG"
if ! "$FORK_OUT/bin/hexciri-theme-set" tokyo-night >"$TMP/apply.out" 2>"$TMP/apply.err"; then
  cat "$TMP/apply.out" "$TMP/apply.err" >&2
  fail "legacy theme apply failed for tokyo-night"
fi
STATE_CURRENT="$HOME/.local/state/hexciri/current"
[ -f "$STATE_CURRENT/theme/colors.toml" ] || fail "staged theme colors.toml missing"
cmp -s "$STATE_CURRENT/theme/colors.toml" "$FORK_OUT/themes/tokyo-night/colors.toml" || fail "staged colors.toml differs from source"
[ "$(cat "$STATE_CURRENT/theme.name")" = "tokyo-night" ] || fail "theme.name not tokyo-night"
[ -f "$STATE_CURRENT/theme.applied-state" ] || fail "applied-state file missing"
grep -Fq 'theme tokyo-night' "$STATE_CURRENT/theme.applied-state" || fail "applied-state does not record tokyo-night"
grep -Fxq 'hexciri-theme-set-templates' "$STUB_LOG" || fail "theme-set-templates not called"
grep -Fq 'hexciri-theme-applied-state write tokyo-night' "$STUB_LOG" || fail "applied-state helper not called"
grep -Fq 'hexciri-hook theme-set tokyo-night' "$STUB_LOG" || fail "hexciri-hook theme-set not called"
grep -Fq 'hexciri-icons-sync' "$STUB_LOG" || fail "icons-sync not called"
grep -Fq 'hexciri-restart-shell' "$STUB_LOG" || fail "restart-shell not called after theme apply"
grep -Fq 'hexciri-theme-set-herdr-machines' "$STUB_LOG" || fail "herdr mirror not called"
grep -Fq 'hexciri-shell shell applyTheme ' "$STUB_LOG" || fail "shell applyTheme IPC not called"
for _cmd in \
  hexciri-theme-set-icons hexciri-restart-terminal hexciri-theme-set-foot \
  hexciri-theme-set-tmux hexciri-restart-btop hexciri-restart-opencode \
  hexciri-restart-helix hexciri-theme-set-hunk hexciri-restart-hyprctl \
  hexciri-theme-set-gnome hexciri-theme-set-qt hexciri-theme-set-pi \
  hexciri-theme-set-claude hexciri-theme-set-hermes hexciri-theme-set-t3code \
  hexciri-theme-set-herdr-app hexciri-theme-set-browser \
  hexciri-theme-set-vscode hexciri-theme-set-obsidian \
  hexciri-theme-set-retroarch hexciri-theme-set-keyboard \
  hexciri-theme-set-fcitx5 hexciri-theme-set-cursors hexciri-theme-set-layout; do
  grep -Fq "$_cmd" "$STUB_LOG" || fail "missing theme command call: $_cmd"
done
# icons-sync once (non-headless path), whole visible set once.
[ "$(grep -c '^hexciri-icons-sync$' "$STUB_LOG")" = "1" ] || fail "icons-sync call count != 1"
[ "$(grep -c '^hexciri-hook theme-set tokyo-night$' "$STUB_LOG")" = "1" ] || fail "hook call count != 1"

# --- 2. link trust: symlinked theme vs git-clone theme ----------------------
# vscode.json is on the installed-theme deny list and is not generated by a
# themed template, so its sentinel proves copy-vs-filter unambiguously.
LINK_STORE="$TMP/link-store"
mkdir -p "$LINK_STORE/linked"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$LINK_STORE/linked/colors.toml"
printf '%s\n' '{"linked":"LINKED_SENTINEL"}' > "$LINK_STORE/linked/vscode.json"
ln -s "$LINK_STORE/linked" "$HOME/.config/hexciri/themes/linked"
: > "$STUB_LOG"
"$FORK_OUT/bin/hexciri-theme-set" linked >/dev/null 2>"$TMP/linked.err" || fail "linked theme apply failed"
grep -Fq 'LINKED_SENTINEL' "$STATE_CURRENT/theme/vscode.json" || fail "symlinked theme lost vscode.json (link trust broken)"

REPO_THEME="$HOME/.config/hexciri/themes/repo-theme"
mkdir -p "$REPO_THEME/.git"
cp "$FORK_OUT/themes/tokyo-night/colors.toml" "$REPO_THEME/colors.toml"
printf '%s\n' '{"repo":"REPO_THEME_SENTINEL"}' > "$REPO_THEME/vscode.json"
printf 'font_family REPO_THEME_SENTINEL\n' > "$REPO_THEME/kitty.conf"
printf '%s\n' '-- REPO_THEME_SENTINEL' > "$REPO_THEME/neovim.lua"
: > "$STUB_LOG"
"$FORK_OUT/bin/hexciri-theme-set" repo-theme >/dev/null 2>"$TMP/repo.err" || fail "repo theme apply failed"
[ -f "$STATE_CURRENT/theme/colors.toml" ] || fail "repo theme colors.toml not staged"
if grep -rq 'REPO_THEME_SENTINEL' "$STATE_CURRENT/theme"; then fail "git-clone theme denied file content leaked into staged theme"; fi
[ ! -e "$STATE_CURRENT/theme/vscode.json" ] || fail "git-clone theme kept denied vscode.json"
grep -Fq 'Ignored in' "$TMP/repo.err" || fail "git-clone theme did not report ignored files"

# --- 3. splash hook -> functions library (login/shutdown + boot splash) -----
: > "$STUB_LOG"
HEXCIRI_PATH="$FORK_OUT" bash "$SPLASH_HOOK" >"$TMP/hook.out" 2>"$TMP/hook.err" || fail "splash hook failed"
[ -z "$(cat "$TMP/hook.err")" ] || fail "splash hook unexpected stderr: $(cat "$TMP/hook.err")"
grep -Fxq 'hexciri-theme-set-splash' "$STUB_LOG" || fail "splash hook did not run hexciri-theme-set-splash"
# boot sync is backgrounded; wait briefly for the stub log line.
for _i in $(seq 1 100); do
  grep -Fxq 'sudo -n /usr/share/hexciri/bin/hexciri-boot-sync-dracut' "$STUB_LOG" && break
  sleep 0.02
done
grep -Fxq 'sudo -n /usr/share/hexciri/bin/hexciri-boot-sync-dracut' "$STUB_LOG" || fail "splash hook did not schedule boot-splash sync"

# Failure warning is preserved and non-fatal.
cat > "$STUB/hexciri-theme-set-splash" <<'EOF'
#!/usr/bin/env bash
exec 9>>"$STUB_LOG"
flock 9
printf 'hexciri-theme-set-splash\n' >&9
flock -u 9
exit 1
EOF
chmod +x "$STUB/hexciri-theme-set-splash"
: > "$STUB_LOG"
HEXCIRI_PATH="$FORK_OUT" bash "$SPLASH_HOOK" >/dev/null 2>"$TMP/hook-fail.err" || fail "splash hook must not fail on splash error"
grep -Fq 'login colors: could not write /var/lib/hexciri/login/colors' "$TMP/hook-fail.err" || fail "splash failure warning lost"

echo "legacy apply test passed: theme-set apply, link trust, splash/login/shutdown hook"
