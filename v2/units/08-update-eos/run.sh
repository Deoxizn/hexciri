#!/usr/bin/env bash
# Unit 08-update-eos: hexciri-update for EndeavourOS (eos-update --aur, no snapshot, Hexciri self-update, mise). (legacy patch 08).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-08}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Patching hexciri-update for EndeavourOS (eos-update --aur, no snapshot, Hexciri self-update, mise)"
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-update-hexciri" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-update-hexciri" "$FORK_OUT/bin/hexciri-update-hexciri"
  chmod +x "$FORK_OUT/bin/hexciri-update-hexciri"
  info "  update: hexciri-update-hexciri installed (nyx git sync self-update, tarball fallback, re-runs installer when it changed)"
else
  die "v2/hexciri-update-hexciri not in the installer tree, hexciri update cannot pull Hexciri updates"
fi
# hexciri-theme-ansi (repo file v2/hexciri-theme-ansi): prints the ANSI
# truecolor escape for a named color from the ACTIVE theme, so update
# output follows the theme instead of stock Omarchy green. Copied here
# like hexciri-update-hexciri, same step as the update fork patch below.
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-ansi" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-ansi" "$FORK_OUT/bin/hexciri-theme-ansi"
  chmod +x "$FORK_OUT/bin/hexciri-theme-ansi"
  info "  update: hexciri-theme-ansi installed (theme-matched green/red for update output)"
else
  die "v2/hexciri-theme-ansi not in the installer tree, update output falls back to stock green"
fi
# hexciri-theme-link (repo file v2/hexciri-theme-link): `hexciri theme
# link <url>` wrapper over theme-link (ministry-of-taste/theme-link).
# The dispatcher routes hexciri-theme-* bins, so this lands as the
# theme link command. Copied here like hexciri-theme-ansi; the
# upstream tool itself is installed by the theme-link step below.
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-link" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-link" "$FORK_OUT/bin/hexciri-theme-link"
  chmod +x "$FORK_OUT/bin/hexciri-theme-link"
  info "  theme link: hexciri-theme-link installed (hexciri theme link <git-url>)"
else
  die "v2/hexciri-theme-link not in the installer tree, hexciri theme link will not exist"
fi
# hexciri-theme-sync (repo file v2/hexciri-theme-sync): `hexciri theme
# sync` bulk git-theme sync from ~/.config/hexciri/themes.list
# (clone missing, pull present --ff-only, declarative removal guarded
# to ~/.config/hexciri/themes/, never stock/symlinks/current theme).
# The dispatcher already allows theme-* bins, so this lands as the
# theme sync command with no allowlist change. Copied here like
# hexciri-theme-link; the list file itself is seeded by the theme-link
# step below, never overwritten.
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-sync" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-theme-sync" "$FORK_OUT/bin/hexciri-theme-sync"
  chmod +x "$FORK_OUT/bin/hexciri-theme-sync"
  info "  theme sync: hexciri-theme-sync installed (hexciri theme sync [--dry-run] [--no-remove])"
else
  die "v2/hexciri-theme-sync not in the installer tree, hexciri theme sync will not exist"
fi
# hexciri-web-search (repo file v2/hexciri-web-search): terminal web
# search (the Super+Shift+S keybind is gone since patch 175; web search
# is bang searches in the menu/dock search line now). v1 web search
# without fuzzel: prompt via hexciri-menu-input (QS menu), provider
# table + state file kept from v1, result opened in Brave Origin via
# hexciri-launch-browser.
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-web-search" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-web-search" "$FORK_OUT/bin/hexciri-web-search"
  chmod +x "$FORK_OUT/bin/hexciri-web-search"
  info "  web search: hexciri-web-search installed (terminal use, QS prompt, Brave Origin)"
else
  die "v2/hexciri-web-search not in the installer tree, terminal web search will not exist"
fi
# hexciri-font-maple-cn-present (repo file v2/hexciri-font-maple-cn-present):
# exit 0 if any Maple Mono NF CN package is installed (either AUR name).
# Disabled check for Install > Style > Font > Maple Mono CN, so the row
# is greyed out when the CN variant is already there, whichever package
# name it was installed under (reinstall fix 2026-11-24).
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-font-maple-cn-present" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-font-maple-cn-present" "$FORK_OUT/bin/hexciri-font-maple-cn-present"
  chmod +x "$FORK_OUT/bin/hexciri-font-maple-cn-present"
  info "  font: hexciri-font-maple-cn-present installed (Maple Mono CN disabled check)"
else
  die "v2/hexciri-font-maple-cn-present not in the installer tree, Maple Mono CN menu row cannot be disabled when installed"
fi
# hexciri-settings-tabs (repo file v2/hexciri-settings-tabs): extra-pane
# registry for Hexciri Settings (Nyxiri tab hook). Dispatcher bin, so
# `hexciri-settings-tabs add nyxiri ...` works from any terminal.
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-settings-tabs" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-settings-tabs" "$FORK_OUT/bin/hexciri-settings-tabs"
  chmod +x "$FORK_OUT/bin/hexciri-settings-tabs"
  info "  settings tabs: hexciri-settings-tabs installed (extra panes: Nyxiri tab hook)"
else
  die "v2/hexciri-settings-tabs not in the installer tree, Hexciri Settings extra panes cannot be registered"
fi
# hexciri-launch-settings (repo file v2/hexciri-launch-settings):
# Super+Ctrl+S Settings launcher. Opens hexciri-settings
# when built; when the binary is missing it notifies with the
# rebuild command instead of silently doing nothing (2026-11-24).
if [ -f "$HEXCIRI_REPO_ROOT/v2/hexciri-launch-settings" ]; then
  cp -a "$HEXCIRI_REPO_ROOT/v2/hexciri-launch-settings" "$FORK_OUT/bin/hexciri-launch-settings"
  chmod +x "$FORK_OUT/bin/hexciri-launch-settings"
  info "  settings launcher: hexciri-launch-settings installed (Super+Ctrl+S, notifies when the app is not built yet)"
else
  die "v2/hexciri-launch-settings not in the installer tree, Super+Ctrl+S Settings will fail silently"
fi
# Hexciri custom Lua, 2026-11-24 (Devi: Hexciri Lua, custom parts only).
# v1 binds.lua / windowrules.lua mostly mimic Omarchy, so only the
# Hexciri-only binds/rules live here; everything Omarchy already
# has is NOT duplicated, or binds would double-register. Copied into
# the fork as default/hypr/bindings/hexciri.lua (monocle stack cycle
# Super+[ / ], Brave incognito Super+Ctrl+B, Messenger Super+Ctrl+M,
# screen record Alt+Print) and default/hypr/apps/hexciri.lua
# (TUI.float 1000x720, app.hexciri.ff 1210x720, mpv float + 1.0
# override opacity with PiP excluded, imv 1.0 override opacity).
for _lua in "hexciri-custom-binds.lua:default/hypr/bindings/hexciri.lua" "hexciri-custom-apps.lua:default/hypr/apps/hexciri.lua"; do
  _lua_src="${_lua%%:*}"; _lua_dst="${_lua##*:}"
  if [ -f "$HEXCIRI_REPO_ROOT/v2/$_lua_src" ]; then
    mkdir -p "$FORK_OUT/$(dirname "$_lua_dst")"
    cp -a "$HEXCIRI_REPO_ROOT/v2/$_lua_src" "$FORK_OUT/$_lua_dst"
    if command -v luac5.1 >/dev/null 2>&1; then luac5.1 -p "$FORK_OUT/$_lua_dst" || die "Lua syntax check failed on $_lua_dst"; elif command -v luac >/dev/null 2>&1; then luac -p "$FORK_OUT/$_lua_dst" || die "Lua syntax check failed on $_lua_dst"; fi
    info "  hexciri lua: $_lua_src -> $_lua_dst (custom-only, explicitly required from hexciri.lua; require_all never loads bindings/)"
  else
    die "v2/$_lua_src not in the installer tree, Hexciri custom Lua ($_lua_dst) cannot be installed"
  fi
done
unset _lua _lua_src _lua_dst
CHANGED=0
step "Applying hexciri-update for EndeavourOS (unit 08)"
for _b in "$UNIT_DIR"/edits/block*.py; do
  _PY_OUT="$(mktemp)"
  python3 "$_b" "$FORK_OUT" >"$_PY_OUT" 2>&1 || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; unit_die "$UNIT_ID" "edits/$(basename "$_b") failed"; }
  cat "$_PY_OUT"
  CHANGED=$((CHANGED + $(grep -c '^patched: ' "$_PY_OUT" || true)))
  rm -f "$_PY_OUT"
done
unset _b
# 9. pkg-prune: whole-file rewrite (2026-11-24, Devi: Prune package
# cache was missing from hexciri update, see Fix 1 above). Upstream bin
# printed the themed header then ran `sudo paccache -rk2` live, whose
# output is the Omarchy line Devi quoted:
#   Prune package cache
#   ==> finished: 3 packages removed (disk space saved: 83.23 MiB)
# Quiet version: capture paccache, show ONE status line only (the
# finished line, or "Package cache is clean" when it finds no
# candidates). paccache -rk2 keeps 2 versions, the only offline
# downgrade path, and is non-interactive, so no Y/n prompt. A paccache
# failure prints the pruneFailed warning and the update continues.
cat > "$FORK_OUT/bin/hexciri-update-pkg-prune" <<'PRUNE_EOF'
#!/bin/bash

# omarchy:summary=Prune superseded versions from the pacman package cache
# omarchy:requires-sudo=true

set -e

# The cache is the only offline downgrade path, so keep two. Run before the
# packages update and the installed version survives with a spare. paccache
# retains by version order, never by what is installed.
echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.pruneCache)\e[0m"
_prune_log="$(mktemp /tmp/hexciri-pkg-prune.XXXXXX)"
if sudo paccache -rk2 >"$_prune_log" 2>&1; then
  _finished="$(grep -E 'finished:' "$_prune_log" | tail -1 || true)"
  if [[ -n "$_finished" ]]; then
    # "==> finished: 3 packages removed (disk space saved: 83.23 MiB)"
    echo "${_finished#==> }"
  elif grep -qi 'no candidate' "$_prune_log"; then
    echo "Package cache is clean"
  else
    echo "Package cache pruned"
  fi
else
  echo -e "\e[33m$(hexciri-i18n update.pruneFailed)\e[0m" >&2
  cat "$_prune_log" >&2 || true
fi
rm -f "$_prune_log"
PRUNE_EOF
info "  update: hexciri-update-pkg-prune rewritten (quiet: one status line, paccache -rk2)"

# 10. Section consistency (2026-11-24, Devi: Omarchy style, every step
# its own little section with themed header + one-line status).
#   a. orphan-pkgs: was silent when no orphans existed, so the step had
#      no section at all. Now always prints the themed header, then
#      "No orphaned packages" when none. Removal behaviour unchanged:
#      called with -y by hexciri-update, so orphans are removed without
#      a gum prompt; standalone non-tty use still reports and exits.
#   b. mise: ran `mise up` live. Now captured, one status line only.
cat > "$FORK_OUT/bin/hexciri-update-orphan-pkgs" <<'ORPHAN_EOF'
#!/bin/bash

# omarchy:summary=Review and optionally remove orphaned system packages after updates
# omarchy:args=[-y]
# omarchy:examples=hexciri update orphan-pkgs | hexciri update orphan-pkgs -y
# omarchy:requires-sudo=true

set -e

echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.orphans)\e[0m"
mapfile -t orphans < <(pacman -Qtdq 2>/dev/null || true)
if (( ${#orphans[@]} == 0 )); then
  echo "No orphaned packages"
  exit 0
fi
printf '  %s\n' "${orphans[@]}"

if [[ ${1:-} != "-y" && ( ! -t 0 || ! -t 1 ) ]]; then
  echo -e "\n$(hexciri-i18n --count "${#orphans[@]}" update.orphansFound "${#orphans[@]}" hexciri-update-orphan-pkgs)"
  exit 0
fi

if [[ ${1:-} != "-y" ]] && ! gum confirm --default=false --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n --count "${#orphans[@]}" update.removeOrphans "${#orphans[@]}")"; then
  echo -e "\n$(hexciri-i18n update.keepingOrphans)"
  exit 0
fi

echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.removingOrphans)\e[0m"
hexciri-pkg-drop "${orphans[@]}"
ORPHAN_EOF
info "  update: hexciri-update-orphan-pkgs rewritten (always a section, one line when none)"


# Whole-file rewrites: keyring, system-pkgs, pacman guard, available.
# The keyring file: Arch + EndeavourOS keyrings only. No Hexciri keyring
# package, no WKD key, no Hexciri package repo, no Omarchy repo. ARM handling
# dropped: Hexciri machines are x86_64.
cat > "$FORK_OUT/bin/hexciri-update-keyring" <<'KEYRING_EOF'
#!/bin/bash
# Hexciri: refresh Arch + EndeavourOS keyrings only. There is no Hexciri
# keyring package, no WKD key, no Hexciri package repo, no Omarchy repo, so the
# upstream keyring step (which tries to install a Hexciri keyring package
# from the Omarchy repo) cannot work here. ARM keyring handling is dropped
# too: Hexciri machines are x86_64.
set -euo pipefail

keyrings=(archlinux-keyring)
if pacman -Qq endeavouros-keyring >/dev/null 2>&1; then
  keyrings+=(endeavouros-keyring)
fi

gnupg_dir=/etc/pacman.d/gnupg
keyrings_dir=/usr/share/pacman/keyrings
keyring_gpg=(sudo gpg --homedir "$gnupg_dir" --no-permission-warning --batch)

key_trusted() {
  [[ $("${keyring_gpg[@]}" --with-colons --list-keys "$1" 2>/dev/null) =~ (^|$'\n')pub:[fu]: ]]
}

ensure_local_master_key() {
  if ! sudo test -d "$gnupg_dir" ||
    { ! sudo test -s "$gnupg_dir/pubring.gpg" && ! sudo test -s "$gnupg_dir/pubring.kbx"; } ||
    [[ ! $("${keyring_gpg[@]}" --with-colons --list-secret-keys 2>/dev/null) =~ (^|$'\n')sec: ]]; then
    sudo pacman-key --init
  fi
}

keyring_trusted() {
  local trusted_file="$keyrings_dir/$1-trusted"
  local trusted ownertrust fingerprint trust found=0
  trusted=$(cat "$trusted_file" 2>/dev/null) || return 1
  ownertrust=$("${keyring_gpg[@]}" --export-ownertrust 2>/dev/null) || return 1
  while IFS=: read -r fingerprint trust _; do
    # EndeavourOS ships its trusted file with mixed-case fingerprints, while
    # gpg --export-ownertrust always prints uppercase. Normalise only the
    # spelling; the exact fingerprint:trust: match is still required.
    fingerprint=${fingerprint^^}
    fingerprint=${fingerprint//[[:space:]]/}
    [[ -n $fingerprint && $fingerprint != \#* ]] || continue
    found=1
    [[ $'\n'$ownertrust$'\n' == *$'\n'"$fingerprint:$trust:"$'\n'* ]] || return 1
    key_trusted "$fingerprint" || return 1
  done <<<"$trusted"
  (( found ))
}

repopulate_keyring() {
  # pacman-key skips importing ownertrust when every master key is already
  # locally signed, and its updatedb runs before a follow-up import.
  ensure_local_master_key
  sudo pacman-key --populate "$1" &&
    "${keyring_gpg[@]}" --import-ownertrust "$keyrings_dir/$1-trusted" &&
    sudo pacman-key --updatedb
}

echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.signingKeys)\e[0m"
# Quiet on purpose (2026-11-24, Devi): pacman-key --populate prints
# "Appending keys..." / "Updating trust database..." and `pacman -Sy
# --needed` prints the db sync lines plus "warning: <keyring> is up to
# date -- skipping" twice and "there is nothing to do". All of that
# reads as errors to a new person when it is really nothing. Capture
# everything, show it only if something actually fails.
ensure_local_master_key
for keyring in archlinux endeavouros; do
  pacman -Qq "$keyring-keyring" >/dev/null 2>&1 || continue
  if ! keyring_trusted "$keyring"; then
    # The signed refresh below can replace a stale keyring that fails to populate.
    repopulate_keyring "$keyring" || true
  fi
done
_keyring_log="$(mktemp /tmp/hexciri-keyring.XXXXXX)"
if sudo pacman -Sy --needed --noconfirm "${keyrings[@]}" >"$_keyring_log" 2>&1; then
  if grep -qE "upgrading|installing|reinstalling" "$_keyring_log"; then
    echo "Keys updated"
  else
    echo "$(hexciri-i18n update.keysCorrect)"
  fi
  for keyring in archlinux endeavouros; do
    pacman -Qq "$keyring-keyring" >/dev/null 2>&1 || continue
    if ! keyring_trusted "$keyring" && { ! repopulate_keyring "$keyring" || ! keyring_trusted "$keyring"; }; then
      echo "$keyring signing keys are still not trusted" >&2
      exit 1
    fi
  done
else
  echo "ERROR: keyring update failed, output:" >&2
  cat "$_keyring_log" >&2
  rm -f "$_keyring_log"
  exit 1
fi
rm -f "$_keyring_log"
KEYRING_EOF
chmod +x "$FORK_OUT/bin/hexciri-update-keyring"

# The system-pkgs file: pacman directly is the package engine (2026-11-24:
# eos-update --aur is kept only for a standalone interactive run, it has
# no --noconfirm and its yay prompts [Y/n]). pacman -Sy/-Su sync and
# upgrade every repo in /etc/pacman.conf, including [endeavouros], so EOS
# packages update here like any other repo package. The conflict handler
# below is unchanged: it takes over on a failed pacman run.
cat > "$FORK_OUT/bin/hexciri-update-system-pkgs" <<'SYSPKGS_EOF'
#!/bin/bash
# omarchy:summary=Update system packages with pacman
# omarchy:requires-sudo=true
# Hexciri (2026-11-24): the package engine is pacman directly, unattended.
# The start confirm in hexciri-update is the one approval; after it
# HEXCIRI_UPDATE_UNATTENDED=1, so this file never runs eos-update in a
# normal update (eos-update has no --noconfirm flag, and yay inside it
# prompts [Y/n] for e.g. mise). eos-update --aur is kept only for a
# standalone interactive run of this file.
# Flow: db sync quietly (captured, no "is up to date" lines), then
# checkupdates counts pending repo updates; if none, one line
# "System packages are up to date" and no upgrade run at all. If there
# are updates, pacman -Su runs live so the ILoveCandy Pac-Man bar shows,
# then one closing line. A .pacnew in /etc gets one warning line.
set -e

# The conflict handler's last resort: pacman puts its questions to the person
# running the update instead of answering them itself. Nothing here may capture
# a stream, because an upgrade without --noconfirm prompts on stderr. The
# handler has already said why, so no heading here either.
if [[ ${HEXCIRI_UPDATE_CONFLICT:-} == 1 && ${HEXCIRI_UPDATE_INTERACTIVE:-} == 1 ]]; then
  exec hexciri-update-pacman -Syu --overwrite '/usr/share/hexciri/*'
fi

# Standalone interactive run only: eos-update --aur. In a normal
# `hexciri update` UNATTENDED is already 1 (set after the start confirm),
# so this branch never runs there and its banner never prints.
if [[ ${HEXCIRI_UPDATE_UNATTENDED:-0} != "1" ]] && command -v eos-update >/dev/null 2>&1; then
  echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.systemPackages) (eos-update --aur)\e[0m"
  if eos-update --aur; then
    # Tell the aur-pkgs step the AUR is already done, for this run only.
    [[ -n ${HEXCIRI_UPDATE_EOS_MARKER:-} ]] && : > "$HEXCIRI_UPDATE_EOS_MARKER"
    exit 0
  fi
  echo "eos-update --aur failed, falling back to pacman (review /tmp/hexciri-update.log for details)." >&2
fi

echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.systemPackages)\e[0m"

# Db sync, quiet: capture it, the "is up to date" lines are not shown.
_sync_log="$(mktemp /tmp/hexciri-syspkgs-sync.XXXXXX)"
if ! LC_ALL=C hexciri-update-pacman -Sy --noconfirm >"$_sync_log" 2>&1; then
  echo "ERROR: package database sync failed, output:" >&2
  cat "$_sync_log" >&2
  rm -f "$_sync_log"
  exit 1
fi
rm -f "$_sync_log"

# Nothing pending: one line, no upgrade run, no "there is nothing to do".
# checkupdates reads the just-synced db. Its exit codes (pacman-contrib):
# 0 = up to date, 2 = updates available, 1 = error. The old code treated
# ANY non-zero exit as "assume 1 pending", so an exit-2 run was reported
# as 1, and an exit-1 error run was reported as 1 even when pacman then
# found nothing to do ("System packages updated (1 package(s))" after
# "there is nothing to do", 2026-11-24). Count the lines whatever the
# exit code is; only on a real error fall back to pacman -Qu.
_pending_file="$(mktemp /tmp/hexciri-syspkgs-pending.XXXXXX)"
_checkupdates_status=0
checkupdates >"$_pending_file" 2>/dev/null || _checkupdates_status=$?
_pending="$(wc -l < "$_pending_file" | tr -d ' ')"
if [[ "$_checkupdates_status" == "1" ]]; then
  _pending="$(pacman -Qu 2>/dev/null | wc -l | tr -d ' ')"
fi
_pending_list="$(cat "$_pending_file" 2>/dev/null || true)"
rm -f "$_pending_file"
if [[ "$_pending" == "0" ]]; then
  echo "System packages are up to date"
  exit 0
fi

errors=$(mktemp)
trap 'rm -f "$errors"' EXIT

# EOS packages (2026-11-24, Devi: does dropping eos-update skip EOS
# pkgs?): no. pacman -Sy / -Su sync and upgrade EVERY repo in
# /etc/pacman.conf, and on EndeavourOS that includes [endeavouros]
# (eos-update, eos-hooks, endeavouros-keyring, welcome, ...). checkupdates
# counts those entries too, so an EOS package update is a pending update
# like any other. eos-update's other steps are covered elsewhere in this
# pipeline: keyring refresh (hexciri-update-keyring), free-space check
# (hexciri-update-requires-free-space), .pacnew check (below), AUR
# (hexciri-update-aur-pkgs). If the EOS repo is ever missing from
# pacman.conf, say so instead of silently skipping EOS pkgs.
if ! pacman -Sl endeavouros >/dev/null 2>&1; then
  echo "Warning: endeavouros repo not found in pacman config, EOS packages will not update" >&2
fi

# /usr/share/hexciri is wholly Hexciri's; files can land there unowned and would
# otherwise abort the upgrade. Packaged content wins there.
#
# Progress bars stay on stdout (ILoveCandy Pac-Man bar). Errors are on stderr,
# kept for the conflict handler below; LC_ALL=C is what keeps them parseable
# in any locale. stdout is tee'd to a log so the real upgrade count can be
# read back: _pending is only a pre-flight count, and pacman can still find
# nothing to do (db race, IgnorePkg, a package checkupdates counted but
# pacman skips). Never claim "updated (1)" when nothing was upgraded.
_su_log="$(mktemp /tmp/hexciri-syspkgs-su.XXXXXX)"
LC_ALL=C hexciri-update-pacman -Su --noconfirm \
  --overwrite '/usr/share/hexciri/*' 2>"$errors" | tee "$_su_log"
_su_status="${PIPESTATUS[0]}"
if [[ "$_su_status" == "0" ]]; then
  cat "$errors" >&2
  _upgraded="$(grep -cE '(\\([0-9]+/[0-9]+\\) )?upgrading ' "$_su_log" 2>/dev/null || true)"
  _upgraded="$(echo "$_upgraded" | tr -d ' ')"
  # The 2026-11-24 log showed the upgrade line without a (n/n) prefix
  # ("upgrading flex..."), so the old ^(n/n) pattern counted 0 and
  # the update claimed "System packages are up to date" after a real
  # upgrade (flex 2.7.1 -> 2.7.6). If the count is still 0 but pacman
  # did not say "there is nothing to do", trust the pre-flight pending
  # count instead of claiming up to date.
  if [[ "$_upgraded" == "0" ]] && ! grep -q 'there is nothing to do' "$_su_log" 2>/dev/null; then
    _upgraded="$_pending"
  fi
  # DB race / mirror lag retry (2026-11-24, Devi: zxing-cpp 3.2.0-1
  # listed by checkupdates, pacman -Su said "there is nothing to do").
  # checkupdates syncs its own temp DB, pacman -Su uses the main DB
  # synced seconds earlier: the two syncs can hit different geo-mirror
  # backends, and a package built ~90 min earlier can be on one and
  # not the other. One forced re-sync (-Syy, which re-downloads the
  # DBs instead of trusting the "already up to date" shortcut and can
  # land on a fresher mirror) + a re-count against the main DB (the DB
  # -Su actually uses), then a second -Su, before giving up. -Syy
  # here is safe: -Su runs immediately after, in this same script,
  # so there is no -Sy-without--Su window.
  if [[ "$_upgraded" == "0" ]] && [[ "$_pending" != "0" ]]; then
    _retry_log="$(mktemp /tmp/hexciri-syspkgs-retry.XXXXXX)"
    if LC_ALL=C hexciri-update-pacman -Syy --noconfirm >"$_retry_log" 2>&1; then
      _requ="$(pacman -Qu 2>/dev/null | wc -l | tr -d ' ')"
      if [[ "$_requ" != "0" ]]; then
        _su_log2="$(mktemp /tmp/hexciri-syspkgs-su2.XXXXXX)"
        LC_ALL=C hexciri-update-pacman -Su --noconfirm \
          --overwrite '/usr/share/hexciri/*' 2>"$errors" | tee "$_su_log2"
        _su2_status="${PIPESTATUS[0]}"
        if [[ "$_su2_status" == "0" ]]; then
          _upgraded="$(grep -cE '(\\([0-9]+/[0-9]+\\) )?upgrading ' "$_su_log2" 2>/dev/null || true)"
          _upgraded="$(echo "$_upgraded" | tr -d ' ')"
          if [[ "$_upgraded" == "0" ]] && ! grep -q 'there is nothing to do' "$_su_log2" 2>/dev/null; then
            _upgraded="$_requ"
          fi
        fi
        rm -f "$_su_log2"
      fi
    fi
    rm -f "$_retry_log"
  fi
  rm -f "$_su_log"
  _pacnew="$(find /etc -name '*.pacnew' 2>/dev/null | wc -l | tr -d ' ')"
  if [[ "$_pacnew" != "0" ]]; then
    echo "Note: $_pacnew .pacnew file(s) in /etc need review (run pacdiff)" >&2
  fi
  if [[ "$_upgraded" == "0" ]]; then
    # Never claim up to date when checkupdates counted something and
    # pacman upgraded nothing: that is the zxing-cpp case above, and
    # "up to date" hides a real pending package behind a stale badge.
    if [[ "$_pending" != "0" ]]; then
      echo "Note: checkupdates listed $_pending update(s) but pacman found nothing to upgrade (mirror DB lag?)"
      if [[ -n "$_pending_list" ]]; then
        printf '%s\n' "$_pending_list"
      fi
      echo "Re-run hexciri update later; the badge clears once the mirror catches up."
    else
      echo "System packages are up to date"
    fi
  else
    echo "System packages updated ($_upgraded package(s))"
  fi
  exit 0
fi
rm -f "$_su_log"
cat "$errors" >&2

# The handler takes it from here: it clears files pacman doesn't own yet and
# runs this again, and puts a package conflict to whoever started the update.
# Anything else, including a second failure, is for a human.
[[ ${HEXCIRI_UPDATE_RETRY:-} != 1 ]] || exit 1
# exec, so the EXIT trap above does not fire and the handler can still read the
# report. It takes over deleting it.
exec env HEXCIRI_UPDATE_CONFLICT=1 hexciri-update-system-pkgs-when-conflicted "$errors"

SYSPKGS_EOF
chmod +x "$FORK_OUT/bin/hexciri-update-system-pkgs"

# The pacman guard file: no-op. The guard as shipped blocks any direct
# pacman call, which is exactly what eos-update and yay do, so it would
# break every update. There is no Hexciri repo to protect, no
# linux-omarchy kernel, no keyring pinning to defend.
cat > "$FORK_OUT/bin/hexciri-update-pacman-guard" <<'GUARD_EOF'
#!/bin/bash
# hexciri-update-pacman-guard: no-op in Hexciri. The guard as shipped blocks
# any direct pacman call, which is exactly what eos-update and yay do, so
# it would break every update. There is no Hexciri repo to protect, no
# linux-omarchy kernel, no keyring pinning to defend.
exit 0
GUARD_EOF
chmod +x "$FORK_OUT/bin/hexciri-update-pacman-guard"

# The available file: upstream only counted the omarchy package after
# first-update, which Hexciri does not ship, so it always reported up to
# date. Now any pending checkupdates entry counts, plus a git checkout
# behind count when a dev checkout exists at ~/.local/opt/hexciri (v1 dev
# path) or ~/.local/opt/hexciri-nyx (v2 git sync); the installer sha
# check lives in hexciri-update-hexciri, not here).
cat > "$FORK_OUT/bin/hexciri-update-available" <<'AVAIL_EOF'
#!/bin/bash
# hexciri-update-available: check whether Hexciri / system updates are available.
# Exit 0 when updates exist (and list them), exit 1 when up to date,
# exit 2 when the package check failed and no git update was found.
# Used by the bar update indicator and by hexciri-update-status.
set -euo pipefail

updates=()
# A failed dev fetch with nothing known from the cached ref is a failed check,
# not "up to date": the shared poller keeps its state and retries.
check_failed=0
# Hexciri (2026-11-24, Devi: stock system-update icon stayed on after an
# update): upstream omarchy-update-available fetched before rev-list, this
# rewrite did not, so behind was counted against a stale upstream ref.
# Fetch first (best-effort, timeout 10), and only count the v1 dev
# checkout (~/.local/opt/hexciri) when the v2 nyx checkout does not
# exist: a stale v1 checkout behind its upstream lit the icon forever.
_checkouts=("$HOME/.local/opt/hexciri-nyx" "$HOME/.local/opt/hexciri")
if [[ ! -d ${_checkouts[0]}/.git ]]; then
  _checkouts=("${_checkouts[1]}")
else
  _checkouts=("${_checkouts[0]}")
fi
for _checkout in "${_checkouts[@]}"; do
  if [[ -d $_checkout/.git ]]; then
    upstream="$(git -C "$_checkout" rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null || true)"
    if [[ -n $upstream ]]; then
      if ! GIT_TERMINAL_PROMPT=0 timeout 10 git -C "$_checkout" fetch --quiet 2>/dev/null; then
        check_failed=1
      fi
      behind="$(git -C "$_checkout" rev-list --count "HEAD..$upstream" 2>/dev/null || echo 0)"
      if (( behind > 0 )); then
        commit_label=commits
        (( behind == 1 )) && commit_label=commit
        updates+=("hexciri-dev-checkout $behind new $commit_label on $upstream")
      fi
    fi
  fi
done
unset _checkout _checkouts

# checkupdates exits 2 when there is nothing to update; any other failure is a
# failed check, not "up to date". Git-behind updates found above still win.
check_status=0
check_output=$(checkupdates --nocolor 2>/dev/null) || check_status=$?

if (( check_status == 0 )); then
  if [[ -n $check_output ]]; then
    mapfile -t _pending <<<"$check_output"
    updates+=("${_pending[@]}")
  fi
elif (( check_status != 2 )); then
  check_failed=1
fi
unset _pending

if (( ${#updates[@]} > 0 )); then
  printf '%s\n' "${updates[@]}"
  exit 0
elif (( check_failed )); then
  echo "Could not check for Hexciri updates" >&2
  exit 2
else
  echo "Hexciri is up to date"
  exit 1
fi
AVAIL_EOF
chmod +x "$FORK_OUT/bin/hexciri-update-available"

# Analyze-logs: dracut (EndeavourOS default, not mkinitcpio) plus a failed
# transaction, in the same plain-echo style as the existing checks.
# Guarded: an unconditional append would duplicate the block on re-run.
if ! grep -qF 'dracut: (failed|error)' "$FORK_OUT/bin/hexciri-update-analyze-logs" 2>/dev/null; then
cat >> "$FORK_OUT/bin/hexciri-update-analyze-logs" <<'ANALYZE_EOF'

# dracut (EndeavourOS default, not mkinitcpio): a failed initramfs rebuild
# shows as dracut errors in the log. Also surface a failed transaction.
if grep -qiE "dracut: (failed|error)|dracut:.*failed" "$update_log"; then
  echo -e "$(hexciri-theme-ansi red)Error: dracut reported errors during the update. Review logs before restart.\e[0m"
  echo
fi
if grep -q "error: failed to commit transaction" "$update_log"; then
  echo -e "$(hexciri-theme-ansi red)Error: pacman transaction failed. Review /tmp/hexciri-update.log before retrying.\e[0m"
  echo
fi
ANALYZE_EOF
else
  info "  update: dracut log scan already in hexciri-update-analyze-logs, skipping"
fi

# Every patched update script must still parse.
for _f in hexciri-update hexciri-update-system-pkgs hexciri-update-keyring hexciri-update-aur-pkgs hexciri-pkg-aur-accessible hexciri-update-available hexciri-update-boot hexciri-update-analyze-logs hexciri-update-hexciri hexciri-update-pacman-guard hexciri-update-confirm hexciri-theme-ansi hexciri-show-done; do
  bash -n "$FORK_OUT/bin/$_f" || die "bash -n failed on patched $_f"
done
unset _f
if grep -q "printf '.*hexciri-theme-ansi" "$FORK_OUT/bin/hexciri-show-done"; then
  die "hexciri-show-done still has a literal \$(hexciri-theme-ansi ...) inside single quotes"
fi
if grep -q "echo -e '.*hexciri-theme-ansi" "$FORK_OUT/bin/hexciri-update-analyze-logs"; then
  die "hexciri-update-analyze-logs still has a literal \$(hexciri-theme-ansi ...) inside single quotes"
fi
info "  update: hexciri-update patched (eos-update --aur, no snapshot, Hexciri self-update, dracut log scan)"

# No numeric summary: 08's blocks print their own per-step
# "  update: ..." lines and the legacy patch prints no numeric
# summary; CHANGED here counts only "patched: " lines (none in
# this unit's blocks), so there is nothing to total.

# mise cleanup on a real update only. The sim sets no patch-count file, so the
# host running the sim is never touched; the helper has its own fixture.
if [ -n "${HEXCIRI_PATCH_COUNT_FILE:-}" ] && [ -f "$FORK_OUT/bin/hexciri-mise-cleanup" ]; then
  bash "$FORK_OUT/bin/hexciri-mise-cleanup" || true
fi
