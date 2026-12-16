import sys

root = sys.argv[1]
fp = root + "/default/hypr/nvidia.lua"

# Upstream #23016: libva-nvidia-driver's egl backend is broken on driver 525+
# (the 580xx branch for Maxwell/Pascal/Volta), and the direct backend does not
# need GSP firmware. Non-GSP cards do not install libva-nvidia-driver by
# default, so leave LIBVA_DRIVER_NAME unset there.
OLD = """  local nvidia_is_display = o.shell_succeeds(o.shell_quote(nvidia_display))
  if o.shell_succeeds(o.shell_quote(nvidia_gsp)) then
    hl.env("NVD_BACKEND", "direct")
    if nvidia_is_display then
      hl.env("LIBVA_DRIVER_NAME", "nvidia")
      hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    end
  elseif o.shell_succeeds(o.shell_quote(nvidia_without_gsp)) then
    hl.env("NVD_BACKEND", "egl")
    if nvidia_is_display then
      hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    end
  end
"""
NEW = """  local has_gsp = o.shell_succeeds(o.shell_quote(nvidia_gsp))
  if has_gsp or o.shell_succeeds(o.shell_quote(nvidia_without_gsp)) then
    -- libva-nvidia-driver's egl backend is broken on driver 525+ (including the
    -- 580xx branch for Maxwell/Pascal/Volta), and its direct backend does not
    -- require GSP firmware.
    hl.env("NVD_BACKEND", "direct")

    -- On hybrid laptops the display is wired to the iGPU, so forcing NVIDIA's
    -- VA-API/GLX drivers globally breaks Chromium-based browsers (black video).
    -- Only apply those when NVIDIA actually drives the display; non-GSP cards
    -- do not install libva-nvidia-driver by default, so leave LIBVA_DRIVER_NAME
    -- unset there and let libva auto-detect if installed.
    if o.shell_succeeds(o.shell_quote(nvidia_display)) then
      if has_gsp then
        hl.env("LIBVA_DRIVER_NAME", "nvidia")
      end
      hl.env("__GLX_VENDOR_LIBRARY_NAME", "nvidia")
    end
  end
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("direct NVD_BACKEND: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): nvidia env" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: direct NVD_BACKEND without GSP")
print("nvidia backend: done")
