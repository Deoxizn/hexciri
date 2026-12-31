#!/usr/bin/env python3
"""Unit 199 block13: Upstream #25948 — give the active window the keyboard back after an unlock."""
import os
import sys
from pathlib import Path

fork = Path(sys.argv[1])

helper = fork / "bin/hexciri-hyprland-window-refocus"
helper_content = '''#!/bin/bash

# hexciri:summary=Give the active window the keyboard back after an unlock
# hexciri:hidden=true

# Hyprland won't focus a window until it has let go of the lock.
for attempt in {1..40}; do
  hexciri-hyprland-session-locked
  (( $? == 1 )) && break
  (( attempt == 40 )) && exit 0
  sleep 0.05
done

# An unlock gives the keyboard to whatever is under the pointer. Over the
# wallpaper or the bar that is nothing, though the active window still looks
# focused. A panel left open under the lock keeps the keyboard, a window that is
# off screen or covered is left alone, and the pointer stays put. Focusing a
# window with no active monitor crashes Hyprland.
hyprctl eval "
  local window = hl.get_active_window()
  local monitor = window and window.monitor
  if not monitor or not hl.get_active_monitor() then
    return
  end

  if window.workspace ~= (monitor.active_special_workspace or monitor.active_workspace) then
    return
  end

  for _, layer in ipairs(hl.get_layers()) do
    if layer.mapped and layer.keyboard_interactivity ~= 0 then
      return
    end
  end

  local no_warps = hl.get_config('cursor.no_warps')
  hl.config({ cursor = { no_warps = true } })
  pcall(hl.dispatch, hl.dsp.focus({ window = window }))
  hl.config({ cursor = { no_warps = no_warps } })
" >/dev/null
'''
if not helper.exists() or helper.read_text(encoding="utf-8") != helper_content:
    helper.parent.mkdir(parents=True, exist_ok=True)
    helper.write_text(helper_content, encoding="utf-8")
    os.chmod(helper, 0o755)
    print("patched: bin/hexciri-hyprland-window-refocus (#25948)")
else:
    os.chmod(helper, 0o755)
    print("bin/hexciri-hyprland-window-refocus: already patched (#25948), skipping")


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#25948), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#25948)")


patch_file(
    "shell/Ui/KeyboardPanel.qml",
    [
        (
            "  onYieldingChanged: {\n"
            "    if (yielding || !open) return\n"
            "    focusPrimed = false\n"
            "    beginFocusPrime()\n",
            "  onYieldingChanged: {\n"
            "    if (yielding || !open) return\n"
            "    beginFocusPrime()\n",
        ),
        (
            "  function beginFocusPrime() {\n"
            "    if (open && backingWindowVisible) focusPrimeTimer.restart()\n"
            "  }\n",
            "  // Hyprland only restores focus under the pointer, which may be on another screen.\n"
            "  readonly property bool sessionLocked: !!bar?.sessionLocked\n"
            "  onSessionLockedChanged: if (!sessionLocked && open && !yielding) Qt.callLater(beginFocusPrime)\n\n"
            "  function beginFocusPrime() {\n"
            "    focusPrimed = false\n"
            "    if (open && backingWindowVisible) focusPrimeTimer.restart()\n"
            "  }\n",
        ),
        (
            "      if (content) contentRequested = true\n"
            "      focusPrimed = false\n"
            "      beginFocusPrime()\n",
            "      if (content) contentRequested = true\n"
            "      beginFocusPrime()\n",
        ),
    ],
    "onSessionLockedChanged: if (!sessionLocked && open && !yielding)",
)

patch_file(
    "shell/plugins/lock/Service.qml",
    [
        (
            '    logEvent("unlocked")\n'
            "    runWake()\n",
            '    logEvent("unlocked")\n'
            "    runWake()\n"
            "    refocusProcess.running = true\n",
        ),
        (
            "  Process {\n"
            "    id: wakeProcess\n"
            '    command: ["bash", "-c", "hexciri-system-wake"]\n'
            "  }\n",
            "  Process {\n"
            "    id: wakeProcess\n"
            '    command: ["bash", "-c", "hexciri-system-wake"]\n'
            "  }\n\n"
            "  Process {\n"
            "    id: refocusProcess\n"
            '    command: ["hexciri-hyprland-window-refocus"]\n'
            "  }\n",
        ),
    ],
    "id: refocusProcess",
)
