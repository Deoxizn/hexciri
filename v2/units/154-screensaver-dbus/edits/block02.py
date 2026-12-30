import sys

root = sys.argv[1]

# --- bin/hexciri-toggle-idle ---
fp = root + "/bin/hexciri-toggle-idle"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old0 = '# omarchy:examples=hexciri toggle idle | hexciri toggle idle stay-awake | hexciri-toggle-idle --status\n'
new0 = ('# omarchy:examples=hexciri toggle idle | hexciri toggle idle stay-awake | hexciri-toggle-idle --status\n'
        '\n'
        'set -e\n')
if old0 in s:
    s = s.replace(old0, new0, 1)
else:
    if "set -e\n" not in s:
        sys.exit("ERROR: toggle-idle set -e anchor not found")

old1 = '''    stay-awake)
      mkdir -p "$STATE_DIR"
      touch "$STATE_FILE"
      ;;
'''
new1 = '''    stay-awake)
      mkdir -p "$STATE_DIR"
      # Replace any update's ownership token without briefly allowing idle.
      marker=$(mktemp "$STATE_DIR/.stay-awake.XXXXXXXX")
      if ! mv -fT -- "$marker" "$STATE_FILE"; then
        rm -f -- "$marker"
        return 1
      fi
      ;;
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "marker=$(mktemp" not in s:
        sys.exit("ERROR: toggle-idle stay-awake anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: toggle-idle keeps Stay Awake choice across updates (#25564)")

# --- Service.qml persistStayAwake ---
fp = root + "/shell/plugins/services/idle/Service.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old2 = '''  function persistStayAwake(value) {
    var command = value
      ? "mkdir -p \\"$HOME/.local/state/hexciri/indicators\\" && touch \\"$HOME/.local/state/hexciri/indicators/stay-awake\\""
      : "rm -f \\"$HOME/.local/state/hexciri/indicators/stay-awake\\""

    if (stayAwakeStateWriter.running) {
      root.pendingStayAwakePersist = !!value
      root.hasPendingStayAwakePersist = true
      return
    }

    stayAwakeStateWriter.command = ["bash", "-lc", command]
    stayAwakeStateWriter.running = true
  }
'''
new2 = '''  function persistStayAwake(value) {
    if (stayAwakeStateWriter.running) {
      root.pendingStayAwakePersist = !!value
      root.hasPendingStayAwakePersist = true
      return
    }

    stayAwakeStateWriter.command = ["hexciri-toggle-idle", value ? "stay-awake" : "allow-idle"]
    stayAwakeStateWriter.running = true
  }
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if 'stayAwakeStateWriter.command = ["hexciri-toggle-idle"' not in s:
        sys.exit("ERROR: Service.qml persistStayAwake anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: Service.qml uses toggle-idle for Stay Awake (#25564)")
