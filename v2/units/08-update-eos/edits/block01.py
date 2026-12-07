import sys
fork = sys.argv[1]
def read(p):
    with open(p) as f:
        return f.read()
def write(p, t):
    with open(p, "w") as f:
        f.write(t)
SQ = chr(39)
# show-done: two printf lines, green and red.
_p = fork + "/bin/hexciri-show-done"
_t = read(_p)
_old_g = "  printf " + SQ + "\\n$(hexciri-theme-ansi green)\u25cf \\033[0m%s" + SQ + ' "$(hexciri-i18n done.success)" >/dev/tty'
_new_g = '  _show_done_color="$(hexciri-theme-ansi green)"\n  printf ' + SQ + "\\n%s\u25cf \\033[0m%s" + SQ + ' "$_show_done_color" "$(hexciri-i18n done.success)" >/dev/tty'
assert _new_g in _t or _old_g in _t, "show-done green line not found: " + repr(_t[-600:])
_t = _t.replace(_old_g, _new_g, 1)
_old_r = "  printf " + SQ + "\\n$(hexciri-theme-ansi red)\u25cf \\033[0m%s" + SQ + ' "$(hexciri-i18n done.failed "$code")" >/dev/tty'
_new_r = '  _show_done_color="$(hexciri-theme-ansi red)"\n  printf ' + SQ + "\\n%s\u25cf \\033[0m%s" + SQ + ' "$_show_done_color" "$(hexciri-i18n done.failed "$code")" >/dev/tty'
assert _new_r in _t or _old_r in _t, "show-done red line not found"
_t = _t.replace(_old_r, _new_r, 1)
write(_p, _t)
print("  update: show-done captures theme colour in a variable (no more literal)")
# analyze-logs: the initramfs line was echo -e '...' (single quotes).
_p = fork + "/bin/hexciri-update-analyze-logs"
_t = read(_p)
_old = "echo -e " + SQ + "$(hexciri-theme-ansi red)Error: Initramfs generation may have failed. Review logs before restart.\\e[0m" + SQ
_new = 'echo -e "$(hexciri-theme-ansi red)Error: Initramfs generation may have failed. Review logs before restart.\\e[0m"'
assert _new in _t or _old in _t, "analyze-logs initramfs line not found"
_t = _t.replace(_old, _new, 1)
write(_p, _t)
print("  update: analyze-logs initramfs line uses double quotes (no more literal)")
