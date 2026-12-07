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
        print("  update: " + what + " (already applied, skipping)")
        return
    assert old in t, what + ": pattern not found in " + path
    assert t.count(old) == 1, what + ": pattern not unique in " + path
    write(path, t.replace(old, new, 1))
    print("  update: " + what)
_p = fork + "/bin/hexciri-update-restart"
must_replace(_p,
    'confirm_reboot() {\n  if [[ ${HEXCIRI_UPDATE_UNATTENDED:-0} == "1" ]]; then\n    echo\n    echo "$(hexciri-i18n update.rebootLater "$1" "hexciri-system reboot")"\n  elif gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$1"; then\n    hexciri-system reboot\n    exit 0\n  fi\n}',
    'confirm_reboot() {\n  # Hexciri: the reboot offer is the one exception to the unattended\n  # rule (2026-11-25, Devi: upstream gave a Reboot Now Yes/No button\n  # when Hyprland or the kernel updated, ours only printed "reboot\n  # later" because HEXCIRI_UPDATE_UNATTENDED=1 is exported for the\n  # whole run after the start confirm). gum confirm is the upstream\n  # button UI, same terminal the update already runs in. Gated on a\n  # TTY, not on the flag: a scripted / piped run has nobody to answer,\n  # so it prints the reboot-later line instead of hanging. Yes reboots\n  # now and exits (service restarts are moot after a reboot); No\n  # carries on, like upstream.\n  if [[ -t 0 ]]; then\n    if gum confirm --affirmative "$(hexciri-i18n common.yes)" --negative "$(hexciri-i18n common.no)" "$1"; then\n      hexciri-system reboot\n      exit 0\n    fi\n  else\n    echo\n    echo "$(hexciri-i18n update.rebootLater "$1" "hexciri-system reboot")"\n  fi\n}',
    "reboot offer prompts with gum confirm on a TTY (unattended exception)",
    marker="# Hexciri: the reboot offer is the one exception to the unattended")
