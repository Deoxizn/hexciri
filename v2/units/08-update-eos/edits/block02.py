import sys
fork = sys.argv[1]
def read(p):
    with open(p) as f:
        return f.read()
def write(p, t):
    with open(p, "w") as f:
        f.write(t)
def must_replace(path, old, new, what, marker=None):
    t = read(path)
    if (marker if marker is not None else new) in t:
        print("  update spacing: " + what + " (already applied, skipping)")
        return
    assert old in t, what + ": pattern not found in " + path
    assert t.count(old) == 1, what + ": pattern not unique in " + path
    write(path, t.replace(old, new, 1))
    print("  update spacing: " + what)
_p = fork + "/bin/hexciri-update-restart"
must_replace(_p,
    "esac\n\necho\nconfirm_reboot() {",
    "esac\n\n# Section spacing (2026-11-24): the old unconditional `echo` here\n"
    "# plus the \"Restarting shell\" header's leading \\n printed two blanks\n"
    "# before it (three after a step that also trailed a blank). A blank is\n"
    "# printed only when a line without its own header follows it: a\n"
    "# service-restart line below, or a reboot prompt from confirm_reboot\n"
    "# (which prints its own leading blank when it speaks).\n"
    "_restart_needs_blank=0\n"
    "for _restart_file in \"$HOME\"/.local/state/hexciri/restart-*-required; do\n"
    "  if [[ -f $_restart_file ]]; then _restart_needs_blank=1; break; fi\n"
    "done\n"
    "if [[ $_restart_needs_blank == \"1\" ]]; then echo; fi\n"
    "confirm_reboot() {",
    "restart top echo is conditional on a service line following")
must_replace(_p,
    "confirm_reboot() {\n  if [[ ${HEXCIRI_UPDATE_UNATTENDED:-0} == \"1\" ]]; then\n    echo \"$(hexciri-i18n update.rebootLater \"$1\" \"hexciri-system reboot\")\"",
    "confirm_reboot() {\n  if [[ ${HEXCIRI_UPDATE_UNATTENDED:-0} == \"1\" ]]; then\n    echo\n    echo \"$(hexciri-i18n update.rebootLater \"$1\" \"hexciri-system reboot\")\"",
    "confirm_reboot prints its own leading blank in unattended mode",
    # 8g replaced this whole function (TTY-gated gum prompt); on a
    # re-run the old text is gone, and the leading blank already lives
    # in 8g's non-TTY branch, so there is nothing left for this step.
    marker="# Hexciri: the reboot offer is the one exception to the unattended")
