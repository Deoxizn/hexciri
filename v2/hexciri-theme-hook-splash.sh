#!/usr/bin/env bash
# 92-hexciri-splash — push the new theme colors to the greetd login screen
# and rebuild the boot splash image.
# Runs hexciri-theme-set-splash, which resolves the palette from the
# just-applied theme and writes /var/lib/hexciri/login/colors for the
# greeter (via the passwordless sudoers rule, or pkexec). The boot splash
# bakes those same colors into the initramfs, so the image is rebuilt in
# the background when they changed (hexciri-boot-sync-dracut hashes the
# inputs and no-ops when nothing did). Best-effort: a failure only warns,
# it never blocks the theme change itself.
#
# The splash/login/shutdown functions live in the theme-set functions
# library (bin/hexciri-theme-set-functions) so the orchestrator and this
# hook share one implementation. Older installs without the library fall
# back to the original inline body below, unchanged.
_hexciri_functions=""
for _hexciri_f in "${HEXCIRI_PATH:-/usr/share/hexciri}/bin/hexciri-theme-set-functions" \
                 /usr/share/hexciri/bin/hexciri-theme-set-functions; do
  if [[ -r $_hexciri_f ]]; then
    _hexciri_functions="$_hexciri_f"
    break
  fi
done
if [[ -n $_hexciri_functions ]]; then
  # shellcheck source=/dev/null
  . "$_hexciri_functions"
  hexciri_theme_set_splash_apply
  unset _hexciri_functions _hexciri_f
  exit 0
fi
unset _hexciri_functions _hexciri_f

if command -v hexciri-theme-set-splash >/dev/null 2>&1; then
  hexciri-theme-set-splash 2>/dev/null || echo "login colors: could not write /var/lib/hexciri/login/colors (next theme change retries)" >&2
fi
# Rebuild the boot image in the background (locked, hash-gated): a theme
# change must not wait on a dracut rebuild. sudo -n needs the passwordless
# rule for the helper; without it this fails silently in the background.
if command -v hexciri-boot-sync-dracut >/dev/null 2>&1; then
  nohup sudo -n /usr/share/hexciri/bin/hexciri-boot-sync-dracut >/dev/null 2>&1 &
  disown 2>/dev/null || true
fi
