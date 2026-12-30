import sys

root = sys.argv[1]

# Model.js
fp = root + "/shell/plugins/panels/audio/Model.js"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = "function outputVolumeName(volume, muted, tr) {\n  var t = typeof tr === \"function\" ? tr : function(key, english) { return english }\n  if (muted) return t(\"audio.level.muted\", \"Muted\")\n"
new1 = "function outputVolumeName(volume, muted, tr, inputUnmuted) {\n  var t = typeof tr === \"function\" ? tr : function(key, english) { return english }\n  if (muted && inputUnmuted) return t(\"audio.level.outputMuted\", \"Output muted\")\n  if (muted) return t(\"audio.level.muted\", \"Muted\")\n"
if old1 in s:
    s = s.replace(old1, new1, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: audio Model.js names muted output beside live mic (#23884)")
elif new1 in s:
    print("audio Model.js outputMuted: already present, skipping")
else:
    sys.exit("ERROR: audio Model.js anchor not found")

# Panel.qml
fp = root + "/shell/plugins/panels/audio/Panel.qml"
with open(fp, encoding="utf-8") as f:
    s = f.read()

old2 = "   return Model.outputVolumeName(volume, muted, Commons.I18n.t)\n"
new2 = "   return Model.outputVolumeName(volume, muted, Commons.I18n.t, hasInput && !inputMuted)\n"
if old2 in s:
    s = s.replace(old2, new2, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: audio Panel.qml passes inputUnmuted (#23884)")
elif new2 in s:
    print("audio Panel.qml inputUnmuted: already present, skipping")
else:
    sys.exit("ERROR: audio Panel.qml anchor not found")
