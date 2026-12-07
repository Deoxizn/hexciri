#!/usr/bin/env bash
# 92-hexciri-splash — push the new theme colors to the greetd login screen.
# Runs hexciri-theme-set-splash, which resolves the palette from the
# just-applied theme and writes /var/lib/hexciri/login/colors for the
# greeter (via the passwordless sudoers rule, or pkexec). Best-effort:
# a failure only warns, it never blocks the theme change itself.
if command -v hexciri-theme-set-splash >/dev/null 2>&1; then
  hexciri-theme-set-splash 2>/dev/null || echo "login colors: could not write /var/lib/hexciri/login/colors (next theme change retries)" >&2
fi
