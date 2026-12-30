import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-band"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #23310: iwd ignores band pins, but NetworkManager still filters its
# synthetic APs by the saved band, so a pin can prevent autoconnect. Refuse the
# pin when the live backend is iwd, leave the profile alone when it is unknown.
edit("""wifi_profile() {
  local profile
  if profile=$(nm_get GENERAL.CONNECTION device show "$1") && [[ $profile != "--" ]]; then
    printf '%s\\n' "$profile"
  fi
}
""",
     """wifi_profile() {
  local profile
  if profile=$(nm_get GENERAL.CONNECTION device show "$1") && [[ $profile != "--" ]]; then
    printf '%s\\n' "$profile"
  fi
}

# iwd ignores band pins, but NetworkManager still filters its synthetic APs
# by the saved band. A pin can prevent autoconnect after disconnecting.
# Return 2 if the live backend cannot be read so the caller leaves the link alone.
wifi_backend_is_iwd() {
  local device=$1 owner connected
  local -a bus=(busctl --system --auto-start=no --timeout=2)

  owner=$("${bus[@]}" call org.freedesktop.DBus /org/freedesktop/DBus \\
    org.freedesktop.DBus NameHasOwner s net.connman.iwd 2>/dev/null) || return 2
  case "$owner" in
    "b false") return 1 ;;
    "b true") ;;
    *) return 2 ;;
  esac

  # iwd can list an idle interface even while wpa_supplicant is using it.
  connected=$("${bus[@]}" --json=short call net.connman.iwd / \\
    org.freedesktop.DBus.ObjectManager GetManagedObjects 2>/dev/null |
    jq -r --arg device "$device" '
      select(.type == "a{oa{sa{sv}}}" and (.data[0] | type) == "object")
      | any(.data[0][];
          .["net.connman.iwd.Device"].Name.data == $device
          and (.["net.connman.iwd.Station"].ConnectedNetwork.data // "/") != "/")
    ' 2>/dev/null) || return 2
  case "$connected" in
    true) return 0 ;;
    false) return 1 ;;
    *) return 2 ;;
  esac
}
""",
     "network-band: detect the live iwd backend")

edit("""  if [[ $target == "auto" ]]; then
    desired=""
  else
    read_link "$device"
""",
     """  if [[ $target == "auto" ]]; then
    desired=""
  else
    if wifi_backend_is_iwd "$device"; then
      echo "Error: Wi-Fi band pinning is not supported with NetworkManager's iwd backend." >&2
      exit 1
    elif (($? != 1)); then
      echo "Error: could not determine the active Wi-Fi backend." >&2
      exit 1
    fi
    read_link "$device"
""",
     "network-band: refuse a pin under iwd")

print("iwd band guard: %d edits applied" % changed)
