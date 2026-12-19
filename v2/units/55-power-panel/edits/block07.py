import sys

root = sys.argv[1]
fp = root + "/shell/plugins/panels/power/Model.js"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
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


edit('\nfunction batteryFraction(device) {\n  return device && device.isPresent ? Math.max(0, Math.min(1, device.percentage)) : 0\n}\n\n// rateFresh is false while the charge rate still dates from before external\n',
     '\nfunction batteryFraction(device) {\n  return device && device.isPresent ? Math.max(0, Math.min(1, device.percentage)) : 0\n}\n\n// UPower also uses its display device for a UPS. Keep showing present devices\n// with an unknown type so existing untyped batteries stay visible.\nfunction isMachineBattery(device, types) {\n  if (!(device && device.isPresent)) return false\n  return device.type === types.Battery || device.type === types.Unknown\n}\n\n// rateFresh is false while the charge rate still dates from before external\n',
     'shell/plugins/panels/power/Model.js hunk 1')

edit('    parseProfiles: parseProfiles,\n    profileIcon: profileIcon,\n    batteryFraction: batteryFraction,\n    chargeThresholdActive: chargeThresholdActive,\n    batteryIcon: batteryIcon,\n    modeLabel: modeLabel,\n',
     '    parseProfiles: parseProfiles,\n    profileIcon: profileIcon,\n    batteryFraction: batteryFraction,\n    isMachineBattery: isMachineBattery,\n    chargeThresholdActive: chargeThresholdActive,\n    batteryIcon: batteryIcon,\n    modeLabel: modeLabel,\n',
     'shell/plugins/panels/power/Model.js hunk 2')

print("power display devices: %d edits applied" % changed)
