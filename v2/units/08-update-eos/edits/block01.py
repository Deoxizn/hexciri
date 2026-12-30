import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-launch-webapp"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = ('# New installs have Chrome; older ones may only have the Chromium they shipped with.\n'
       '*) browsers=(google-chrome.desktop chromium.desktop) ;;\n')
new = ('# New installs have Chrome; older ones may only have the Chromium they shipped with.\n'
       '# Any other Chromium-based browser Omarchy can install or supports will do after those.\n'
       '*) browsers=(google-chrome.desktop chromium.desktop brave-browser.desktop brave-origin.desktop\n'
       '  vivaldi-stable.desktop helium.desktop microsoft-edge.desktop opera.desktop) ;;\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: launch-webapp falls back to any Chromium-based browser (#25772)")
elif new in s:
    print("launch-webapp Chromium fallback: already present, skipping")
else:
    sys.exit("ERROR: launch-webapp browser fallback anchor not found")
