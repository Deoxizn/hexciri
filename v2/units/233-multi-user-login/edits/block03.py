"""Stage 3 (#26226): login-screen monitor layout wiring.

Preserves unit 179's `auth required pam_permit.so` in etc/pam.d/greetd-greeter.
"""
import sys
from pathlib import Path

fork_out = Path(sys.argv[1])
patched = []


def replace_once(rel: str, old: str, new: str, marker: str) -> None:
    p = fork_out / rel
    if not p.exists():
        sys.exit(f"233/block03: missing {rel}")
    s = p.read_text()
    if marker in s:
        return
    count = s.count(old)
    if count != 1:
        sys.exit(f"233/block03: {rel} anchor count={count} (want 1) for marker={marker!r}")
    p.write_text(s.replace(old, new, 1))
    patched.append(f"{rel}: {marker}")


# 1. default/hypr/toggles.lua: load monitor-login after monitor-settings
replace_once(
    "default/hypr/toggles.lua",
    'require("default.hypr.monitor-settings")\n',
    'require("default.hypr.monitor-settings")\n\nrequire("default.hypr.monitor-login")\n',
    'default.hypr.monitor-login',
)

# 2. default/splash/greeter.lua: suppress scale notification + apply saved monitors
replace_once(
    "default/splash/greeter.lua",
    '    disable_splash_rendering = true,\n',
    '    disable_splash_rendering = true,\n    disable_scale_notification = true,\n',
    'disable_scale_notification',
)
greeter_lua = fork_out / "default/splash/greeter.lua"
gl = greeter_lua.read_text()
if "/var/lib/hexciri/login/monitors" not in gl:
    gl = gl.rstrip("\n") + """

-- The monitors as on the desktop used last (default/hypr/monitor-login.lua),
-- which hexciri-login-monitors has checked and left here as this login screen
-- starts. What a line leaves out, and a monitor without one, is Hyprland's to
-- choose, as it all is before the first desktop.
local monitors = io.open("/var/lib/hexciri/login/monitors", "r")
if monitors then
  for line in monitors:lines() do
    local mode, position, scale, transform, output = line:match("^([^\\t]*)\\t([^\\t]*)\\t([^\\t]*)\\t([^\\t]+)\\t(.+)$")
    if output then
      hl.monitor({
        output = output,
        mode = mode ~= "" and mode or "preferred",
        position = position ~= "" and position or "auto",
        scale = tonumber(scale) or "auto",
        transform = tonumber(transform),
      })
    end
  end
  monitors:close()
end
"""
    greeter_lua.write_text(gl)
    patched.append("default/splash/greeter.lua: /var/lib/hexciri/login/monitors")

# 3. etc/pam.d/greetd-greeter: add pam_exec for hexciri-login-monitors
# Keeps unit 179's `auth required pam_permit.so` untouched!
pam_line = "session   optional  pam_exec.so quiet quiet_log type=open_session /usr/share/hexciri/bin/hexciri-login-monitors\n"
pam_file = fork_out / "etc/pam.d/greetd-greeter"
pam_text = pam_file.read_text()
if "hexciri-login-monitors" not in pam_text:
    if not pam_text.endswith("\n"):
        pam_text += "\n"
    pam_file.write_text(pam_text + pam_line)
    patched.append("etc/pam.d/greetd-greeter: hexciri-login-monitors")

if patched:
    print("patched:", ", ".join(patched))
else:
    print("233/block03: already present, skipping")
