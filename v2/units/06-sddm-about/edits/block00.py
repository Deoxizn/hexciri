import os
import re
import sys

root = sys.argv[1]
changed = []

# 2. hexciri-launch-about: replace wholesale with a floating fastfetch
#    (2026-11-24). The old script measured the logo with wc/awk, remembered
#    the size in about.fit, and kept breaking (multibyte width, stale fit,
#    blank logo). About is now just a floating Kitty running fastfetch with
#    the Hexciri config at /etc/fastfetch/config.jsonc; the Hyprland rule
#    in default/hypr/apps/system.lua floats org.hexciri.about (1280x800 start, fitted at launch).
#    Also fix that rule's stale comment, which still describes the fit.
# 2. hexciri-launch-about: two-mode script (2026-11-24, fixed same day).
#    The old script measured the logo with wc/awk, remembered the size in
#    about.fit, and kept breaking (multibyte width, stale fit, blank logo).
#    The 2b92c50 replacement passed `bash -c 'export ...; fastfetch; read'`
#    through hexciri-launch-or-focus-tui, whose unquoted $@ + eval in
#    hexciri-launch-or-focus split the -c string, so bash -c got only
#    `export` and the window opened and closed at once. Now the outer call
#    passes only single-word args (hexciri-launch-about --render), which
#    survive that chain intact, and --render runs inside the terminal:
#    fastfetch with the Hexciri config at /etc/fastfetch/config.jsonc,
#    then read blocks until any key. The Hyprland rule in
#    default/hypr/apps/system.lua floats org.hexciri.about (1280x800 start, fitted at launch).
#    Also fix that rule's stale comment, which still describes the fit.
la = root + "/bin/hexciri-launch-about"
_about_lines = [
    "#!/bin/bash",
    "# hexciri-launch-about (2026-11-24): System > About is a floating fastfetch,",
    "# fitted to the rendered content at launch. No about.txt, no fit file.",
    "# Menu row system.about calls this script; it opens a floating terminal",
    "# running fastfetch with the Hexciri config at /etc/fastfetch/config.jsonc.",
    "# Window size starts from the Hyprland rule for org.hexciri.about (1280x800);",
    "# --render measures the real content and resizes the window to hug it",
    "# before painting, so it fits on any font size / DPI instead of wrapping",
    "# at a fixed 920x480 (module lines wrapped to the left margin).",
    "# --render runs INSIDE the terminal. Never pass a bash -c '...' string",
    "# through launch-or-focus-tui: unquoted $@ + eval splits it, bash -c",
    "# gets only `export` and exits, so About opens and closes at once.",
    "_about_cfg=\"/etc/fastfetch/config.jsonc\"",
    "_about_config() { if [ -f \"$_about_cfg\" ]; then fastfetch --config \"$_about_cfg\" \"$@\"; else fastfetch \"$@\"; fi; }",
    "_about_strip() { sed 's/\\x1b\\[[0-9;?]*[a-zA-Z]//g'; }",
    "_about_settle() {",
    "  local current previous=\"\" held=0",
    "  for _ in {1..20}; do",
    "    current=$(stty size 2>/dev/null || echo \"\")",
    "    if [[ $current == \"$previous\" && -n $current ]]; then (( ++held >= 3 )) && return 0; else held=0; previous=$current; fi",
    "    sleep 0.05",
    "  done",
    "  return 0",
    "}",
    "_about_fit() {",
    "  local modules module_w module_r logo_w logo_h logo_src target_c target_r",
    "  modules=$(_about_config --logo none 2>/dev/null | _about_strip; printf X); modules=${modules%X}",
    "  module_w=$(printf '%s' \"$modules\" | LC_ALL=C.UTF-8 wc -L 2>/dev/null || echo 60)",
    "  module_r=$(printf '%s' \"$modules\" | wc -l 2>/dev/null || echo 36)",
    "  logo_w=65; logo_h=35",
    "  logo_src=$(grep -m1 -o '\"source\": *\"[^\"]*\"' \"$_about_cfg\" 2>/dev/null | sed 's/\"source\": *\"//; s/\"$//')",
    "  if [[ $logo_src == *.txt ]]; then",
    "    logo_src=${logo_src/#~/$HOME}",
    "    if [ -f \"$logo_src\" ]; then logo_w=$(LC_ALL=C.UTF-8 wc -L <\"$logo_src\" 2>/dev/null || echo 54); logo_h=$(wc -l <\"$logo_src\" 2>/dev/null || echo 26); fi",
    "  else",
    "    logo_w=$(grep -m1 -o '\"width\": *[0-9]*' \"$_about_cfg\" 2>/dev/null | grep -o '[0-9]*' || echo 65)",
    "    logo_h=$(grep -m1 -o '\"height\": *[0-9]*' \"$_about_cfg\" 2>/dev/null | grep -o '[0-9]*' || echo 35)",
    "  fi",
    "  target_c=$(( logo_w + 6 + module_w + 4 ))",
    "  target_r=$(( module_r > logo_h + 3 ? module_r : logo_h + 3 ))",
    "  target_r=$(( target_r + 2 ))",
    "  local rows cols address width height nudges=0 shift_w shift_h target_w target_h mon_w mon_h",
    "  _about_settle",
    "  while :; do",
    "    read -r rows cols <<<\"$(stty size 2>/dev/null || echo \"0 0\")\"",
    "    read -r address width height <<<\"$(hyprctl clients -j 2>/dev/null | jq -r '.[] | select(.class == \"org.hexciri.about\") | \"\\(.address) \\(.size[0]) \\(.size[1])\"' 2>/dev/null || echo \"\")\"",
    "    [[ -n ${address:-} && $cols -gt 0 && $rows -gt 0 && $width -gt 0 && $height -gt 0 ]] || return 0",
    "    if (( cols >= target_c && cols <= target_c + 1 && rows >= target_r && rows <= target_r + 1 )); then return 0; fi",
    "    (( ++nudges <= 2 )) || return 0",
    "    shift_w=$(( (target_c - cols) * width ))",
    "    shift_h=$(( (target_r - rows) * height ))",
    "    target_w=$(( width + (shift_w >= 0 ? (shift_w + cols - 1) / cols : shift_w / cols) ))",
    "    target_h=$(( height + (shift_h >= 0 ? (shift_h + rows - 1) / rows : shift_h / rows) ))",
    "    read -r mon_w mon_h <<<\"$(hyprctl monitors -j 2>/dev/null | jq -r '.[] | select(.focused) | \"\\(.width) \\(.height)\"' 2>/dev/null || echo \"\")\"",
    "    if [[ -n ${mon_w:-} && $mon_w -gt 0 ]]; then (( target_w > mon_w * 95 / 100 )) && target_w=$(( mon_w * 95 / 100 )); (( target_h > mon_h * 95 / 100 )) && target_h=$(( mon_h * 95 / 100 )); fi",
    "    hyprctl dispatch resizewindowpixel \"exact $target_w $target_h,address:$address\" >/dev/null 2>&1 || return 0",
    "    hyprctl dispatch centerwindow >/dev/null 2>&1 || true",
    "    _about_settle",
    "  done",
    "}",
    "if [[ ${1:-} == \"--render\" ]]; then",
    "  export LC_ALL=C.UTF-8 LANG=C.UTF-8",
    "  _about_fit",
    "  clear",
    "  _about_config",
    "  echo",
    "  read -n1 -s -r -p \"Press any key to close...\" || true",
    "  exit 0",
    "fi",
    "exec hexciri-launch-or-focus-tui --app-id=org.hexciri.about hexciri-launch-about --render",
]
with open(la, "w") as f:
    f.write("\n".join(_about_lines) + "\n")
os.chmod(la, 0o755)
changed.append("launch-about: two-mode script, --render runs fastfetch + read inside the terminal (bash -c quoting trap fixed)")
sl = root + "/default/hypr/apps/system.lua"
with open(sl) as f:
    _sl = f.read()
_sl_orig = _sl
_sl = _sl.replace("size = { 920, 480 }", "size = { 1280, 800 }", 1)
_sl = _sl.replace("-- The About fastfetch layout needs more columns than the standard float provides.\n-- This size only covers the first launch: hexciri-launch-about measures the\n-- rendered content, remembers the size that hugs it, and applies that as its own\n-- rule before every later launch.", "-- About is a floating fastfetch (hexciri-launch-about): this fixed\n-- 1280x800 starting float; --render fits it to the content at launch.")
if _sl != _sl_orig:
    with open(sl, "w") as f:
        f.write(_sl)
    changed.append("system.lua: About float comment updated (no fit measurement)")
else:
    print("WARN: system.lua About comment not found, comment NOT updated")

# 4. hexciri-install-editor-zed: `omazed` is an Omarchy-repo package that does
#    not exist on Arch, so `pkg-add zed omazed` fails and the Zed row is dead.
#    Install plain zed; theming Zed is out of v2 scope.
zed = root + "/bin/hexciri-install-editor-zed"
if os.path.isfile(zed):
    with open(zed) as f:
        z = f.read()
    z_orig = z
    z = z.replace("hexciri-pkg-add zed omazed", "hexciri-pkg-add zed")
    z = z.replace("omazed setup", "# omazed is Omarchy-repo-only, not installed: skip Zed theme setup")
    if z != z_orig:
        with open(zed, "w") as f:
            f.write(z)
        changed.append("install-editor-zed: dropped omazed (Omarchy-repo-only)")
    else:
        print("install-editor-zed: omazed already gone, skipping")
else:
    print("WARN: hexciri-install-editor-zed not in fork, Zed row will drop")

# 5. lifecycle-dispatch is a no-op on x86 (upstream docs/lifecycle-dispatch.md):
#    only Apple Silicon registers a platform package. The fork never copies
#    it, so the bare calls in install-browser / install-gaming-steam /
#    remove-gaming-steam die under set -e. Guard them.
for _lf in ("hexciri-install-browser", "hexciri-install-gaming-steam", "hexciri-remove-gaming-steam"):
    _lp = root + "/bin/" + _lf
    if os.path.isfile(_lp):
        with open(_lp) as f:
            _lt = f.read()
        _lt_orig = _lt
        _lt = re.sub(r'(?<!command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && )hexciri-lifecycle-dispatch (post-install|pre-remove) (\S+)', r'command -v hexciri-lifecycle-dispatch >/dev/null 2>&1 && hexciri-lifecycle-dispatch \1 \2 || true', _lt)
        if _lt != _lt_orig:
            with open(_lp, "w") as f:
                f.write(_lt)
            changed.append(_lf + ": lifecycle-dispatch calls guarded (no-op on x86)")
        elif "command -v hexciri-lifecycle-dispatch" in _lt:
            print(_lf + ": lifecycle-dispatch calls already guarded, skipping")
        else:
            print(_lf + ": no lifecycle-dispatch calls found, skipping")

# 7. Tailscale service unit (2026-11-24, full Install/Remove restore):
#    the fork rename turns the unit's ExecStart into
#    /usr/bin/hexciri-tailscale-receive, which does not exist (bins live
#    in /usr/share/hexciri/bin), and nothing installs the unit to
#    ~/.config/systemd/user, so install-service-tailscale's enable would
#    fail and the Taildrop receiver would never run. Fix the ExecStart
#    (ConditionEnvironment was already renamed OMARCHY_PATH ->
#    HEXCIRI_PATH by the rename pass), and make the install bin place
#    the unit + daemon-reload before enabling it, and the remove bin
#    drop the unit file after disabling it. The tailscale bar plugin
#    (hexciri.tailscale) is already in the forked shell, so the
#    plugin-enable/disable calls in both bins work as renamed.
_unit = root + "/default/systemd/user/hexciri-tailscale-receive.service"
if os.path.isfile(_unit):
    with open(_unit) as f:
        _u = f.read()
    _u_orig = _u
    _u = _u.replace("ExecStart=/usr/bin/hexciri-tailscale-receive", "ExecStart=/usr/share/hexciri/bin/hexciri-tailscale-receive", 1)
    if _u != _u_orig:
        with open(_unit, "w") as f:
            f.write(_u)
        changed.append("tailscale unit: ExecStart points at /usr/share/hexciri/bin (rename left /usr/bin, which does not exist)")
    else:
        print("tailscale unit ExecStart already fixed, skipping")
else:
    print("WARN: tailscale unit not in fork, install-service-tailscale enable will fail")
_its = root + "/bin/hexciri-install-service-tailscale"
if os.path.isfile(_its):
    with open(_its) as f:
        _t = f.read()
    _t_orig = _t
    _old_enable = "systemctl --user enable --now hexciri-tailscale-receive.service"
    _new_enable = ("mkdir -p ~/.config/systemd/user\n"
        "cp -f \"${HEXCIRI_PATH:-/usr/share/hexciri}/default/systemd/user/hexciri-tailscale-receive.service\" ~/.config/systemd/user/ 2>/dev/null || true\n"
        "systemctl --user daemon-reload 2>/dev/null || true\n" + _old_enable)
    if _old_enable in _t and "default/systemd/user/hexciri-tailscale-receive.service" not in _t:
        _t = _t.replace(_old_enable, _new_enable, 1)
        changed.append("install-service-tailscale: installs the Taildrop unit + daemon-reload before enabling it")
    elif "default/systemd/user/hexciri-tailscale-receive.service" in _t:
        print("install-service-tailscale unit install already present, skipping")
    else:
        print("WARN: install-service-tailscale enable line not found, unit install NOT added")
    if _t != _t_orig:
        with open(_its, "w") as f:
            f.write(_t)
else:
    print("WARN: hexciri-install-service-tailscale not in fork, Tailscale row will drop")
_rts = root + "/bin/hexciri-remove-service-tailscale"
if os.path.isfile(_rts):
    with open(_rts) as f:
        _t = f.read()
    _t_orig = _t
    _old_disable = "systemctl --user disable --now hexciri-tailscale-receive.service 2>/dev/null || true"
    _new_disable = (_old_disable + "\nrm -f ~/.config/systemd/user/hexciri-tailscale-receive.service 2>/dev/null || true\nsystemctl --user daemon-reload 2>/dev/null || true")
    if _old_disable in _t and "rm -f ~/.config/systemd/user/hexciri-tailscale-receive.service" not in _t:
        _t = _t.replace(_old_disable, _new_disable, 1)
        changed.append("remove-service-tailscale: removes the Taildrop unit file after disabling it")
    elif "rm -f ~/.config/systemd/user/hexciri-tailscale-receive.service" in _t:
        print("remove-service-tailscale unit removal already present, skipping")
    else:
        print("WARN: remove-service-tailscale disable line not found, unit removal NOT added")
    if _t != _t_orig:
        with open(_rts, "w") as f:
            f.write(_t)
else:
    print("WARN: hexciri-remove-service-tailscale not in fork, Tailscale remove row will drop")

for c in changed:
    print("  fork patch: " + c)
