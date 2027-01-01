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


# Caps Lock + Shift+Caps Lock compose only when /etc/xkb actually defines the
# custom option; stock XKB emits [XKB-595] and ignores it on every boot/reload.
edit("default/hypr/input.lua",
     """-- Caps Lock is Caps Lock, and Shift + Caps Lock is the compose key. Stock XKB
-- has no such option, so Hexciri defines it in /etc/xkb.
local kb_options = "omarchy:shift_caps_compose"
""",
     """-- Caps Lock is Caps Lock, and Shift + Caps Lock is the compose key when
-- /etc/xkb/rules/evdev actually defines omarchy:shift_caps_compose. Stock XKB
-- has no such option and otherwise logs [XKB-595] on every boot/reload.
local kb_options = ""
do
  local evdev = io.open("/etc/xkb/rules/evdev", "r")
  if evdev then
    local rules = evdev:read("a") or ""
    evdev:close()
    if rules:find("omarchy:shift_caps_compose", 1, true) then
      kb_options = "omarchy:shift_caps_compose"
    end
  end
end
""",
     "input: only set omarchy:shift_caps_compose when /etc/xkb defines it")

# Upstream #23294: grp:alts_toggle turns Right Alt into Alt_R, so AltGr
# symbols (/ and ? on br) stop working once a non-Latin layout joins.
edit("default/hypr/input.lua",
     """  -- Reach the original layout with Left Alt + Right Alt.
  kb_options = kb_options .. ",grp:alts_toggle"
""",
     """  -- Reach the original layout with Left Alt + Right Alt. grp:alt_altgr_toggle
  -- keeps Right Alt as AltGr, which grp:alts_toggle would turn into Alt_R.
  kb_options = (kb_options ~= "" and (kb_options .. ",") or "") .. "grp:alt_altgr_toggle"
""",
     "input: keep Right Alt as AltGr for the non-Latin toggle")

edit("default/hypr/input.lua",
     """if not kb_options:find("grp:alts_toggle", 1, true) then
""",
     """if not kb_options:find("grp:", 1, true) then
""",
     "input: do not add a second group switch")

edit("default/hypr/input.lua",
     """      kb_options = kb_options .. ",grp:alts_toggle"
      break
""",
     """      kb_options = (kb_options ~= "" and (kb_options .. ",") or "") .. "grp:alt_altgr_toggle"
      break
""",
     "input: keep Right Alt as AltGr on a saved multi-layout")

# The layout switch can set the AltGr keysym even on plain US, so bind it when
# the toggle is in the options, not only when the leading layout is AltGr.
edit("default/hypr/bindings/dictation.lua",
     """  -- Where Right Alt types characters as AltGr, it records only once held alone
  -- past the repeat delay, which any other key cancels. Hyprland resolves binds
  -- against the first layout, so Right Alt is ISO_Level3_Shift when an AltGr
  -- layout leads and Alt_R when one sits behind US. The press half doesn't
  -- consume the key, or AltGr + 2 would be a partial match that swallows the 2.
  if require("default.hypr.keyboard").altgr() then
    hold.long_press, hold.non_consuming = true, true
    table.insert(keys, "ISO_Level3_Shift")
  end
""",
     """  -- Where Right Alt types characters as AltGr, it records only once held alone
  -- past the repeat delay, without consuming AltGr chords.
  local altgr = require("default.hypr.keyboard").altgr()
  if altgr then
    hold.long_press, hold.non_consuming = true, true
  end

  -- The layout switch can set the AltGr keysym even on plain US.
  local kb_options = hl.get_config("input.kb_options") or ""
  if altgr or kb_options:find("grp:alt_altgr_toggle", 1, true) then
    table.insert(keys, "ISO_Level3_Shift")
  end
""",
     "dictation: bind AltGr when the layout switch sets it")

# input.lua must run before the dictation bindings that read its options.
edit("default/hypr/hexciri.lua",
     """require("default.hypr.monitor-workspaces")
if _G.omarchy_default_bindings ~= false then
""",
     """require("default.hypr.monitor-workspaces")
-- Before bindings: dictation reads input.kb_options.
require("default.hypr.input")
if _G.omarchy_default_bindings ~= false then
""",
     "hexciri.lua: input before bindings")

edit("default/hypr/hexciri.lua",
     """require("default.hypr.qconsole")
require("default.hypr.input")
""",
     """require("default.hypr.qconsole")
""",
     "hexciri.lua: drop the late input require")

print("AltGr layout switch: %d edits applied" % changed)
