import sys

# Upstream #22579 (2026-12-11): report a pacman failure during fingerprint
# setup instead of silently exiting under set -e. Status 130 (Ctrl-C) keeps its
# code but prints no failure hint, so the floating presentation closes cleanly.
root = sys.argv[1]
fp = root + "/bin/hexciri-setup-security-fingerprint"

OLD = """if hexciri-pkg-missing "${packages[@]}"; then
  echo "Installing required packages..."
  sudo pacman -S --needed --noconfirm --ask 4 -- "${packages[@]}"
fi
"""
NEW = """if hexciri-pkg-missing "${packages[@]}"; then
  echo "Installing required packages..."
  pacman_status=0
  sudo pacman -S --needed --noconfirm --ask 4 -- "${packages[@]}" || pacman_status=$?
  if (( pacman_status != 0 )); then
    if (( pacman_status != 130 )); then
      echo -e "\\e[31mInstalling the fingerprint packages failed. Run 'hexciri update' to refresh the package databases, then run this setup again.\\e[0m" >&2
    fi
    exit "$pacman_status"
  fi
fi
"""

try:
    with open(fp, encoding="utf-8") as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, fingerprint package failure stays silent" % fp)
    sys.exit(0)

if NEW in s:
    print("fingerprint package failure: already reported, skipping")
elif s.count(OLD) == 1:
    with open(fp, "w", encoding="utf-8") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: fingerprint package failure is reported with a hexciri update hint")
else:
    print("ERROR: fingerprint pacman anchor occurs %d times, want exactly 1" % s.count(OLD), file=sys.stderr)
    sys.exit(1)
