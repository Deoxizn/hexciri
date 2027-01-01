#!/usr/bin/env python3
"""Unit 167 block06: guard missing install/user/first-run scripts in hexciri-provision-first-run.

Hexciri does not ship upstream's install/user/first-run/ directory or
hexciri-lifecycle-dispatch, so every login logged 8x exit code 127 and never
marked first-run-user complete. Skip absent optional steps cleanly so existing
steps still run and the marker completes.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-provision-first-run"
raw = p.read_text(encoding="utf-8")

if "run_first_run_script()" in raw:
    print("bin/hexciri-provision-first-run: already guarded, skipping")
    sys.exit(0)

old = """run_first_run_step "enable user systemd units" \\
  bash "$HEXCIRI_PATH/install/user/first-run/enable-user-units.sh"
# Finalization ran it too, maybe without a session; the platform finishes what
# needs one here.
run_first_run_step "run the platform's user setup" \\
  hexciri-lifecycle-dispatch setup-user
run_first_run_step "set GNOME theme" \\
  bash "$HEXCIRI_PATH/install/user/first-run/gnome-theme.sh"
run_first_run_step "set GTK primary paste" \\
  bash "$HEXCIRI_PATH/install/user/first-run/gtk-primary-paste.sh"
run_first_run_step "apply speaker tuning" \\
  bash "$HEXCIRI_PATH/install/user/first-run/audio-tuning.sh"

hexciri-notification-wait || log_first_run "Timed out waiting for notification service; continuing"
# Superwhisper places its bar panel through the shell, so it waits for it too.
run_first_run_step "configure Superwhisper dictation" \\
  bash "$HEXCIRI_PATH/install/user/first-run/superwhisper.sh"
# Each send returns only once the server has taken the toast, so sending in
# order is enough to stack them newest-on-top.
run_first_run_step "show welcome notification" \\
  bash "$HEXCIRI_PATH/install/user/first-run/welcome.sh"
run_first_run_step "schedule Wi-Fi, agent and fingerprint notifications" \\
  bash "$HEXCIRI_PATH/install/user/first-run/wifi.sh"
"""

new = """run_first_run_script() {
  local name="$1"
  local script="$2"
  if [[ ! -f $script ]]; then
    log_first_run "Skipping: $name (missing: $script)"
    return 0
  fi
  run_first_run_step "$name" bash "$script"
}

run_first_run_script "enable user systemd units" \\
  "$HEXCIRI_PATH/install/user/first-run/enable-user-units.sh"
# Finalization ran it too, maybe without a session; the platform finishes what
# needs one here.
if command -v hexciri-lifecycle-dispatch >/dev/null 2>&1; then
  run_first_run_step "run the platform's user setup" \\
    hexciri-lifecycle-dispatch setup-user
else
  log_first_run "Skipping: run the platform's user setup (missing: hexciri-lifecycle-dispatch)"
fi
run_first_run_script "set GNOME theme" \\
  "$HEXCIRI_PATH/install/user/first-run/gnome-theme.sh"
run_first_run_script "set GTK primary paste" \\
  "$HEXCIRI_PATH/install/user/first-run/gtk-primary-paste.sh"
run_first_run_script "apply speaker tuning" \\
  "$HEXCIRI_PATH/install/user/first-run/audio-tuning.sh"

if [[ -f "$HEXCIRI_PATH/install/user/first-run/superwhisper.sh" || \\
      -f "$HEXCIRI_PATH/install/user/first-run/welcome.sh" || \\
      -f "$HEXCIRI_PATH/install/user/first-run/wifi.sh" ]]; then
  hexciri-notification-wait || log_first_run "Timed out waiting for notification service; continuing"
fi
# Superwhisper places its bar panel through the shell, so it waits for it too.
run_first_run_script "configure Superwhisper dictation" \\
  "$HEXCIRI_PATH/install/user/first-run/superwhisper.sh"
# Each send returns only once the server has taken the toast, so sending in
# order is enough to stack them newest-on-top.
run_first_run_script "show welcome notification" \\
  "$HEXCIRI_PATH/install/user/first-run/welcome.sh"
run_first_run_script "schedule Wi-Fi, agent and fingerprint notifications" \\
  "$HEXCIRI_PATH/install/user/first-run/wifi.sh"
"""

if raw.count(old) != 1:
    raise SystemExit(f"hexciri-provision-first-run: expected 1 match, got {raw.count(old)}")
p.write_text(raw.replace(old, new, 1), encoding="utf-8")
print("patched: bin/hexciri-provision-first-run (guard missing install/user/first-run scripts)")
