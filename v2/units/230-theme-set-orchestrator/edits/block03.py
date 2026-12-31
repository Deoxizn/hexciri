import os
import sys

fork = sys.argv[1]
fp = os.path.join(fork, "bin/hexciri-theme-set")

with open(fp, encoding="utf-8") as f:
    raw = f.read()

old = """elif [[ $HEXCIRI_THEME_SKIP_BACKGROUND == "1" ]]; then
  shell_ipc shell applyTheme "$colors_payload" "$shell_payload" || true
else
  set_theme_background
fi

# The shared staging/current symlinks are updated and the shell has accepted
"""
new = """elif [[ $HEXCIRI_THEME_SKIP_BACKGROUND == "1" ]]; then
  shell_ipc shell applyTheme "$colors_payload" "$shell_payload" || true
else
  set_theme_background
fi

if [[ $THEME_HEADLESS != "1" ]]; then
  shell_ipc shell reloadConfig >/dev/null 2>&1 || true
fi

# The shared staging/current symlinks are updated and the shell has accepted
"""
if "shell_ipc shell reloadConfig" in raw:
    print("hexciri-theme-set reloadConfig already present, skipping")
elif raw.count(old) != 1:
    sys.exit("ERROR: hexciri-theme-set apply anchor occurs %d times, want 1" % raw.count(old))
else:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(raw.replace(old, new, 1))
    print("patched: hexciri-theme-set reloads shell config after theme switch")
