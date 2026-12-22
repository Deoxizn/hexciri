import os
import re
import sys

root = sys.argv[1]
changed = []

# 1. Delete dead menu rows, one entry per line in the jsonc.
menu = root + "/default/hexciri/hexciri-menu.jsonc"
with open(menu) as f:
    lines = f.read().splitlines()
bin_dir = root + "/bin"
have_bins = set(os.listdir(bin_dir)) if os.path.isdir(bin_dir) else set()
def _row_key(line):
    m = re.match(r'^\s*"([^"]+)"\s*:', line)
    return m.group(1) if m else None
def _action_tokens(line):
    m = re.search(r'"action"\s*:\s*"((?:[^"\\]|\\.)*)"', line)
    return re.findall(r'hexciri-[a-z0-9-]+', m.group(1)) if m else []
dead = re.compile(
    r'^\s*"(update\.channel(\..*)?|'
    r'update\.omarchy|update\.games|update\.password|'
    r'update\.config\.plymouth|system\.screensaver|'
    r'learn\.herdr-keybindings|setup\.default\.editor\.neovim|'
    r'setup\.security\.sudoless-docker|appearance\.unlock)"\s*:'
)
kept = []
removed = []
kept_keys = set()
# Out of scope even when the action's helper exists: generic helpers
# (install-and-launch, install-app, launch-floating-terminal) make AI
# rows look valid, but Herdr is out (standing decision, 2026-11-24
# correction: AI agents ARE options, Devi just prefers opencode; only
# Herdr stays out). The prefix drop is Herdr only now; the exact drops
# are the Omarchy-specific / Docker / dead rows (windows, preinstalls,
# factory reset is btrfs-only, sudoless-docker needs Docker, docker-dbs
# needs Docker, Emacs is dead upstream). Foot is back as an Install >
# Terminal option only (Kitty stays default); there is no upstream
# remove.terminal.* subtree, Foot removes via Remove > Package.
_drop_prefix = (
    "install.ai.herdr",
    "remove.ai.herdr",
)
_drop_exact = {
    "install.windows", "install.preinstalls",
    "install.development.docker-dbs",
    "install.editor.emacs",
    "remove.windows", "remove.preinstalls", "remove.factory-reset",
    "remove.security.sudoless-docker",
}
for line in lines:
    key = _row_key(line)
    if key is None or not (key == "install" or key == "remove" or key.startswith("install.") or key.startswith("remove.")):
        if key is not None and dead.match(line):
            removed.append(line.strip()[:60])
            continue
        kept.append(line)
        continue
    if key in _drop_exact or key.startswith(_drop_prefix):
        removed.append(line.strip()[:60])
        continue
    toks = _action_tokens(line)
    if toks and any(t not in have_bins for t in toks):
        removed.append(line.strip()[:60])
        continue
    kept.append(line)
    kept_keys.add(key)
# Second pass, repeated until stable: drop header rows whose subtree has no
# kept row left. One pass is not enough, an empty submenu (development /
# javascript / php / elixir) keeps its parent alive for a round even
# though the submenu itself drops in the same round.
while True:
    final = []
    dropped_this_round = False
    for line in kept:
        key = _row_key(line)
        if key is not None and _action_tokens(line) == [] and (key == "install" or key == "remove" or key.startswith("install.") or key.startswith("remove.")):
            prefix = key + "."
            if not any(k.startswith(prefix) for k in kept_keys):
                removed.append(line.strip()[:60])
                dropped_this_round = True
                continue
        final.append(line)
    kept = final
    kept_keys = {_row_key(l) for l in kept if _row_key(l) is not None}
    if not dropped_this_round:
        break
if removed:
    with open(menu, "w") as f:
        f.write("\n".join(kept) + "\n")
    changed.append("menu: removed %d dead rows (full Install/Remove restored 2026-11-24 + AI/Foot correction, dropped only Herdr, windows, preinstalls, docker rows, factory-reset, emacs + update channels, screensaver, unlock, herdr keys, neovim editor, sudoless-docker)" % len(removed))
    for r in removed[:8]:
        print("  menu removed: " + r)
    if len(removed) > 8:
        print("  menu removed: ... and %d more" % (len(removed) - 8))
else:
    print("menu: no dead rows found (already patched?)")

# 1b. Menu lean (2026-11-24, Devi): Hexciri Settings now covers these
# rows, so they leave Super+Alt+Space. The dev-env rows go too: mise is gone
# from Hexciri and nobody needs a menu to pacman -S go. Bar position/background, dock
# position/autohide, window corners/transparency and DNS choices live
# in Settings (Bar / Dock / Appearance / System tabs); the parents go
# too, or they would be empty submenus. Install/Remove/Update/Learn/
# System stay: they are actions, not settings.
_lean = {
    "appearance.top-bar.background", "appearance.top-bar.background.opaque",
    "appearance.top-bar.background.glassy", "appearance.top-bar.background.clear",
    "appearance.top-bar.position", "appearance.top-bar.position.top",
    "appearance.top-bar.position.bottom", "appearance.top-bar.position.left",
    "appearance.top-bar.position.right",
    "appearance.windows.corners", "appearance.windows.corners.theme",
    "appearance.windows.corners.sharp", "appearance.windows.corners.rounded",
    # Window Opacity (opaque/transparent/glassy) stays in the menu: Glassy is
    # the only place to turn it on for a whole session from the keyboard, and
    # it still applies opacity with animations off (unit 116 only gates blur).
    "appearance.dock.autohide", "appearance.dock.always-on",
    "appearance.dock.position", "appearance.dock.position.top",
    "appearance.dock.position.bottom", "appearance.dock.position.left",
    "appearance.dock.position.right",
    "setup.network.dns", "setup.network.dns.dhcp", "setup.network.dns.cloudflare",
    "install.development.clojure", "install.development.dotnet", "install.development.elixir.elixir",
    "install.development.go", "install.development.java", "install.development.javascript.bun",
    "install.development.javascript.deno", "install.development.javascript.node",
    "install.development.php.php", "install.development.python", "install.development.rails",
    "install.development.scala", "install.development.zig",
    "remove.development.clojure", "remove.development.dotnet", "remove.development.elixir.elixir",
    "remove.development.elixir.phoenix", "remove.development.go", "remove.development.java",
    "remove.development.javascript.bun", "remove.development.javascript.deno",
    "remove.development.javascript.node", "remove.development.php.php",
    "remove.development.python", "remove.development.rails", "remove.development.scala",
    "remove.development.zig",
    "install.development.rust", "install.development.ocaml", "install.development.php.laravel",
    "install.development.php.symfony", "install.development.elixir.phoenix",
    "remove.development.rust", "remove.development.ocaml", "remove.development.php.laravel",
    "remove.development.php.symfony", "remove.development.elixir.phoenix",
    "setup.network.dns.google", "setup.network.dns.alidns", "setup.network.dns.custom",
}
with open(menu) as _mf:
    _mlines = _mf.read().splitlines()
_kept2 = []
_lean_removed = 0
for _line in _mlines:
    _k = _row_key(_line)
    if _k is not None and _k in _lean:
        _lean_removed += 1
        continue
    _kept2.append(_line)
# 2026-11-24, Devi: no top-level Settings row in Super+Alt+Space.
# Settings opens via Super+Ctrl+S / launcher only. Any "settings"
# row left in the forked menu (added by the old lean patch) is
# removed here, so the next installer re-run drops it.
_settings_removed = 0
_kept3 = []
for _line in _kept2:
    if _row_key(_line) == "settings" and "hexciri-launch-settings" in _line:
        _settings_removed += 1
        continue
    _kept3.append(_line)
_kept2 = _kept3
if _lean_removed or _settings_removed or any(_row_key(_l) == "settings" for _l in _mlines):
    with open(menu, "w") as _mf:
        _mf.write("\n".join(_kept2) + "\n")
    changed.append("menu lean: removed %d settings rows now in Hexciri Settings, removed top-level Settings row (%d)" % (_lean_removed, _settings_removed))

with open(menu) as f:
    m = f.read()
m_orig = m
# 2. Menu Apps row: absolute hexciri-shell path.
if '"action":"hexciri-shell hexciri.dock apps"' in m:
    m = m.replace('"action":"hexciri-shell hexciri.dock apps"', '"action":"/usr/share/hexciri/bin/hexciri-shell hexciri.dock apps"')
    changed.append("menu apps row: hexciri-shell by absolute path")
elif "/usr/share/hexciri/bin/hexciri-shell hexciri.dock apps" in m:
    print("menu apps row already absolute, skipping")
else:
    print("WARN: menu apps action not found, apps row NOT patched")

if m != m_orig:
    with open(menu, "w") as f:
        f.write(m)

# 2b. Learn menu rework (2026-11-24, Devi: tmux not installed?, no kitty
# link, QS missing). Audit of all 9 upstream Learn rows: keybindings /
# hexciri / hyprland / arch / bash kept (all live); neovim -> zed (neovim
# is trimmed in v2, Zed is the default editor); community dropped (Omarchy
# Discord invite, Hexciri has no Discord); fish + kitty + quickshell added
# (interactive shell, default terminal, the shell itself). Tmux row kept,
# its backing config is copied into the fork above.
with open(menu) as f:
    _llines = f.read().splitlines()
_learn_out = []
_learn_changed = []
for _line in _llines:
    _k = _row_key(_line)
    if _k == "learn.neovim":
        _learn_out.append("  \"learn.zed\": {\"icon\":\"\uf15c\",\"label\":\"Zed\",\"action\":\"hexciri-launch-webapp 'https://zed.dev/docs'\"},")
        _learn_changed.append("learn.neovim -> learn.zed (neovim trimmed in v2)")
        continue
    if _k == "learn.community":
        _learn_changed.append("learn.community dropped (Omarchy Discord invite, Hexciri has none)")
        continue
    _learn_out.append(_line)
    if _k == "learn.bash" and not any('"learn.fish"' in _l for _l in _llines):
        _learn_out.append("  \"learn.fish\": {\"icon\":\"\U000f1183\",\"label\":\"Fish\",\"action\":\"hexciri-launch-webapp 'https://fishshell.com/docs/current/'\"},")
        _learn_out.append("  \"learn.kitty\": {\"icon\":\"\ue795\",\"label\":\"Kitty\",\"action\":\"hexciri-launch-webapp 'https://sw.kovidgoyal.net/kitty/'\"},")
        _learn_out.append("  \"learn.quickshell\": {\"icon\":\"\U000f09d1\",\"label\":\"Quickshell\",\"action\":\"hexciri-launch-webapp 'https://quickshell.org/docs/'\"},")
        _learn_changed.append("learn.fish + learn.kitty + learn.quickshell added")
with open(menu, "w") as f:
    f.write("\n".join(_learn_out) + "\n")
if _learn_changed:
    changed.append("menu learn rework: " + "; ".join(_learn_changed))

# 3. hexciri-shell: default HEXCIRI_PATH instead of failing when unset.
sh = root + "/bin/hexciri-shell"
with open(sh) as f:
    shs = f.read()
sh_orig = shs
_old_fail = '[[ -n ${HEXCIRI_PATH:-} ]] || fail "HEXCIRI_PATH is not set"'
_new_def = '[[ -n ${HEXCIRI_PATH:-} ]] || HEXCIRI_PATH="/usr/share/hexciri"'
if _old_fail in shs:
    shs = shs.replace(_old_fail, _new_def, 1)
    changed.append("hexciri-shell: HEXCIRI_PATH defaults to /usr/share/hexciri when unset")
elif _new_def in shs:
    print("hexciri-shell default already present, skipping")
else:
    print("WARN: hexciri-shell HEXCIRI_PATH check not found, default NOT applied")
if shs != sh_orig:
    with open(sh, "w") as f:
        f.write(shs)

# 4. Bar trigger + shell/menu execArgv call sites: absolute hexciri-shell.
bw = root + "/shell/plugins/menu/BarWidget.qml"
with open(bw) as f:
    b = f.read()
b_orig = b
if 'root.bar.run("hexciri-shell shell toggle hexciri.menu' in b:
    b = b.replace('root.bar.run("hexciri-shell shell toggle hexciri.menu', 'root.bar.run("/usr/share/hexciri/bin/hexciri-shell shell toggle hexciri.menu', 1)
    changed.append("bar trigger: hexciri-shell by absolute path")
elif "/usr/share/hexciri/bin/hexciri-shell shell toggle hexciri.menu" in b:
    print("bar trigger already absolute, skipping")
else:
    print("WARN: bar trigger hexciri-shell call not found, trigger NOT patched")
if b != b_orig:
    with open(bw, "w") as f:
        f.write(b)

sq = root + "/shell/shell.qml"
with open(sq) as f:
    q = f.read()
q_orig = q
if 'Util.execArgv(["hexciri-shell", target, method])' in q:
    q = q.replace('Util.execArgv(["hexciri-shell", target, method])', 'Util.execArgv(["/usr/share/hexciri/bin/hexciri-shell", target, method])', 1)
    changed.append("shell.qml: hexciri-shell execArgv by absolute path")
elif 'Util.execArgv(["/usr/share/hexciri/bin/hexciri-shell", target, method])' in q:
    print("shell.qml execArgv already absolute, skipping")
else:
    print("WARN: shell.qml hexciri-shell execArgv not found, NOT patched")
if q != q_orig:
    with open(sq, "w") as f:
        f.write(q)

mq = root + "/shell/plugins/menu/Menu.qml"
with open(mq) as f:
    mq_s = f.read()
mq_orig = mq_s
if 'Util.execArgv(["hexciri-menu-keybindings", "--dispatch", kbEntry.dispatcher, kbEntry.arg])' in mq_s:
    mq_s = mq_s.replace('Util.execArgv(["hexciri-menu-keybindings", "--dispatch", kbEntry.dispatcher, kbEntry.arg])', 'Util.execArgv(["/usr/share/hexciri/bin/hexciri-menu-keybindings", "--dispatch", kbEntry.dispatcher, kbEntry.arg])', 1)
    changed.append("Menu.qml: hexciri-menu-keybindings execArgv by absolute path")
elif "/usr/share/hexciri/bin/hexciri-menu-keybindings" in mq_s:
    print("Menu.qml execArgv already absolute, skipping")
else:
    print("WARN: Menu.qml hexciri-menu-keybindings execArgv not found, NOT patched")
if mq_s != mq_orig:
    with open(mq, "w") as f:
        f.write(mq_s)

# 5. Editor fallbacks: launch-editor nvim -> nano, default-editor nvim out.
le = root + "/bin/hexciri-launch-editor"
with open(le) as f:
    le_s = f.read()
le_orig = le_s
if '|| editor="nvim"' in le_s:
    le_s = le_s.replace('|| editor="nvim"', '|| editor="nano"', 1)
    changed.append("launch-editor fallback nvim -> nano")
elif '|| editor="nano"' in le_s:
    print("launch-editor fallback already nano, skipping")
else:
    print("WARN: launch-editor nvim fallback not found, NOT patched")
if le_s != le_orig:
    with open(le, "w") as f:
        f.write(le_s)

de = root + "/bin/hexciri-default-editor"
with open(de) as f:
    de_s = f.read()
de_orig = de_s
de_s = re.sub(r'^nvim\) selection="nvim"; editor="nvim"; name="Neovim"; glyph=.*$\n', "", de_s, flags=re.M)
de_s = re.sub(r'^\s*nvim\) hexciri-pkg-add neovim ;;$\n', "", de_s, flags=re.M)
de_s = de_s.replace("<plain|code|cursor|zed|sublime_text|helix|vim|emacs|nvim>", "<plain|code|cursor|zed|sublime_text|helix|vim|emacs>")
if de_s != de_orig:
    with open(de, "w") as f:
        f.write(de_s)
    changed.append("default-editor: nvim choice removed (neovim not installed)")
else:
    print("default-editor: nvim choice already gone, skipping")

# 6. Herdr autostart: default/hypr/autostart.lua unconditionally starts a
#    Herdr server on every boot (systemd-run ... herdr server). Herdr is
#    deliberately out of v2 (bind removed, AI agents out of scope), so the
#    unit fails quietly on every boot. Remove the block, comments and all.
auto = root + "/default/hypr/autostart.lua"
with open(auto) as f:
    a_lines = f.read().splitlines()
a_start = None
for i, l in enumerate(a_lines):
    if "-- Start the herdr server inside the graphical session" in l:
        a_start = i
        break
if a_start is not None:
    a_end = None
    for j in range(a_start, len(a_lines)):
        if a_lines[j] == "  )":
            a_end = j + 1
            break
    if a_end is not None:
        del a_lines[a_start:a_end]
        if a_start < len(a_lines) and a_lines[a_start] == "":
            del a_lines[a_start]
        with open(auto, "w") as f:
            f.write("\n".join(a_lines) + "\n")
        changed.append("autostart: Herdr server block removed (Herdr out of v2 scope)")
    else:
        print("menu audit: herdr autostart block end not found, skipping")
else:
    print("menu audit: herdr autostart block already gone, skipping")

# 6b. Post-boot hooks in app.slice (upstream #22387, 2026-12-11): launching
# through o.launch puts the hook and its children in app.slice, where
# systemd-oomd watches them and swap is allowed, instead of the compositor's
# session.slice unit (MemorySwapMax=0, OOMPolicy=stop), so a hook OOM kill
# cannot end the session.
with open(auto) as f:
    a_s = f.read()
_hook_old = '  hl.exec_cmd("sleep 2 && hexciri-hook post-boot")'
_hook_new = '  hl.exec_cmd("sleep 2 && " .. o.launch("hexciri-hook post-boot"))'
if _hook_new in a_s:
    print("menu audit: post-boot hook already launches in app.slice, skipping")
elif a_s.count(_hook_old) == 1:
    with open(auto, "w") as f:
        f.write(a_s.replace(_hook_old, _hook_new, 1))
    changed.append("autostart: post-boot hooks launch in app.slice (oomd-visible, swap allowed)")
else:
    print("WARN: post-boot hook autostart line not found, app.slice launch NOT applied")

# 6c. Nested Hyprland (upstream #22870, 2026-12-11): a Hyprland started inside
# this session must not start session services or export its WAYLAND_DISPLAY
# and DISPLAY to systemd/D-Bus, where they would replace the parent's and go
# stale when it exits. Hexciri has no tiny.lua at the pinned commit, so the
# Tiny-specific hunk is dropped. helpers.lua is also edited by 117/124/118,
# but this block is inserted after file_exists, away from their anchors.
helpers_path = root + "/default/hypr/helpers.lua"
with open(helpers_path) as f:
    h_s = f.read()

NESTED_LUA = r'''
local function read_file(path)
  local file = io.open(path, "rb")
  if not file then
    return nil
  end
  local content = file:read("*a")
  file:close()
  return content
end

-- Where nested() reads this process's launch environment, status and cgroup.
o.proc = o.proc or "/proc"

local nested

-- The variables this process was started with, from <proc>/self/environ:
-- os.getenv already sees the WAYLAND_DISPLAY Hyprland set for its own socket.
local function launch_environment()
  local environ = read_file(o.proc .. "/self/environ") or ""
  local env = {}
  local start = 1
  while start <= #environ do
    local stop = environ:find("\0", start, true) or (#environ + 1)
    local entry = environ:sub(start, stop - 1)
    local equals = entry:find("=", 1, true)
    if equals then
      env[entry:sub(1, equals - 1)] = entry:sub(equals + 1)
    end
    start = stop + 1
  end
  return env
end

-- This process's pid and its parent's, from <proc>/self/stat. The command name
-- in parentheses may hold spaces or parentheses, so fields count from the last
-- ")".
local function pids()
  local stat = read_file(o.proc .. "/self/stat") or ""
  local pid = stat:match("^(%d+)")
  local ppid = stat:match("^.*%)%s+%S+%s+(%d+)")
  return pid, ppid
end

-- Whether this Hyprland runs inside another compositor rather than as the
-- session's own. A nested instance must not start session services or export
-- its WAYLAND_DISPLAY and DISPLAY to systemd and D-Bus, where they would
-- replace the parent session's and go stale when it exits.
--
-- It is nested when it was started with a WAYLAND_DISPLAY already set, unless
-- it is the session's compositor: the process systemd started for uwsm's
-- wayland-wm@ unit (SYSTEMD_EXEC_PID), or the child of a start-hyprland watchdog
-- that is. Both checks are needed. Every child of the session's compositor
-- shares that unit's cgroup and inherits its SYSTEMD_EXEC_PID, so a Hyprland
-- launched by hl.exec_cmd or a binding is told apart by its pid. A Hyprland
-- started as a service of its own (systemd-run) is that service's main process,
-- so it is told apart by its unit.
function o.nested()
  if nested == nil then
    local env = launch_environment()
    if (env.WAYLAND_DISPLAY or "") == "" then
      nested = false
    else
      local pid, ppid = pids()
      local exec_pid = env.SYSTEMD_EXEC_PID
      local cgroup = read_file(o.proc .. "/self/cgroup") or ""
      local compositor_unit = cgroup:find("/wayland%-wm@[^/\n]*%.service\n") ~= nil
        or cgroup:find("/wayland%-wm@[^/\n]*%.service$") ~= nil
      local main_process = exec_pid ~= nil and pid ~= nil and exec_pid == pid
      local watchdog_child = exec_pid ~= nil and ppid ~= nil and exec_pid == ppid
        and (read_file(o.proc .. "/" .. ppid .. "/comm") or "") == "start-hyprland\n"
      nested = not (compositor_unit and (main_process or watchdog_child))
    end
  end
  return nested
end
'''
_n_old = "  return false\nend\n\n-- Hyprland reaps its own children"
_n_new = "  return false\nend\n" + NESTED_LUA + "\n-- Hyprland reaps its own children"
if "function o.nested()" in h_s:
    print("menu audit: nested Hyprland helper already present, skipping")
elif h_s.count(_n_old) == 1:
    h_s = h_s.replace(_n_old, _n_new, 1)
    changed.append("helpers.lua: nested Hyprland detection")
else:
    print("WARN: helpers.lua file_exists anchor not found, nested detection NOT added")

_e_old = 'function o.exec_on_start(command)\n  hl.on("hyprland.start", function()\n'
_e_new = ('function o.exec_on_start(command)\n'
          '  -- User start-ups belong to the session, not to a nested Hyprland in it.\n'
          '  if o.nested() then\n'
          '    return\n'
          '  end\n'
          '  hl.on("hyprland.start", function()\n')
if _e_new in h_s:
    print("menu audit: exec_on_start nested guard already present, skipping")
elif h_s.count(_e_old) == 1:
    h_s = h_s.replace(_e_old, _e_new, 1)
    changed.append("helpers.lua: user start-ups skip a nested Hyprland")
else:
    print("WARN: exec_on_start anchor not found, nested guard NOT added")
with open(helpers_path, "w") as f:
    f.write(h_s)

hexciri_lua = root + "/default/hypr/hexciri.lua"
with open(hexciri_lua) as f:
    x_s = f.read()
_x_old = ('-- Use Hexciri defaults, but don\'t edit these directly.\n'
          'require("default.hypr.autostart")\n')
_x_new = ('-- Use Hexciri defaults, but don\'t edit these directly. A nested Hyprland\n'
          '-- (one started from inside this session) starts none of the session\'s services.\n'
          'if not o.nested() then\n'
          '  require("default.hypr.autostart")\n'
          'end\n')
if _x_new in x_s:
    print("menu audit: hexciri.lua nested autostart gate already present, skipping")
elif x_s.count(_x_old) == 1:
    with open(hexciri_lua, "w") as f:
        f.write(x_s.replace(_x_old, _x_new, 1))
    changed.append("hexciri.lua: no session autostart in a nested Hyprland")
else:
    print("WARN: hexciri.lua autostart require not found, nested gate NOT added")

# 6. hexciri-font-set: second match block for the system-assigned
# monospace default (2026-11-24, Maple Mono NF). Upstream Omarchy's
# default/fontconfig/conf.avail/50-omarchy.conf assigns monospace to
# JetBrainsMono Nerd Font with mode="assign" before the user fonts.conf
# is read, so the first block's test (family == monospace) never matches
# and fc-match monospace keeps returning JetBrainsMono after font-set
# "succeeds": the menu never shows the chosen font as current. The
# second block matches the family the system assigned monospace to, so
# the chosen font wins either way. A two-string single test was tried
# and rejected: fontconfig warns multiple values in <test> are
# unsupported, and it misfired onto sans-serif. Two blocks, no warning.
fs = root + "/bin/hexciri-font-set"
with open(fs) as f:
    fs_s = f.read()
fs_orig = fs_s
_old_fc = """# fontconfig is the canonical source of truth \u2014 the hexciri shell, Qt apps,
# and anything resolving "monospace" all read from here. This file is loaded
# after the package-owned default, and prepend_first puts the chosen family at
# the head of the list so it wins over the family that default prefers.
fontconfig_file="$HOME/.config/fontconfig/fonts.conf"
mkdir -p "$(dirname "$fontconfig_file")"
cat >"$fontconfig_file" <<XML
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <match target="pattern">
    <test name="family" qual="any">
      <string>monospace</string>
    </test>
    <edit name="family" mode="prepend_first" binding="strong">
      <string>$font_name</string>
    </edit>
  </match>
</fontconfig>
XML"""
_new_fc = """# fontconfig is the canonical source of truth \u2014 the hexciri shell, Qt apps,
# and anything resolving "monospace" all read from here. This file is loaded
# after the package-owned default, and prepend_first puts the chosen family at
# the head of the list so it wins over the family that default prefers.
# Hexciri 2026-11-24 (Maple Mono NF): a second match block is required.
# Upstream Omarchy ships default/fontconfig/conf.avail/50-omarchy.conf,
# whose monospace rule uses mode="assign" to replace the "monospace" alias
# with JetBrainsMono Nerd Font before this file is read, so the first
# block's test (family == monospace) never matches and fc-match monospace
# keeps returning JetBrainsMono even after font-set "succeeds" \u2014 the menu
# never shows the chosen font as current. The second block matches the
# family the system assigned monospace to, so the chosen font wins either
# way. Side effect, accepted: an app that asks for JetBrainsMono Nerd Font
# by name also resolves to the chosen font \u2014 that family IS the system
# monospace default, and font-set's job is to replace it.
fontconfig_file="$HOME/.config/fontconfig/fonts.conf"
mkdir -p "$(dirname "$fontconfig_file")"
cat >"$fontconfig_file" <<XML
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "fonts.dtd">
<fontconfig>
  <!-- Hexciri font-set second match: catches the system-assigned monospace default (see comment above) -->
  <match target="pattern">
    <test name="family" qual="any">
      <string>monospace</string>
    </test>
    <edit name="family" mode="prepend_first" binding="strong">
      <string>$font_name</string>
    </edit>
  </match>
  <match target="pattern">
    <test name="family" qual="any">
      <string>JetBrainsMono Nerd Font</string>
    </test>
    <edit name="family" mode="prepend_first" binding="strong">
      <string>$font_name</string>
    </edit>
  </match>
</fontconfig>
XML"""
if _old_fc in fs_s:
    fs_s = fs_s.replace(_old_fc, _new_fc, 1)
    changed.append("font-set: second fonts.conf match block for JetBrainsMono Nerd Font (system-assigned monospace default, Maple Mono NF fix)")
elif _new_fc in fs_s:
    print("font-set second match block already present, skipping")
else:
    print("WARN: font-set fonts.conf heredoc not found, second match block NOT applied")
if fs_s != fs_orig:
    with open(fs, "w") as f:
        f.write(fs_s)

# 7. Menu row Install > Style > Font > Maple Mono CN (2026-11-24, PR #16025).
# Inserted after the iosevka row, the last upstream font row. Runs after
# the audit's write above, so the audit never drops it; the action token
# hexciri-install-font already exists in the fork bin, so the audit's
# token check and the post-placement invariant check both pass.
_maple_row = "  \"install.style.font.maple\": {\"icon\":\"\ue659\",\"label\":\"Maple Mono CN\",\"disabled\":\"hexciri-font-maple-cn-present\",\"action\":\"hexciri-launch-floating-terminal-with-presentation 'yay -S --needed --noconfirm maplemono-nf-cn && sleep 2 && hexciri-font-set \\\"Maple Mono NF CN\\\"'\"},"
with open(menu) as f:
    _m_lines = f.read().splitlines()
if any('"install.style.font.maple"' in _l for _l in _m_lines):
    print("menu maple row already present, skipping")
else:
    _inserted = False
    _out = []
    for _l in _m_lines:
        _out.append(_l)
        if '"install.style.font.iosevka"' in _l:
            _out.append(_maple_row)
            _inserted = True
    if _inserted:
        with open(menu, "w") as f:
            f.write("\n".join(_out) + "\n")
        changed.append("menu: Install > Style > Font > Maple Mono CN row added (maplemono-nf-cn via yay, pkg-add is pacman-only)")
    else:
        print("WARN: install.style.font.iosevka row not found, maple menu row NOT added")

# 8. hexciri-font-list: list dual-width fonts too (2026-11-24, PR #16025).
# omarchy-font-list asked fontconfig only for spacing=100 (pure monospace).
# Maple Mono NF CN reports spacing=90 (dual: Latin one cell, CJK two), so
# it was silently filtered out even when installed. Ask for both, dedup
# with sort -u. Dual width is still a fixed grid, exactly how a terminal
# draws CJK, and a stock install has no other spacing 90 font.
fl = root + "/bin/hexciri-font-list"
with open(fl) as f:
    fl_s = f.read()
fl_orig = fl_s
_bsn = chr(92) + "n"
_sq = chr(39)
_fl_old = 'fc-list :spacing=100 -f "%{family[0]}' + _bsn + '" | grep -v -i -E ' + _sq + 'emoji|signwriting|hexciri' + _sq + ' | sort -u'
_fl_new = chr(10).join([
    "# Dual-width fonts (spacing 90) are monospace too: their Latin glyphs are one",
    "# cell wide and their CJK glyphs exactly two, which is how a terminal draws CJK.",
    "{",
    '  fc-list :spacing=100 -f "%{family[0]}' + _bsn + '"',
    '  fc-list :spacing=90 -f "%{family[0]}' + _bsn + '"',
    "} | grep -v -i -E 'emoji|signwriting|hexciri' | sort -u",
])
if _fl_old in fl_s:
    fl_s = fl_s.replace(_fl_old, _fl_new, 1)
    changed.append("font-list: also list dual-width (spacing 90) fonts (PR #16025, Maple Mono NF CN)")
elif _fl_new in fl_s:
    print("font-list dual-width query already present, skipping")
else:
    print("WARN: font-list single-spacing line not found, dual-width query NOT applied")
if fl_s != fl_orig:
    with open(fl, "w") as f:
        f.write(fl_s)

# 9. i18n label for the Maple row (PR #16025 adds the same key upstream).
# English falls back to the jsonc label without it; this keeps the catalog
# complete for translators. Inserted after the iosevka entry's close.
_i18n = root + "/default/i18n/en/menu.json"
with open(_i18n) as f:
    _i_lines = f.read().splitlines()
if any('"install.style.font.maple"' in _l for _l in _i_lines):
    print("i18n maple label already present, skipping")
else:
    _idx = next((k for k, _l in enumerate(_i_lines) if '"install.style.font.iosevka"' in _l), None)
    if _idx is None:
        print("WARN: i18n iosevka entry not found, maple label NOT added")
    else:
        _close = next((k for k in range(_idx, len(_i_lines)) if _i_lines[k].strip() == "},"), None)
        if _close is None:
            print("WARN: i18n iosevka close not found, maple label NOT added")
        else:
            _i_lines[_close + 1:_close + 1] = ['  "install.style.font.maple": {', '    "label": "Maple Mono CN"', '  },']
            with open(_i18n, "w") as f:
                f.write(chr(10).join(_i_lines) + chr(10))
            changed.append("i18n: Maple Mono CN label added (PR #16025)")

# 9. The forked menu jsonc must still parse exactly like the shell parses
# it (2026-11-24, Devi: whole Super+Alt+Space menu empty after update).
# MenuModel.js stripJsonc drops full-line // comments and trailing
# commas, then JSON.parse; ONE bad row makes the WHOLE file unparseable,
# readMenuJsonc returns null, and a fresh shell has no previous rows, so
# the menu opens on nothingHere. The cf3bb1a maple row did exactly this:
# its action held bare "Maple Mono NF CN" quotes (Python \" in the row
# literal collapses to a bare quote; JSON needs \"). Grep checks for row
# presence cannot see this. Parse here, in the fork, so a broken menu
# dies before placement, never live.
import json
_menu_raw = open(menu).read()
_menu_stripped = re.sub(r'^\s*//[^\n]*(\n|$)', '', _menu_raw, flags=re.M)
_menu_stripped = re.sub(r',(\s*[}\]])', r'\1', _menu_stripped)
try:
    _menu_parsed = json.loads(_menu_stripped)
except Exception as _e:
    raise SystemExit("menu jsonc does not parse, shell would show an empty menu: %s" % _e)
for _r in ('apps', 'appearance', 'trigger', 'setup', 'install', 'remove', 'update', 'learn', 'system'):
    if _r not in _menu_parsed:
        raise SystemExit("menu jsonc missing root entry %s, shell would show an empty menu" % _r)
if 'hexciri-font-set "Maple Mono NF CN"' not in _menu_parsed.get('install.style.font.maple', {}).get('action', ''):
    raise SystemExit("menu maple row action lost its quoted font name")
changed.append("menu jsonc parses (%d entries, 9 root entries)" % len(_menu_parsed))

for c in changed:
    print("menu audit: " + c)
if not changed:
    print("menu audit: no changes needed")

# 5. Share menu: validate paths before launching LocalSend (upstream
# #19492). A missing path is named in a notification and nothing launches;
# relative paths become absolute while symlink names are kept.
share = root + "/bin/hexciri-menu-share"
with open(share) as f:
    _share = f.read()
_share_old = '''elif (($# > 0)); then
  FILE_ARRAY=("$@")
'''
_share_new = '''elif (($# > 0)); then
  FILE_ARRAY=()
  for path in "$@"; do
    if [[ ! -e $path ]]; then
      message=$(hexciri-i18n share.pathMissing "$path")
      echo "$message" >&2
      hexciri-notification-send -g "" -u critical "$(hexciri-i18n share.couldNot)" "$message"
      exit 1
    fi
    # Keep symlink names while making paths absolute for the user service.
    if [[ $path != /* ]]; then
      path=$PWD/$path
    fi
    FILE_ARRAY+=("$path")
  done
'''
if _share_old in _share:
    with open(share, "w") as f:
        f.write(_share.replace(_share_old, _share_new, 1))
    changed.append("menu-share validates paths before LocalSend")

catalog = root + "/default/i18n/en/cli.json"
with open(catalog) as f:
    _catalog = f.read()
if "share.pathMissing" not in _catalog:
    _anchor = '  "share.folderTitle": "Share folder",\n'
    if _anchor in _catalog:
        with open(catalog, "w") as f:
            f.write(_catalog.replace(_anchor, _anchor + '  "share.pathMissing": "Path does not exist: %1",\n', 1))
        changed.append("cli.json share.pathMissing")

# 6. Pinta is no longer shipped (upstream #23644): drop it from the media tip.
with open(catalog) as f:
    _catalog2 = f.read()
_tip_old = '"ownerSetup.tip.media": "Edit images with Pinta, trim videos with Omacut, docs with LibreOffice",'
_tip_new = '"ownerSetup.tip.media": "Edit images, trim videos with Omacut, docs with LibreOffice",'
if _tip_old in _catalog2:
    with open(catalog, "w") as f:
        f.write(_catalog2.replace(_tip_old, _tip_new, 1))
    changed.append("cli.json media tip without Pinta")

# 7. Launcher guards (upstream #20950): install/remove rows only act on a real
#    app, and a failed picker exits instead of launching something else.
_LAUNCH = [
    ("bin/hexciri-tui-install",
     '\nset -e\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy tui install --help\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n'),
    ("bin/hexciri-tui-remove",
     '\nset -e\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy tui remove --help\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n'),
    ("bin/hexciri-tui-remove-all",
     '\nset -e\n\nAPP_DIR="${1:-$HOME/.local/share/applications}"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy tui remove all --help\n\nAPP_DIR="${1:-$HOME/.local/share/applications}"\n'),
    ("bin/hexciri-webapp-install",
     '\nset -e\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy webapp install --help\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n'),
    ("bin/hexciri-webapp-remove",
     '\nset -e\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy webapp remove --help\n\nICON_DIR="$HOME/.local/share/icons/hicolor/256x256/apps"\n'),
    ("bin/hexciri-webapp-remove-all",
     '\nset -e\n\nAPP_DIR="${1:-$HOME/.local/share/applications}"\n',
     '\nset -e\n\n[[ ${1:-} == -h || ${1:-} == --help ]] && exec omarchy webapp remove all --help\n\nAPP_DIR="${1:-$HOME/.local/share/applications}"\n'),
]
for _path, _old, _new in _LAUNCH:
    _fp = root + "/" + _path
    with open(_fp) as _f:
        _s = _f.read()
    if _old not in _s and _new in _s:
        continue
    if _s.count(_old) != 1:
        raise SystemExit("menu audit: launcher anchor not once in " + _fp)
    with open(_fp, "w") as _f:
        _f.write(_s.replace(_old, _new, 1))
    changed.append("launcher guard: " + _path)

# 8. Menu dimensions must be positive integers (upstream #20843): a bad
#    --width/--maxheight would otherwise summon the menu shell at a nonsense
#    size.
_DIMENSIONS = [
    ("bin/hexciri-menu-input", '      menu_width="$1"\n',
     '      if [[ ! $1 =~ ^[1-9][0-9]*$ ]]; then\n'
     '        echo "hexciri-menu-input: --width requires a positive integer" >&2\n'
     '        exit 1\n'
     '      fi\n'
     '      menu_width="$1"\n'),
    ("bin/hexciri-menu-select", '          menu_width="$1"\n',
     '          if [[ ! $1 =~ ^[1-9][0-9]*$ ]]; then\n'
     '            echo "hexciri-menu-select: --width requires a positive integer" >&2\n'
     '            exit 1\n'
     '          fi\n'
     '          menu_width="$1"\n'),
    ("bin/hexciri-menu-select", '          menu_maxheight="$1"\n',
     '          if [[ ! $1 =~ ^[1-9][0-9]*$ ]]; then\n'
     '            echo "hexciri-menu-select: $arg requires a positive integer" >&2\n'
     '            exit 1\n'
     '          fi\n'
     '          menu_maxheight="$1"\n'),
]
for _path, _old, _new in _DIMENSIONS:
    _fp = root + "/" + _path
    with open(_fp) as _f:
        _s = _f.read()
    if _old not in _s and _new in _s:
        continue
    if _s.count(_old) != 1:
        raise SystemExit("menu audit: dimension anchor not once in " + _fp)
    with open(_fp, "w") as _f:
        _f.write(_s.replace(_old, _new, 1))
    changed.append("menu dimension guard: " + _path)

# 9. Launcher guards (upstream #24008): a dot name would create a hidden
#    launcher, and a symlink at the target may point at a launcher Hexciri does
#    not own. The empty-name guards already existed in the fork.
_LAUNCHERS = [
    ("bin/hexciri-webapp-install",
     'DESKTOP_FILE="$DESKTOP_DIR/$APP_NAME.desktop"\n'
     'mkdir -p "$DESKTOP_DIR"\n',
     'DESKTOP_FILE="$DESKTOP_DIR/$APP_NAME.desktop"\n'
     'mkdir -p "$DESKTOP_DIR"\n'
     '# A dot name makes a hidden launcher the app grid cannot show.\n'
     'case $APP_NAME in\n'
     '  .*) echo "App name cannot start with a dot: $APP_NAME" >&2; exit 1 ;;\n'
     'esac\n'
     '# A symlink here may point at a launcher Hexciri does not own.\n'
     'if [[ -L $DESKTOP_FILE ]]; then\n'
     '  echo "Error: Refusing to overwrite a symlink: $DESKTOP_FILE" >&2\n'
     '  exit 1\n'
     'fi\n'),
    ("bin/hexciri-tui-install",
     'DESKTOP_FILE="$HOME/.local/share/applications/$APP_NAME.desktop"\n',
     'DESKTOP_FILE="$HOME/.local/share/applications/$APP_NAME.desktop"\n'
     '# A symlink here may point at a launcher Hexciri does not own.\n'
     'if [[ -L $DESKTOP_FILE ]]; then\n'
     '  echo "Error: Refusing to overwrite a symlink: $DESKTOP_FILE" >&2\n'
     '  exit 1\n'
     'fi\n'),
]
for _path, _old, _new in _LAUNCHERS:
    _fp = root + "/" + _path
    with open(_fp) as _f:
        _s = _f.read()
    if _old not in _s and _new in _s:
        continue
    if _s.count(_old) != 1:
        raise SystemExit("menu audit: launcher anchor not once in " + _fp)
    with open(_fp, "w") as _f:
        _f.write(_s.replace(_old, _new, 1))
    changed.append("launcher symlink guard: " + _path)

# 10. Pointer speed (upstream #23653): the toggle loads the saved sensitivity.
_POINTER = [
    ('default/hypr/toggles.lua',
     '-- chosen in the display panel win over a rule written there.\nrequire("default.hypr.monitor-settings")\n',
     '-- chosen in the display panel win over a rule written there.\nrequire("default.hypr.monitor-settings")\n\n-- After hypr/input.lua, so a pointer speed picked in the menu wins over the\n-- file.\nrequire("default.hypr.pointer-speed")\n'),
    ('default/i18n/en/menu.json',
     '  "setup.input": {\n    "label": "Input"\n  },\n  "setup.region": {\n',
     '  "setup.input": {\n    "label": "Input"\n  },\n  "setup.pointer-speed": {\n    "label": "Pointer Speed"\n  },\n  "setup.pointer-speed.slowest": {\n    "label": "Slowest"\n  },\n  "setup.pointer-speed.slow": {\n    "label": "Slow"\n  },\n  "setup.pointer-speed.normal": {\n    "label": "Normal"\n  },\n  "setup.pointer-speed.fast": {\n    "label": "Fast"\n  },\n  "setup.pointer-speed.fastest": {\n    "label": "Fastest"\n  },\n  "setup.region": {\n'),
]
for _path, _old, _new in _POINTER:
    _fp = root + "/" + _path
    with open(_fp) as _f:
        _s = _f.read()
    if _old not in _s and _new in _s:
        continue
    if _s.count(_old) != 1:
        raise SystemExit("menu audit: pointer anchor not once in " + _fp)
    with open(_fp, "w") as _f:
        _f.write(_s.replace(_old, _new, 1))
    changed.append("pointer speed: " + _path)

# 11. Pointer speed rows from the menu (upstream #23653).
_POINTER_ROWS = [
    ('default/hexciri/hexciri-menu.jsonc',
     '  "setup.keyboard.input-methods": {"icon":"\uf11c","label":"Input Methods","action":"hexciri-setup-input"},\n  "setup.input": {"icon":"\uefba","label":"Input","when":"[[ -f ~/.config/hypr/input.lua ]]","action":"hexciri-launch-editor \\"$HOME/.config/hypr/input.lua\\""},\n  "setup.region": {"icon":"\U000f01e7","label":"Region"},\n  "setup.region.language": {"icon":"\uf1ab","label":"Language","provider":"languages"},\n',
     '  "setup.keyboard.input-methods": {"icon":"\uf11c","label":"Input Methods","action":"hexciri-setup-input"},\n  "setup.input": {"icon":"\uefba","label":"Input","when":"[[ -f ~/.config/hypr/input.lua ]]","action":"hexciri-launch-editor \\"$HOME/.config/hypr/input.lua\\""},\n  "setup.pointer-speed": {"icon":"\U000f037d","label":"Pointer Speed"},\n  "setup.pointer-speed.slowest": {"icon":"\U000f037d","label":"Slowest","checked":"[[ $(hexciri-hyprland-pointer-speed) == \\"slowest\\" ]]","action":"hexciri-hyprland-pointer-speed slowest"},\n  "setup.pointer-speed.slow": {"icon":"\U000f037d","label":"Slow","checked":"[[ $(hexciri-hyprland-pointer-speed) == \\"slow\\" ]]","action":"hexciri-hyprland-pointer-speed slow"},\n  "setup.pointer-speed.normal": {"icon":"\U000f037d","label":"Normal","checked":"[[ $(hexciri-hyprland-pointer-speed) == \\"normal\\" ]]","action":"hexciri-hyprland-pointer-speed normal"},\n  "setup.pointer-speed.fast": {"icon":"\U000f037d","label":"Fast","checked":"[[ $(hexciri-hyprland-pointer-speed) == \\"fast\\" ]]","action":"hexciri-hyprland-pointer-speed fast"},\n  "setup.pointer-speed.fastest": {"icon":"\U000f037d","label":"Fastest","checked":"[[ $(hexciri-hyprland-pointer-speed) == \\"fastest\\" ]]","action":"hexciri-hyprland-pointer-speed fastest"},\n  "setup.region": {"icon":"\U000f01e7","label":"Region"},\n  "setup.region.language": {"icon":"\uf1ab","label":"Language","provider":"languages"},\n'),
    ('default/i18n/en/cli.json',
     '  "ownerSetup.tipLine": "Tip: %1",\n  "perplexity.deleteData": "Also delete your Perplexity data (%1: logins, settings, secret vault and device identity)?",\n  "plugin.barSection": "Place %1 in which bar section?",\n  "plugin.cloneTitle": "Clone plugin",\n',
     '  "ownerSetup.tipLine": "Tip: %1",\n  "perplexity.deleteData": "Also delete your Perplexity data (%1: logins, settings, secret vault and device identity)?",\n  "pointerSpeed.fast": "Pointer speed: fast",\n  "pointerSpeed.fastest": "Pointer speed: fastest",\n  "pointerSpeed.normal": "Pointer speed: normal",\n  "pointerSpeed.slow": "Pointer speed: slow",\n  "pointerSpeed.slowest": "Pointer speed: slowest",\n  "plugin.barSection": "Place %1 in which bar section?",\n  "plugin.cloneTitle": "Clone plugin",\n'),
]
for _path, _old, _new in _POINTER_ROWS:
    _fp = root + "/" + _path
    with open(_fp) as _f:
        _s = _f.read()
    if _old not in _s and _new in _s:
        continue
    if _s.count(_old) != 1:
        raise SystemExit("menu audit: pointer anchor not once in " + _fp)
    with open(_fp, "w") as _f:
        _f.write(_s.replace(_old, _new, 1))
    changed.append("pointer speed row: " + _path)
