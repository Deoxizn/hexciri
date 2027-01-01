#!/usr/bin/env python3
"""Unit 01 block11: Upstream #26131 — launch Ghostty directly through the terminal fast path."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-launch-terminal"
raw = p.read_text(encoding="utf-8")
sentinel = "TERMINAL_EXEC=(\"${exec_words[@]}\")"
if sentinel in raw:
    print("bin/hexciri-launch-terminal: already patched (#26131), skipping")
    raise SystemExit(0)

pairs = [
    (
        "  local -a config_dirs data_dirs desktops list_dirs",
        "  local -a config_dirs data_dirs desktops list_dirs exec_words",
    ),
    (
        "                Hidden=true | DBusActivatable=true | OnlyShowIn=* | NotShowIn=*) return 1 ;;",
        "                Hidden=true | OnlyShowIn=* | NotShowIn=*) return 1 ;;",
    ),
    (
        r"""          # Only fast-path simple single-token Exec= and simple arg specs (no
          # spaces, quotes, escapes, or field codes)
          [[ -n $exec_line && $exec_line != *[[:space:]\"\'\\\%]* ]] || return 1
          [[ $dir_arg != *[[:space:]\"\'\\]* ]] || return 1
          [[ $app_id_arg != *[[:space:]\"\'\\]* ]] || return 1
          [[ $exec_arg != *[[:space:]\"\'\\]* ]] || return 1
          if [[ -n $try_exec ]] && ! executable_present "$try_exec"; then
            break
          fi
          executable_present "$exec_line" || break

          TERMINAL_EXEC=$exec_line""",
        r"""          # Only fast-path an Exec= of plain words (no quotes, escapes, field
          # codes, or other characters the spec reserves) and simple arg specs.
          # DBusActivatable is ignored, as xdg-terminal-exec does.
          [[ $exec_line != *[\"\'\\\%\`\$\<\>\~\|\&\;\*\?\#\(\)]* ]] || return 1
          read -ra exec_words <<<"$exec_line"
          (( ${#exec_words[@]} )) || return 1
          [[ $dir_arg != *[[:space:]\"\'\\]* ]] || return 1
          [[ $app_id_arg != *[[:space:]\"\'\\]* ]] || return 1
          [[ $exec_arg != *[[:space:]\"\'\\]* ]] || return 1
          if [[ -n $try_exec ]] && ! executable_present "$try_exec"; then
            break
          fi
          executable_present "${exec_words[0]}" || break

          TERMINAL_EXEC=("${exec_words[@]}")""",
    ),
    (
        '  exec setsid uwsm-app -- "$TERMINAL_EXEC" "${term_args[@]}"',
        '  exec setsid uwsm-app -- "${TERMINAL_EXEC[@]}" "${term_args[@]}"',
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"bin/hexciri-launch-terminal: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-launch-terminal (#26131)")
