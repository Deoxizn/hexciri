import sys

root = sys.argv[1]

# Model.js
fp = root + "/shell/plugins/panels/network/Model.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '  if (needsCredentials && reason === r.WifiAuthTimeout) return t("network.wrongPassword", "Wrong password")\n'
new1 = '  if (needsCredentials && reason === r.WifiAuthTimeout) return t("network.timedOutConnecting", "Timed out connecting")\n'
if old1 in s:
    s = s.replace(old1, new1, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network Model.js reports timeout (#25676)")
elif new1 in s:
    print("network Model.js timeout: already present, skipping")
else:
    sys.exit("ERROR: network Model.js anchor not found")

# Panel.qml
fp = root + "/shell/plugins/panels/network/Panel.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old2 = '          text: row.isFailed ? Commons.I18n.t("network.wrongPassword") : Commons.I18n.t("network.connecting")\n'
new2 = '          text: row.isFailed ? root.failureReason : Commons.I18n.t("network.connecting")\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: network Panel.qml uses failureReason (#25676)")
elif new2 in s:
    print("network Panel.qml failureReason: already present, skipping")
else:
    sys.exit("ERROR: network Panel.qml anchor not found")
