#!/usr/bin/env python3
"""Unit 152 block02: Upstream #24444 — prefer logind over ACPI lid state to avoid waking dGPU."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-hw-laptop-closed"
raw = p.read_text(encoding="utf-8")

sentinel = "Reading ACPI _LID can wake a suspended dGPU"
if sentinel in raw:
    print("bin/hexciri-hw-laptop-closed: already patched (#24444), skipping")
    sys.exit(0)

pairs = [
    (
        'input_switches=("$input_class"/*/capabilities/sw)\n',
        "# Keep ACPI-only fixtures independent of the host's lid switch.\n"
        'if (( ${#acpi_states[@]} )) && [[ $acpi_lid != "/proc/acpi/button/lid" && -z ${HEXCIRI_INPUT_CLASS_PATH:-} ]]; then\n'
        "  input_switches=()\n"
        "else\n"
        '  input_switches=("$input_class"/*/capabilities/sw)\n'
        "fi\n",
    ),
    (
        "if (( ${#acpi_states[@]} )); then\n"
        "  # An ACPI lid reports its own state.\n"
        '  for state in "${acpi_states[@]}"; do\n'
        "    [[ -r $state ]] || continue\n"
        '    [[ $(<"$state") == *"closed"* ]] && exit 0\n'
        "  done\n"
        "elif has_lid_switch; then\n"
        "  # Elsewhere (Apple Silicon's SMC, for one) only logind reads the switch. Ask\n"
        "  # it only then: it answers \"open\" when it tracks no lid. This runs in sudo's\n"
        "  # and polkit's PAM stack where fingerprint login is set up, so a stalled\n"
        "  # logind must not hold up every sudo.\n"
        "  lid_state=$(busctl --timeout=2 get-property org.freedesktop.login1 \\\n"
        "    /org/freedesktop/login1 org.freedesktop.login1.Manager LidClosed 2>/dev/null)\n"
        '  [[ $lid_state == "b true" ]] && exit 0\n'
        "fi\n",
        "# Reading ACPI _LID can wake a suspended dGPU. Ask logind first, but only\n"
        "# with a lid switch, since it also reports \"open\" when it tracks no lid.\n"
        "if has_lid_switch; then\n"
        "  # Bound the wait because this also runs in sudo's and polkit's PAM stack.\n"
        "  if lid_state=$(busctl --timeout=2 get-property org.freedesktop.login1 \\\n"
        "    /org/freedesktop/login1 org.freedesktop.login1.Manager LidClosed 2>/dev/null); then\n"
        "    case $lid_state in\n"
        '    "b true") exit 0 ;;\n'
        '    "b false") exit 1 ;;\n'
        "    esac\n"
        "  fi\n"
        "fi\n\n"
        'for state in "${acpi_states[@]}"; do\n'
        "  [[ -r $state ]] || continue\n"
        '  [[ $(<"$state") == *"closed"* ]] && exit 0\n'
        "done\n",
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"hexciri-hw-laptop-closed: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-hw-laptop-closed (#24444)")
