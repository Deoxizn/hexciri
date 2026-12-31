#!/usr/bin/env python3
"""Unit 167 block05: Upstream #26034 — pause hidden browser prewarm in power-saver."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

prewarm = fork / "bin/hexciri-launch-browser-prewarm"
pw_raw = prewarm.read_text(encoding="utf-8")
if "hexciri-browser-prewarm-paused" not in pw_raw:
    old_pw = (
        "# Without a window, Chromium exits once startup settles and again whenever its\n"
        "# last window closes. --keep-alive-for-test holds it open through both.\n"
        'exec "$browser" --no-startup-window --keep-alive-for-test\n'
    )
    new_pw = (
        'pause_marker=""\n'
        "if [[ -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR ]]; then\n"
        '  pause_marker="$XDG_RUNTIME_DIR/hexciri-browser-prewarm-paused"\n'
        "fi\n\n"
        "# Skip keeping a hidden browser resident in power-saver; record a runtime\n"
        "# marker so hexciri-powerprofiles-set resumes prewarming when leaving it.\n"
        'if [[ $(powerprofilesctl get 2>/dev/null) == "power-saver" ]]; then\n'
        "  if [[ -n $pause_marker && ! -L $pause_marker ]]; then\n"
        '    : >"$pause_marker" 2>/dev/null || true\n'
        "  fi\n"
        "  exit 0\n"
        "fi\n\n"
        "if [[ -n $pause_marker && ! -L $pause_marker ]]; then\n"
        '  rm -f -- "$pause_marker" 2>/dev/null || true\n'
        "fi\n\n"
        + old_pw
    )
    if pw_raw.count(old_pw) != 1:
        raise SystemExit(f"hexciri-launch-browser-prewarm: expected 1 match, got {pw_raw.count(old_pw)}")
    prewarm.write_text(pw_raw.replace(old_pw, new_pw, 1), encoding="utf-8")
    print("patched: bin/hexciri-launch-browser-prewarm (#26034)")
else:
    print("bin/hexciri-launch-browser-prewarm: already patched (#26034), skipping")

pps = fork / "bin/hexciri-powerprofiles-set"
pps_raw = pps.read_text(encoding="utf-8")
if "sync_browser_prewarm" not in pps_raw:
    old_pps = 'if (( apply_profile )); then\n  HEXCIRI_POWERPROFILES_LOCKED=0 hexciri-shell -q battery refreshPowerProfile >/dev/null 2>&1 || true\nfi\n'
    new_pps = (
        "sync_browser_prewarm() {\n"
        "  [[ -n ${WAYLAND_DISPLAY:-} && -n ${XDG_RUNTIME_DIR:-} && -d $XDG_RUNTIME_DIR ]] || return 0\n\n"
        '  local pause_marker="$XDG_RUNTIME_DIR/hexciri-browser-prewarm-paused"\n\n'
        '  if [[ $profile == "power-saver" ]]; then\n'
        "    if systemctl --user is-active --quiet hexciri-browser-prewarm.service 2>/dev/null &&\n"
        "      ! hexciri-runs-browser; then\n"
        "      if systemctl --user stop --no-block hexciri-browser-prewarm.service >/dev/null 2>&1 &&\n"
        "        [[ ! -L $pause_marker ]]; then\n"
        '        : >"$pause_marker" 2>/dev/null || true\n'
        "      fi\n"
        "    fi\n"
        "  elif [[ -f $pause_marker && ! -L $pause_marker ]]; then\n"
        '    rm -f -- "$pause_marker" 2>/dev/null || true\n'
        "    systemctl --user start --no-block hexciri-browser-prewarm.service >/dev/null 2>&1 || true\n"
        "  fi\n"
        "}\n\n"
        "sync_browser_prewarm\n\n"
        + old_pps
    )
    if pps_raw.count(old_pps) != 1:
        raise SystemExit(f"hexciri-powerprofiles-set: expected 1 match, got {pps_raw.count(old_pps)}")
    pps.write_text(pps_raw.replace(old_pps, new_pps, 1), encoding="utf-8")
    print("patched: bin/hexciri-powerprofiles-set (#26034)")
else:
    print("bin/hexciri-powerprofiles-set: already patched (#26034), skipping")
