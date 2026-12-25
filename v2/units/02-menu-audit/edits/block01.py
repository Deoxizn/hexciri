import sys

path = sys.argv[1] + "/default/hexciri/hexciri-menu.jsonc"
s = open(path).read()

# Port of upstream PR #24425: missing Chromium icon in install/remove menus.
s = s.replace('"install.browser.chromium": {"icon":"","label":"Chromium",',
              '"install.browser.chromium": {"icon":"\uf268","label":"Chromium",', 1)
s = s.replace('"remove.browser.chromium": {"icon":"","label":"Chromium",',
              '"remove.browser.chromium": {"icon":"\uf268","label":"Chromium",', 1)

open(path, "w").write(s)
print("chromium-menu-icon: done")