import sys

root = sys.argv[1]
rel = "bin/hexciri-device-gpu-hybrid"
fp = root + "/" + rel


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    _die("%s not in fork output, cannot extend the display-mode toggle" % rel)

MARKER = "# Patch 132: Dedicated mode also switches to iGPU"
if MARKER in s:
    print("display-mode toggle Dedicated case: already present, skipping")
    sys.exit(0)

OLD = '''"Hybrid")
  if gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n gpu.useIntegrated)"; then'''
NEW = '''# Patch 132: Dedicated mode also switches to iGPU. Patch 82's
# menu guards show "Switch to iGPU" in any non-Integrated mode, but
# this toggle only handled Integrated <-> Hybrid and errored on
# Dedicated. Dedicated -> Integrated needs exactly the Hybrid ->
# Integrated steps below (delay-start override, force-igpu sleep
# hook, config rewrite to Integrated, reboot), so share the case.
# Other modes (Vfio, eGPU, MuxDgpu) still hit the *) error.
"Hybrid"|"Dedicated")
  if gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$(hexciri-i18n gpu.useIntegrated)"; then'''
if s.count(OLD) != 1:
    _die("anchor not found exactly once in %s (count %d): Hybrid -> Integrated case" % (rel, s.count(OLD)))
s = s.replace(OLD, NEW, 1)
with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: display-mode toggle Dedicated case shares the Hybrid -> Integrated body")
