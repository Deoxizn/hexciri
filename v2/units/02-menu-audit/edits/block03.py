import sys

path = sys.argv[1] + "/default/hexciri/hexciri-menu.jsonc"
s = open(path).read()

# Port of upstream PR #24418: drop redundant "Desktop" suffix from AI
# desktop menu labels.
for old, new in [('"label":"Amp Desktop"', '"label":"Amp"'),
                 ('"label":"Antigravity Desktop"', '"label":"Antigravity"'),
                 ('"label":"ChatGPT Desktop"', '"label":"ChatGPT"'),
                 ('"label":"Claude Desktop"', '"label":"Claude"'),
                 ('"label":"Hermes Desktop"', '"label":"Hermes"'),
                 ('"label":"OpenCode Desktop"', '"label":"OpenCode"')]:
    s = s.replace(old, new)

open(path, "w").write(s)
print("ai-desktop-labels: done")
