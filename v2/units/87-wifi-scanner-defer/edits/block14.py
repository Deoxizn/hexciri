import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-band"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = "wifi_profile() {\n  nm_get GENERAL.CONNECTION device show \"$1\"\n}\n"
new1 = ("# Several profiles can have the same name. Keep the active UUID through rollback.\n"
        "wifi_profile() {\n"
        "  local uuid\n"
        "  uuid=$(nm_get GENERAL.CON-UUID device show \"$1\") || return\n"
        "  if [[ $uuid != \"--\" ]]; then printf '%s\\n' \"$uuid\"; fi\n"
        "}\n")
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "uuid=$(nm_get GENERAL.CON-UUID" not in s:
        sys.exit("ERROR: wifi_profile anchor not found")

old2 = '  band_from_nm "$(nm_get 802-11-wireless.band connection show "$1")"\n'
new2 = '  band_from_nm "$(nm_get 802-11-wireless.band connection show uuid "$1")"\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if 'connection show uuid "$1"' not in s:
        sys.exit("ERROR: selected_band anchor not found")

old3 = '  previous=$(nm_get 802-11-wireless.band connection show "$profile")\n'
new3 = '  previous=$(nm_get 802-11-wireless.band connection show uuid "$profile")\n'
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if 'connection show uuid "$profile"' not in s:
        sys.exit("ERROR: previous anchor not found")

old4 = '  nmcli connection modify "$profile" 802-11-wireless.band "$desired" >/dev/null\n'
new4 = '  nmcli connection modify uuid "$profile" 802-11-wireless.band "$desired" >/dev/null\n'
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if 'modify uuid "$profile"' not in s:
        sys.exit("ERROR: modify anchor not found")

old5 = '  if ! nmcli connection up "$profile" >/dev/null 2>&1; then\n    nmcli connection modify "$profile" 802-11-wireless.band "$previous" >/dev/null\n    nmcli connection up "$profile" >/dev/null 2>&1 || true\n'
new5 = '  if ! nmcli connection up uuid "$profile" ifname "$device" >/dev/null 2>&1; then\n    nmcli connection modify uuid "$profile" 802-11-wireless.band "$previous" >/dev/null\n    nmcli connection up uuid "$profile" ifname "$device" >/dev/null 2>&1 || true\n'
if old5 in s:
    s = s.replace(old5, new5, 1)
else:
    if 'up uuid "$profile" ifname "$device"' not in s:
        sys.exit("ERROR: reconnect anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-band keeps active profile across same-named profiles (#25432)")
