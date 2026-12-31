import sys
fork = sys.argv[1]

def read(p):
    with open(p) as f:
        return f.read()

def write(p, text):
    with open(p, "w") as f:
        f.write(text)

def must_replace(path, old, new, what, marker=None):
    text = read(path)
    if (marker if marker is not None else new) in text:
        print("  update: %s (already applied, skipping)" % what)
        return
    assert text.count(old) == 1, "%s: anchor not unique in %s (count %d)" % (what, path, text.count(old))
    write(path, text.replace(old, new, 1))
    print("  update: %s" % what)

upd = fork + "/bin/hexciri-update"

# 1. Drop the snapshot step. BUG (2026-11-24, Devi: Prune package cache
# missing): upstream called hexciri-update-pkg-prune BEFORE the snapshot,
# with the "Before the snapshot:" comment above it, so the prune CALL was
# inside the deleted lines[start:end+1] range and got dropped with the
# snapshot. The replacement comment then claimed "the cache prune above
# stays", which was false: nothing called pkg-prune any more (sim6out
# had the call, sim7out has zero). Restore the call here, in the same
# place upstream had it: after authorize, before stay-awake / self-update
# / system-pkgs. No snapshot on Hexciri (systemd-boot + ext4), so there
# is no snapshot for the prune to precede; it just runs before any update.
lines = read(upd).splitlines(keepends=True)
_snap_done = any("No snapshot: Devi 2026-11-24" in l for l in lines)
start = next((i for i, l in enumerate(lines) if "Before the snapshot:" in l), None)
end = next((i for i, l in enumerate(lines) if "update.noSnapshot" in l), None)
assert _snap_done or (start is not None and end is not None and end > start), "snapshot block bounds wrong"
if not _snap_done:
    lines[start:end + 1] = [
        "  # No snapshot: Devi 2026-11-24, systemd-boot + ext4, no GRUB/btrfs,\n",
        "  # so snapshots are not a thing. eos-update --aur + Hexciri sync is\n",
        "  # enough. No snapshot, so the prune runs here, before any update.\n",
        "  hexciri-update-pkg-prune\n",
    ]
    write(upd, "".join(lines))
    print("  update: snapshot step dropped from hexciri-update")
else:
    print("  update: snapshot step already dropped from hexciri-update")

# 2. Hexciri self-update before update-dev, with a re-exec guard: the
# installer re-places /usr/share/hexciri/bin while this script runs.
must_replace(upd, "  hexciri-update-dev\n", "\n".join([
    "  # Hexciri self-update first: pull nyx and re-run the installer when it",
    "  # changed. On an installed machine update-dev is a no-op (HEXCIRI_PATH is",
    "  # /usr/share/hexciri, not a checkout), so it cannot pull Hexciri updates.",
    "  if [[ ${HEXCIRI_UPDATE_SELF_DONE:-0} != \"1\" ]]; then",
    "    _hexciri_update_self_before=\"$(sha256sum \"$0\" 2>/dev/null || true)\"",
    "    _hexciri_update_self_before=\"${_hexciri_update_self_before%% *}\"",
    "    HEXCIRI_UPDATE_CONTINUE_ON_SYNC_FAIL=1 hexciri-update-hexciri",
    "    _hexciri_update_self_after=\"$(sha256sum \"$0\" 2>/dev/null || true)\"",
    "    _hexciri_update_self_after=\"${_hexciri_update_self_after%% *}\"",
    "    # If this script itself changed, re-exec the new copy so the rest of",
    "    # the pipeline runs new code. Same PID after exec, so the sudo",
    "    # keepalive and the update lock survive.",
    "    if [[ -n \"$_hexciri_update_self_before\" && -n \"$_hexciri_update_self_after\" && \"$_hexciri_update_self_before\" != \"$_hexciri_update_self_after\" ]]; then",
    "      exec env HEXCIRI_UPDATE_REEXECED=1 HEXCIRI_UPDATE_SELF_DONE=1 HEXCIRI_UPDATE_LOGGED=1 \"$0\" \"$@\"",
    "    fi",
    "    export HEXCIRI_UPDATE_SELF_DONE=1",
    "  fi",
    "",
    "  hexciri-update-dev",
]) + "\n", "hexciri-update calls hexciri-update-hexciri before update-dev")

# 2b. No second Ready box after a self-update re-exec (2026-11-24, Devi:
# the confirm box showed again after "Hexciri updated to ..."). When the
# installer re-placed hexciri-update, it re-execs the new copy with
# HEXCIRI_UPDATE_REEXECED=1 (same PID, sudo keepalive and lock survive).
# The first pass already confirmed and authorized, so the re-exec must
# skip the confirm box. authorize_update itself is made a no-op on a
# re-exec (next must_replace) instead of nesting the call: the marker /
# UNATTENDED exports inserted after the call still have to run on the
# re-exec pass.
must_replace(upd, "if [[ ${1:-} == \"-y\" ]] || hexciri-update-confirm; then\n  authorize_update\n",
    "if [[ ${1:-} == \"-y\" || ${HEXCIRI_UPDATE_REEXECED:-0} == \"1\" ]] || hexciri-update-confirm; then\n  authorize_update\n",
    "hexciri-update skips the second confirm on a self-update re-exec")
must_replace(upd, "authorize_update() {\n  sudo true || return 1\n",
    "authorize_update() {\n  # Re-exec after self-update: the first pass already authorized\n  # and its sudo keepalive is still running (same PID after exec).\n  # Do not start a second keepalive the cleanup never kills.\n  if [[ ${HEXCIRI_UPDATE_REEXECED:-0} == \"1\" ]]; then\n    return 0\n  fi\n  sudo true || return 1\n",
    "authorize_update is a no-op on a self-update re-exec")

# 3. Marker path for this run only: system-pkgs sets it when eos-update --aur
# already updated the AUR, so the aur-pkgs step skips its duplicate yay run.
must_replace(upd, "  authorize_update\n",
    "  authorize_update\n  # Marker file for this run only (underscores, not hyphens, so the\n  # fork scan does not read it as a hexciri-* command name).\n  export HEXCIRI_UPDATE_EOS_MARKER=\"/tmp/hexciri_update_eos_aur_$$.marker\"\n",
    "hexciri-update exports the eos-update AUR marker path",
    marker="# Marker file for this run only")

# 3b. Unattended after the single start confirm (2026-11-24, Devi:
# once it finds an update it should all just be -y, no more Y/n
# prompts). The confirm above is the one approval; after it the run
# is unattended, so system-pkgs takes the pacman --noconfirm path
# instead of eos-update (whose yay prompts [Y/n]); the reboot step
# prompts with gum confirm on a TTY (the one exception to unattended,
# step 8g) and prints "reboot later" on a non-TTY run, and a real package
# conflict fails with "run interactively" instead of sitting on a
# prompt nobody answers.
must_replace(upd, "  authorize_update\n",
    "  authorize_update\n  export HEXCIRI_UPDATE_UNATTENDED=1\n",
    "hexciri-update is unattended after the single start confirm",
    marker="export HEXCIRI_UPDATE_UNATTENDED=1")

# 4. Cleanup removes the marker (cleanup_update calls end_update_authorization;
# the same call also appears in the main flow after boot verification, so
# anchor on the cleanup_update function header, not on the call alone).
must_replace(upd, "cleanup_update() {\n  local status=$?\n  trap - EXIT HUP INT TERM\n  end_update_authorization\n",
    "cleanup_update() {\n  local status=$?\n  trap - EXIT HUP INT TERM\n  end_update_authorization\n  rm -f \"${HEXCIRI_UPDATE_EOS_MARKER:-}\" 2>/dev/null || true\n",
    "hexciri-update cleanup removes the eos-update AUR marker")

# 5. aur-pkgs & pkg-aur-accessible: whole-file rewrite (2026-11-24, Devi:
# quiet AUR step). The EOS-marker branch prints one line ("AUR packages
# are up to date"), never "already updated by eos-update --aur, skipping".
# Otherwise yay output is captured and one status line is shown.
# Reachability probe respects the configured yay endpoint (aurrpcurl /
# aururl from `yay -Pg`), defaulting to https://aur.archlinux.org.
import os as _os
_aur_probe = fork + "/bin/hexciri-pkg-aur-accessible"
with open(_aur_probe, "w") as f:
    f.write(r'''#!/bin/bash

# omarchy:summary=Returns true if the configured AUR endpoint is up and available.

_aur_rpc_probe_url() {
  local default_url="https://aur.archlinux.org/rpc/?v=5&type=info&arg=base"
  local cfg="" rpc="" base=""
  if command -v yay >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    cfg="$(yay -Pg 2>/dev/null || true)"
    if [[ -n $cfg ]]; then
      rpc="$(printf '%s\n' "$cfg" | jq -r '.aurrpcurl // empty' 2>/dev/null || true)"
      base="$(printf '%s\n' "$cfg" | jq -r '.aururl // empty' 2>/dev/null || true)"
    fi
  fi
  if [[ -n $rpc ]]; then
    case "$rpc" in
      *\?) printf '%sv=5&type=info&arg=base\n' "$rpc" ;;
      *\?*) printf '%s&v=5&type=info&arg=base\n' "$rpc" ;;
      *) printf '%s?v=5&type=info&arg=base\n' "$rpc" ;;
    esac
  elif [[ -n $base ]]; then
    base="${base%/}"
    printf '%s/rpc/?v=5&type=info&arg=base\n' "$base"
  else
    printf '%s\n' "$default_url"
  fi
}

_aur_url="$(_aur_rpc_probe_url)"
curl -sf --connect-timeout 30 --retry 3 --retry-delay 3 -A "hexciri-update" \
  "$_aur_url" >/dev/null
''')
_os.chmod(_aur_probe, 0o755)
print("  update: hexciri-pkg-aur-accessible respects configured yay endpoint (default: aur.archlinux.org)")

_aur = fork + "/bin/hexciri-update-aur-pkgs"
with open(_aur, "w") as f:
    f.write(r'''#!/bin/bash

# omarchy:summary=Update AUR packages if any are installed

# mise exports GOROOT and GOBIN for its own Go. hexciri update runs
# this with the system PATH but the caller's environment, so /usr/bin/go would
# compile with mise's toolchain and every Go PKGBUILD fails with
# "compile: version ... does not match go tool version". With both unset,
# whichever go is on PATH uses its own root.
unset GOROOT GOBIN

# eos-update --aur already did the AUR in the system-pkgs step; the marker
# file is set by hexciri-update for this run only. One line, no "skipping",
# no duplicate yay run. In a normal `hexciri update` this branch is not
# reached (system-pkgs takes the pacman path and leaves the marker unset);
# it is kept for a standalone interactive run.
if [[ -n ${HEXCIRI_UPDATE_EOS_MARKER:-} && -f $HEXCIRI_UPDATE_EOS_MARKER ]]; then
  echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.aur)\e[0m"
  echo "AUR packages are up to date"
  exit 0
fi

_aur_rpc_probe_url() {
  local default_url="https://aur.archlinux.org/rpc/?v=5&type=info&arg=base"
  local cfg="" rpc="" base=""
  if command -v yay >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
    cfg="$(yay -Pg 2>/dev/null || true)"
    if [[ -n $cfg ]]; then
      rpc="$(printf '%s\n' "$cfg" | jq -r '.aurrpcurl // empty' 2>/dev/null || true)"
      base="$(printf '%s\n' "$cfg" | jq -r '.aururl // empty' 2>/dev/null || true)"
    fi
  fi
  if [[ -n $rpc ]]; then
    case "$rpc" in
      *\?) printf '%sv=5&type=info&arg=base\n' "$rpc" ;;
      *\?*) printf '%s&v=5&type=info&arg=base\n' "$rpc" ;;
      *) printf '%s?v=5&type=info&arg=base\n' "$rpc" ;;
    esac
  elif [[ -n $base ]]; then
    base="${base%/}"
    printf '%s/rpc/?v=5&type=info&arg=base\n' "$base"
  else
    printf '%s\n' "$default_url"
  fi
}

if pacman -Qem >/dev/null; then
  # Header FIRST, before the accessibility check (2026-11-24, Devi: the
  # AUR error appeared right under "Update mise tools" with no AUR header
  # at all, so it read as a mise error). mise never calls the AUR helper;
  # the next step after mise is this one, and its old else branch only
  # printed the red "AUR is unavailable" line, never the step header.
  echo -e "$(hexciri-theme-ansi green)\n$(hexciri-i18n update.aur)\e[0m"
  # Is the configured AUR endpoint reachable? Prefer the helper, but do NOT
  # fail with "command not found" if it is missing from the fork (2026-11-24:
  # it was not in the bin allowlist, so the fork never copied it and every
  # update reported "AUR is unavailable"). Fall back to the same curl
  # check the helper does, inline.
  _aur_probe_url="$(_aur_rpc_probe_url)"
  _aur_host="${_aur_probe_url#*://}"
  _aur_host="${_aur_host%%/*}"
  _aur_host="${_aur_host%%\?*}"
  _aur_accessible=0
  if command -v hexciri-pkg-aur-accessible >/dev/null 2>&1; then
    hexciri-pkg-aur-accessible && _aur_accessible=1 || _aur_accessible=0
  elif curl -sf --connect-timeout 10 --retry 1 --retry-delay 2 -A "hexciri-update" "$_aur_probe_url" >/dev/null 2>&1; then
    _aur_accessible=1
  fi
  if [[ "$_aur_accessible" == "1" ]]; then
    # Quiet on purpose (2026-11-24, Devi): yay prints "Searching AUR for
    # updates... there is nothing to do" and build logs. Capture it, show
    # one status line instead. Real failures print the captured output.
    _aur_log="$(mktemp /tmp/hexciri-aur.XXXXXX)"
    if yay -Sua --noconfirm --cleanafter --ignore gcc14,gcc14-libs >"$_aur_log" 2>&1; then
      _aur_ok=1
    else
      _aur_ok=0
    fi
    # thpm (2026-11-24, Devi): kicked off AUR, installed via GitHub
    # (OldJobobo/thpm) source script, not yay/pacman, so yay's
    # "Packages not in AUR: thpm" warning is expected noise. Strip it
    # from the log before judging success, and never report AUR as
    # failing / unavailable because of thpm alone: if the filtered log
    # says "there is nothing to do", it is up to date even if yay
    # exited non-zero over thpm. Failure output shows the filtered
    # log, never the thpm line.
    grep -v "Packages not in AUR: thpm" "$_aur_log" >"$_aur_log.filtered" 2>/dev/null || true
    if grep -q "there is nothing to do" "$_aur_log.filtered"; then
      echo "AUR packages are up to date"
      rm -f "$_aur_log" "$_aur_log.filtered"
    elif [[ "$_aur_ok" == "1" ]]; then
      _aur_n="$(grep -cE '(\\([0-9]+/[0-9]+\\) )?upgrading ' "$_aur_log.filtered" 2>/dev/null || true)"
      _aur_n="$(echo "$_aur_n" | tr -d ' ')"
      if [[ "$_aur_n" -gt 0 ]]; then
        echo "AUR packages updated ($_aur_n package(s))"
      else
        echo "AUR packages updated"
      fi
      grep -E "upgrading" "$_aur_log.filtered" | sed 's/^/  /' || true
      rm -f "$_aur_log" "$_aur_log.filtered"
    else
      echo "ERROR: AUR update failed, output:" >&2
      cat "$_aur_log.filtered" >&2
      rm -f "$_aur_log" "$_aur_log.filtered"
      exit 1
    fi
  else
    echo "AUR is unavailable, skipping AUR updates (${_aur_host:-aur.archlinux.org} not reachable)"
  fi
fi
''')
print("  update: hexciri-update-aur-pkgs rewritten (quiet: one status line, no duplicate yay output)")

# 6. boot: verify systemd-boot directly when lifecycle-dispatch is absent.
must_replace(fork + "/bin/hexciri-update-boot", "set -e\n",
    "set -e\n\n# x86 / systemd-boot: no lifecycle-dispatch package is registered (it is a\n# no-op on x86 and is deliberately not copied), so verify the boot chain\n# directly instead of failing with 127 on a missing command.\nif ! command -v hexciri-lifecycle-dispatch >/dev/null 2>&1; then\n  if bootctl status >/dev/null 2>&1 || sudo bootctl status >/dev/null 2>&1; then\n    exit 0\n  fi\n  echo \"Warning: bootctl status failed, boot chain not verified\" >&2\n  exit 1\nfi\n",
    "hexciri-update-boot verifies systemd-boot directly when lifecycle-dispatch is absent")

# 7. confirm: the whats-new link pointed at omacom/hexciri, which is not a repo.
# 2026-11-24: repo root, not releases/latest -- Devi does no releases/ISOs.
must_replace(fork + "/bin/hexciri-update-confirm",
    "https://github.com/omacom/hexciri/releases/latest",
    "https://github.com/Deoxizn/hexciri",
    "hexciri-update-confirm points at Deoxizn/hexciri (repo root, no releases)")

# 7c. whats-new URL reflects the installed branch (nyx), not the bare repo.
must_replace(fork + "/bin/hexciri-update-confirm",
    'hexciri-i18n update.whatsNew "https://github.com/Deoxizn/hexciri")',
    'hexciri-i18n update.whatsNew "https://github.com/Deoxizn/hexciri/tree/nyx")',
    "hexciri-update-confirm whats-new URL points at the nyx branch")

# 7b. Dead-domain cleanup (2026-11-24, Devi: no hexciri.org, no discord).
# The rename turns omarchy.org/discord into hexciri.org/discord, and
# omarchy.org/manual + omarchy.org/themes into hexciri.org/* too. None
# of those domains are Devi's, so every user-visible one points at the
# GitHub issues page / repo instead, the only help destination that
# actually exists. (geo.hexciri.org in hexciri-weather-location and
# pkgs.hexciri.org in hexciri-version-channel are left alone: the first
# needs a geo-service decision, the second is dead channel code that
# just reports "unknown".)
must_replace(fork + "/bin/hexciri-update",
    "https://hexciri.org/discord",
    "https://github.com/Deoxizn/hexciri/issues",
    "hexciri-update error footer points at Deoxizn/hexciri/issues, not hexciri.org/discord")
must_replace(fork + "/bin/hexciri-theme-install",
    "https://hexciri.org/themes/",
    "https://github.com/Deoxizn/hexciri",
    "hexciri-theme-install hint points at the repo, not hexciri.org/themes")
must_replace(fork + "/bin/hexciri-theme-set-obsidian",
    '"authorUrl": "https://hexciri.org"',
    '"authorUrl": "https://github.com/Deoxizn/hexciri"',
    "hexciri-theme-set-obsidian manifest authorUrl points at the repo, not hexciri.org")
must_replace(fork + "/bin/hexciri-launch-manual",
    'exec hexciri-launch-webapp "${site:-https://hexciri.org/}manual/"',
    'exec hexciri-launch-webapp "${site:-https://github.com/Deoxizn/hexciri/}"',
    "hexciri-launch-manual opens the repo, not hexciri.org/manual")
import re as _re7b
_loc = fork + "/default/i18n/locales.json"
_t7b = read(_loc)
_n7b = len(_re7b.findall(r'"site": "https://[^"]*hexciri[^"]*"', _t7b))
_t7b = _re7b.sub(r'"site": "https://[^"]*hexciri[^"]*"', '"site": "https://github.com/Deoxizn/hexciri/"', _t7b)
write(_loc, _t7b)
print("  update: locales.json manual sites (%d) point at the repo, not hexciri.org" % _n7b)

# 8. Theme-matched green/red in update output, 2026-11-24: upstream prints
# section headers with hardcoded \e[32m (stock Omarchy green) and errors
# with \e[31m. Replace both with hexciri-theme-ansi, which reads the green /
# red of the ACTIVE theme (current/theme/colors.toml), falling back to the
# theme accent, then dirty.pizza #33ff99 / #ff3333 with no theme set. The
# helper prints a truecolor escape, which echo -e / printf interpret.
# Scope is the update presentation path only: update-* bins, show-logo,
# show-done. Other bins keep their own colours.
for _name in ["hexciri-update", "hexciri-update-system-pkgs", "hexciri-update-keyring", "hexciri-update-aur-pkgs", "hexciri-update-dev", "hexciri-update-firmware", "hexciri-update-orphan-pkgs", "hexciri-update-pkg-prune", "hexciri-update-restart", "hexciri-update-analyze-logs", "hexciri-show-logo", "hexciri-show-done"]:
    _p = fork + "/bin/" + _name
    _t = read(_p)
    _t = _t.replace("\\e[32m", "$(hexciri-theme-ansi green)")
    _t = _t.replace("\\033[32m", "$(hexciri-theme-ansi green)")
    _t = _t.replace("\\033[0;31m", "$(hexciri-theme-ansi red)")
    _t = _t.replace("\\e[31m", "$(hexciri-theme-ansi red)")
    _t = _t.replace("\\033[31m", "$(hexciri-theme-ansi red)")
    # Command substitutions do not expand inside single-quoted printf/echo
    # strings; double-quote the two upstream scripts that use them.
    if _name == "hexciri-show-done":
        _t = _t.replace("printf '\\n$(hexciri-theme-ansi green)● \\033[0m%s'",
                        'printf "\\n$(hexciri-theme-ansi green)● \\033[0m%s"')
        _t = _t.replace("printf '\\n$(hexciri-theme-ansi red)● \\033[0m%s'",
                        'printf "\\n$(hexciri-theme-ansi red)● \\033[0m%s"')
    elif _name == "hexciri-update-analyze-logs":
        _t = _t.replace("echo -e '$(hexciri-theme-ansi red)Error: Initramfs generation may have failed. Review logs before restart.\\e[0m'",
                        'echo -e "$(hexciri-theme-ansi red)Error: Initramfs generation may have failed. Review logs before restart.\\e[0m"')
    write(_p, _t)
    print("  update: theme-matched green/red in %s" % _name)
