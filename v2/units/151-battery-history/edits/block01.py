import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


# Upstream #23362: a manual brightness step must be able to reach zero, and a
# step up from a dark backlight must leave it.
edit("bin/hexciri-brightness-display",
     "    (( target < 1 )) && target=1\n",
     "    (( target < 0 )) && target=0\n",
     "brightness: a manual step reaches zero")

edit("bin/hexciri-brightness-display-ddc",
     """  if (( amount == 5 && percent <= 5 )); then
    (( target = percent - 1 ))
""",
     """  if (( amount == 5 && percent <= 5 )); then
    (( target = current == 1 ? 0 : percent - 1 ))
""",
     "ddc: the last step reaches zero")

edit("bin/hexciri-brightness-display-ddc",
     """(( target < 1 )) && target=1
(( target > 100 )) && target=100
(( raw_target = (target * maximum + 50) / 100 ))
""",
     """(( target < 0 )) && target=0
(( target > 100 )) && target=100
(( raw_target = (target * maximum + 50) / 100 ))
(( target > 0 && raw_target == 0 )) && raw_target=1
""",
     "ddc: zero is allowed, a positive target never rounds to zero")

edit("shell/services/BrightnessModel.js",
     """// hexciri-brightness-display's steps for the brightness keys: 1% at or below
// 5%, otherwise 5%, kept between 1% and 100%.
function brightnessKeyTarget(action, current) {
  if (action === "raise") return Math.min(current < 5 ? current + 1 : current + 5, 100)
  return Math.max(current <= 5 ? current - 1 : current - 5, 1)
}
""",
     """// hexciri-brightness-display's steps for the brightness keys: 1% at or below
// 5%, otherwise 5%, kept between 0% and 100%.
function brightnessKeyTarget(action, current) {
  if (action === "raise") return Math.min(current < 5 ? current + 1 : current + 5, 100)
  return Math.max(current <= 5 ? current - 1 : current - 5, 0)
}
""",
     "BrightnessModel: the key steps reach zero")

print("brightness zero: %d edits applied" % changed)
