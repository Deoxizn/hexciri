import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-battery-low"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old = ('hexciri-notification-send --transient -g 󱐋 -u critical "$(hexciri-i18n battery.lowTitle)" "$(hexciri-i18n battery.lowBody "$level")" -i battery-caution\n'
       'hexciri-hook battery-low "$level"\n')
new = ('status=0\n'
       'hexciri-notification-send --transient -g 󱐋 -u critical "$(hexciri-i18n battery.lowTitle)" "$(hexciri-i18n battery.lowBody "$level")" -i battery-caution || status=$?\n'
       'hexciri-hook battery-low "$level"\n'
       'exit "$status"\n')
if old in s:
    s = s.replace(old, new, 1)
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
    print("patched: battery-low runs hook and reports notification failure (#25445)")
elif new in s:
    print("battery-low notification failure: already present, skipping")
else:
    sys.exit("ERROR: battery-low anchor not found")
