import sys

# Upstream #7726 (2026-12-11): detect fingerprint readers by USB interface.
# Composite readers can expose a generic product name (e.g. a Broadcom
# ControlVault) while only one interface names the fingerprint function.
# Detection only: this says a reader is present, it claims no driver support.
# The sysfs root stays overridable through HEXCIRI_USB_DEVICES_PATH, as the
# base script already has it.

root = sys.argv[1]
fp = root + "/bin/hexciri-hw-fingerprint"

OLD_FN = r"""  return 1
}

for dev in "$usb_devices_path"/*; do
"""

NEW_FN = r"""  return 1
}

has_fingerprint_interface() {
  local intf name
  for intf in "$1"/*:*; do
    [[ -r $intf/interface ]] || continue
    name=$(<"$intf/interface")
    name=${name,,}
    [[ $name == *fingerprint* || $name == *biometric* ]] && return 0
  done
  return 1
}

for dev in "$usb_devices_path"/*; do
"""

OLD_CALL = r"""    [[ $product == *fingerprint* || $product == *biometric* || $product == *elan:arm-m4* || $product == "fpc "* ]] && exit 0
  fi

  if [[ -r $dev/idVendor ]]; then
"""

NEW_CALL = r"""    [[ $product == *fingerprint* || $product == *biometric* || $product == *elan:arm-m4* || $product == "fpc "* ]] && exit 0
  fi

  # Composite devices can expose a generic product name while identifying the
  # fingerprint reader only on one USB interface.
  has_fingerprint_interface "$dev" && exit 0

  if [[ -r $dev/idVendor ]]; then
"""

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("ERROR: %s not in fork output" % fp, file=sys.stderr)
    sys.exit(1)

changed = []
for old, new, label in (
    (OLD_FN, NEW_FN, "hw-fingerprint: has_fingerprint_interface"),
    (OLD_CALL, NEW_CALL, "hw-fingerprint: check the USB interface descriptor"),
):
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor for %s occurs %d times in %s, want exactly 1"
              % (label, s.count(old), fp), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed.append(label)

if changed:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s)
for label in changed:
    print("patched: %s" % label)
print("patch 97: %d fingerprint detection edit(s) applied" % len(changed))
