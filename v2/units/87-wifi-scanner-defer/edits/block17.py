import sys

root = sys.argv[1]

# --- network-band ---
fp = root + "/bin/hexciri-network-band"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = 'selected_band() {\n  band_from_nm "$(nm_get 802-11-wireless.band connection show "$1")"\n}\n'
new1 = ('selected_band() {\n'
        '  local saved\n'
        '  saved=$(nm_get 802-11-wireless.band connection show "$1") || return 1\n'
        '  band_from_nm "$saved"\n'
        '}\n')
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "saved=$(nm_get 802-11-wireless.band" not in s:
        sys.exit("ERROR: selected_band anchor not found")

old2 = 'print_status() {\n  local device profile band available\n'
new2 = 'print_status() {\n  local device profile band available selected\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "local device profile band available selected" not in s:
        sys.exit("ERROR: print_status locals anchor not found")

old3 = '''  available=$(available_bands "$device" "$ssid" "$band")
  profile=$(wifi_profile "$device")

  printf 'band\\t%s\\n' "$band"
  printf 'available\\t%s\\n' "$available"
  if [[ -n $profile ]]; then printf 'selected\\t%s\\n' "$(selected_band "$profile")"; fi
'''
new3 = '''  available=$(available_bands "$device" "$ssid" "$band")
  profile=$(wifi_profile "$device")

  if [[ -n $profile ]]; then
    selected=$(selected_band "$profile") || {
      echo "Error: could not read the saved Wi-Fi band." >&2
      return 1
    }
  fi

  printf 'band\\t%s\\n' "$band"
  printf 'available\\t%s\\n' "$available"
  if [[ -n $profile ]]; then printf 'selected\\t%s\\n' "$selected"; fi
'''
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if "selected=$(selected_band" not in s:
        sys.exit("ERROR: print_status body anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-band distinguishes failed lookups (#24833)")

# --- Panel.qml bandProc ---
fp = root + "/shell/plugins/panels/network/Panel.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old4 = '''  Process {
    id: bandProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.updateBand(text)
    }
  }
'''
new4 = '''  Process {
    id: bandProc
    stdout: StdioCollector {
      id: bandOutput
      waitForEnd: true
    }
    onExited: function(exitCode) {
      if (exitCode === 0) root.updateBand(bandOutput.text)
    }
  }
'''
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if "onExited: function(exitCode)" not in s:
        sys.exit("ERROR: Panel.qml bandProc anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Panel.qml preserves last band on failed poll (#24833)")
