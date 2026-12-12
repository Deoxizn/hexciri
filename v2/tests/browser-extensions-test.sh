#!/bin/bash
# Focused fixture test for hexciri-install-browser-extensions (unit 86).
#
# Cases: stale Brave Origin flags repaired without losing user flags or
# extensions, --check current/stale exit codes, a native host manifest
# missing one shipped allowed_origins entry repaired without losing a
# user origin.
#
# Run: bash v2/tests/browser-extensions-test.sh
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
unit="$here/../units/86-browser-memory-saver"
script="$unit/files/bin/hexciri-install-browser-extensions"
[ -f "$script" ] || { echo "ERROR: $script not found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
home="$tmp/home"
hex="$tmp/hexciri"
mkdir -p "$home/.config/BraveSoftware/Brave-Origin" \
  "$hex/config" "$hex/install/helpers" "$hex/default/chromium/native-messaging-hosts" "$hex/bin"
cp /usr/share/hexciri/install/helpers/browser-policy.sh "$hex/install/helpers/"
cp /usr/share/hexciri/install/helpers/as-root.sh "$hex/install/helpers/"
cp /usr/share/hexciri/config/chromium-flags.conf "$hex/config/"
cp /usr/share/hexciri/default/chromium/native-messaging-hosts/*.json "$hex/default/chromium/native-messaging-hosts/"
: >"$hex/bin/hexciri-chromium-copy-url-host"
: >"$hex/bin/hexciri-chromium-ytdlp-host"

flags="$home/.config/brave-origin-flags.conf"
host_dir="$home/.config/BraveSoftware/Brave-Origin/NativeMessagingHosts"
run() { HOME="$home" HEXCIRI_PATH="$hex" bash "$script" "$@"; }
fail=0
check() { if ! eval "$2"; then echo "FAIL: $1"; fail=1; else echo "ok: $1"; fi; }

# Stale flags: a user flag, a user extension, and only one shipped extension.
user_ext=/home/devi/.local/share/user-ext
cat >"$flags" <<EOF
--user-flag
--load-extension=$user_ext,/usr/share/hexciri/default/chromium/extensions/copy-url
EOF

run --check brave-origin && { echo "FAIL: --check passed on stale flags"; fail=1; } || echo "ok: --check fails on stale flags"

run brave-origin

check "user flag preserved" 'grep -qx -- --user-flag "$flags"'
check "user extension preserved" 'grep -qF -- "$user_ext" "$flags"'
while read -r ext; do
  check "shipped extension present: ${ext##*/}" 'grep -qF -- "$ext" "$flags"'
done < <(sed -n 's/^--load-extension=//p' "$hex/config/chromium-flags.conf" | tr ',' '\n')

run --check brave-origin && echo "ok: --check passes when current" || { echo "FAIL: --check still failing after repair"; fail=1; }

# Host manifest missing one shipped origin, with a user origin of its own.
host="$host_dir/com.hexciri.copy_url.json"
mkdir -p "$host_dir"
jq --arg path "$hex/bin/hexciri-chromium-copy-url-host" \
  '.path = $path | .allowed_origins = [.allowed_origins[0], "chrome-extension://userorigin/"]' \
  "$hex/default/chromium/native-messaging-hosts/com.hexciri.copy_url.json" >"$host"

run --check brave-origin && { echo "FAIL: --check passed with a missing host origin"; fail=1; } || echo "ok: --check fails on a missing host origin"

run brave-origin

check "missing shipped origin added" 'jq -e --slurpfile want "$hex/default/chromium/native-messaging-hosts/com.hexciri.copy_url.json" ".allowed_origins | contains(\$want[0].allowed_origins)" "$host" >/dev/null'
check "user origin preserved" 'jq -e ".allowed_origins | index(\"chrome-extension://userorigin/\")" "$host" >/dev/null'
check "existing host path preserved" '[[ $(jq -r .path "$host") == "$hex/bin/hexciri-chromium-copy-url-host" ]]'

run --check brave-origin && echo "ok: --check passes after host repair" || { echo "FAIL: --check after host repair"; fail=1; }

exit "$fail"
