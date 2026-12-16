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


# Upstream #22379: sync the camera-privacy LED at start and bind the webcam keys.
edit("default/hypr/autostart.lua",
     '  hl.exec_cmd(o.launch("hexciri-hyprland-monitor-watch"))\n',
     '''  hl.exec_cmd(o.launch("hexciri-hyprland-monitor-watch"))

  -- Only where a privacy LED (or the verified ASUS device tree) exists.
  local function present(path)
    local handle = io.open(path, "r")
    if handle then handle:close() return true end
    return false
  end
  if present("/sys/class/leds/asus::camera/brightness")
    or present("/sys/class/leds/platform::camera/brightness")
    or (present("/sys/class/leds/orange:indicator/brightness")
      and present("/proc/device-tree/compatible"))
  then
    hl.exec_cmd("hexciri-camera-privacy sync")
  end
''',
     "autostart syncs the camera privacy LED")

edit("default/hypr/bindings/media.lua",
     'o.bind("XF86AudioMicMute", "Mute microphone", "hexciri-audio-input-mute", { locked = true })\n',
     'o.bind("XF86AudioMicMute", "Mute microphone", "hexciri-audio-input-mute", { locked = true })\n'
     'o.bind("XF86WebCam", "Sync camera privacy", "hexciri-camera-privacy", { locked = true, non_consuming = true })\n'
     'o.bind("XF86CameraAccessToggle", "Sync camera privacy", "hexciri-camera-privacy", { locked = true, non_consuming = true })\n',
     "media binds the webcam privacy keys")

edit("shell/plugins/osd/OsdModel.js",
     '''  if (n === "microphone" || n === "mic") return "󰍬"
''',
     '''  if (n === "microphone" || n === "mic") return "󰍬"
  if (n === "camera-off" || n === "camera-muted" || n === "camera-disabled") return "󰗟"
  if (n === "camera" || n === "webcam") return "󰄀"
''',
     "OSD knows the camera glyphs")

edit("default/i18n/en/cli.json",
     '  "browser.webappNeedsChromiumHint": "Install Chromium with: hexciri install browser chromium",\n',
     '  "browser.webappNeedsChromiumHint": "Install Chromium with: hexciri install browser chromium",\n'
     '  "camera.disabled": "Camera disabled",\n'
     '  "camera.enabled": "Camera enabled",\n',
     "cli.json camera strings")

print("camera privacy: %d edits applied" % changed)
