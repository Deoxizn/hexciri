import os
import sys

FORK_OUT = os.environ.get("FORK_OUT", "")
if not FORK_OUT:
    sys.exit("plymouth-shutdown-edits: FORK_OUT is required")

files = {
    "colors": os.path.join(FORK_OUT, "bin/hexciri-theme-set-splash-colors"),
    "caller": os.path.join(FORK_OUT, "bin/hexciri-theme-set-splash"),
    "hook": os.path.join(FORK_OUT, "usr/lib/dracut/modules.d/50hexciri-splash/hexciri-splash-start.sh"),
}
texts = {}
for key, path in files.items():
    if not os.path.isfile(path):
        sys.exit(f"patch 183: staged file missing (patches 179/181 did not run?): {path}")
    texts[key] = open(path).read()
seen = []


def _die(msg):
    print("patch 183: " + msg, file=sys.stderr)
    sys.exit(1)


def edit(which, label, old, new, marker):
    text = texts[which]
    if marker in text:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if text.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {text.count(old)})")
    texts[which] = text.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# 1. The writer: the icon renderer lives beside it (same packaged-path
# logic as PACKAGED_PATH).
edit("colors", "writer-icon-path",
     """# The path etc/sudoers.d/hexciri-theme-splash names. The privileged half always
# runs from there, so the rule matches even where $HEXCIRI_PATH is a checkout.
PACKAGED_PATH=/usr/share/hexciri/bin/hexciri-theme-set-splash-colors
""",
     """# The path etc/sudoers.d/hexciri-theme-splash names. The privileged half always
# runs from there, so the rule matches even where $HEXCIRI_PATH is a checkout.
PACKAGED_PATH=/usr/share/hexciri/bin/hexciri-theme-set-splash-colors
# The shutdown-icon renderer lives beside the writer; the privileged half
# always runs from the packaged path, so this one is fixed too.
ICON_RENDERER=/usr/share/hexciri/bin/hexciri-theme-set-splash-icon
""",
     "ICON_RENDERER=")

# 2. The writer: the shutdown icon lives beside the login colors.
edit("colors", "writer-system-dir",
     """# The login screen's copy, which the greeter user reads. The path is fixed
# here: the caller chooses colors, never a path.
SYSTEM_DIR=/var/lib/hexciri/login
""",
     """# The login screen's copy, which the greeter user reads, and the shutdown
# icon beside it, which Plymouth reads. Both paths are fixed here: the
# caller chooses colors, never a path.
SYSTEM_DIR=/var/lib/hexciri/login
""",
     "icon beside it")

# 3. The writer: render the themed shutdown icon and publish it beside
# the login colors. A failed render deletes any stale icon, so the
# caller retries on the next theme change instead of trusting it.
edit("colors", "writer-publish-icon",
     """install -d -m 0755 -o root -g root "$SYSTEM_DIR"
publish "$SYSTEM_DIR/colors"
""",
     """# Renders the themed shutdown icon (the Hexciri wordmark shaded from the
# accent) and publishes it atomically beside the login colors, so Plymouth
# and the login screen show the same file. A failed render deletes any
# stale icon, so the caller retries on the next theme change.
publish_shutdown_icon() {
  local accent=$1 dest=$2
  staged=$(mktemp "${dest%/*}/.${dest##*/}.XXXXXXXX") || return 1
  "$ICON_RENDERER" "$accent" "$staged" || { discard_staged; return 1; }
  chmod 0644 "$staged" || { discard_staged; return 1; }
  mv -fT -- "$staged" "$dest" || { discard_staged; return 1; }
  staged=""
}

install -d -m 0755 -o root -g root "$SYSTEM_DIR"

# Publishes the caller's custom screensaver wordmark (~/.config/hexciri/branding/screensaver.txt)
# to /var/lib/hexciri/login/logo.txt, read as the caller UID/GID so root never
# follows user symlinks. Falls back to /usr/share/hexciri/logo.txt when absent
# or empty. Runs before publish_shutdown_icon so Plymouth renders the same logo.
publish_logo() {
  local dest=$1 caller_uid="" caller_gid="" caller_home="" candidate="" content=""
  caller_uid=${SUDO_UID:-${PKEXEC_UID:-}}
  if [[ $caller_uid =~ ^[0-9]+$ ]] && (( caller_uid > 0 )); then
    IFS=: read -r _ _ _ caller_gid _ caller_home _ < <(getent passwd "$caller_uid" || true)
    if [[ -n $caller_home && $caller_gid =~ ^[0-9]+$ ]]; then
      candidate="$caller_home/.config/hexciri/branding/screensaver.txt"
      content=$(timeout 2 setpriv --reuid="$caller_uid" --regid="$caller_gid" --clear-groups \
        bash -c '[[ -f $1 && ! -L $1 ]] && head -c 16384 "$1"' _ "$candidate" 2>/dev/null || true)
    fi
  elif [[ -f ${HOME:-/nonexistent}/.config/hexciri/branding/screensaver.txt && ! -L ${HOME:-/nonexistent}/.config/hexciri/branding/screensaver.txt ]]; then
    content=$(head -c 16384 "$HOME/.config/hexciri/branding/screensaver.txt" 2>/dev/null || true)
  fi
  if [[ -z ${content//[[:space:]]/} ]] && [[ -f /usr/share/hexciri/logo.txt ]]; then
    content=$(head -c 16384 /usr/share/hexciri/logo.txt 2>/dev/null || true)
  fi
  if [[ -z ${content//[[:space:]]/} ]]; then
    rm -f "$dest"
    return 0
  fi
  staged=$(mktemp "${dest%/*}/.${dest##*/}.XXXXXXXX") || return 1
  printf '%s\n' "$content" >"$staged" || { discard_staged; return 1; }
  chmod 0644 "$staged" || { discard_staged; return 1; }
  mv -fT -- "$staged" "$dest" || { discard_staged; return 1; }
  staged=""
}

publish_logo "$SYSTEM_DIR/logo.txt" || echo "hexciri-theme-set-splash-colors: cannot write $SYSTEM_DIR/logo.txt" >&2

if ! publish_shutdown_icon "$3" "$SYSTEM_DIR/shutdown.png"; then
  echo "hexciri-theme-set-splash-colors: cannot write $SYSTEM_DIR/shutdown.png" >&2
  rm -f "$SYSTEM_DIR/shutdown.png"
fi

publish "$SYSTEM_DIR/colors"
""",
     "publish_shutdown_icon")

# 4. The caller: the shutdown icon lives beside the colors.
edit("caller", "caller-icon-path",
     """SYSTEM_COPY=${HEXCIRI_SPLASH_COLORS_PATH:-/var/lib/hexciri/login/colors}
""",
     """SYSTEM_COPY=${HEXCIRI_SPLASH_COLORS_PATH:-/var/lib/hexciri/login/colors}
SHUTDOWN_ICON=${SYSTEM_COPY%/*}/shutdown.png
SYSTEM_LOGO=${SYSTEM_COPY%/*}/logo.txt
""",
     "SHUTDOWN_ICON=${SYSTEM_COPY")

# 5. The caller: skip the privileged write only when the colors, shutdown icon,
# AND logo.txt all match what the writer would publish.
edit("caller", "caller-skip-icon",
     """# Skip the privileged write when the colors are already in place: this must
# match what the writer writes, or every theme change writes again.
expected="background=#$background"$'\\n'"foreground=#$foreground"$'\\n'"accent=#$accent"$'\\n'"error=#$error"
if [[ -f $SYSTEM_COPY && $(<"$SYSTEM_COPY") == "$expected" ]]; then
  exit 0
fi
""",
     """# Skip the privileged write only when colors, shutdown icon, and logo.txt
# are all already in place and match the caller's screensaver art (or default).
expected="background=#$background"$'\\n'"foreground=#$foreground"$'\\n'"accent=#$accent"$'\\n'"error=#$error"
logo_src=""
logo_content=""
if [[ -f $HOME/.config/hexciri/branding/screensaver.txt && ! -L $HOME/.config/hexciri/branding/screensaver.txt ]]; then
  logo_content=$(head -c 16384 "$HOME/.config/hexciri/branding/screensaver.txt" 2>/dev/null || true)
  if [[ -n ${logo_content//[[:space:]]/} ]]; then
    logo_src="$HOME/.config/hexciri/branding/screensaver.txt"
  fi
fi
if [[ -z $logo_src && -f /usr/share/hexciri/logo.txt ]]; then
  logo_content=$(head -c 16384 /usr/share/hexciri/logo.txt 2>/dev/null || true)
  if [[ -n ${logo_content//[[:space:]]/} ]]; then
    logo_src="/usr/share/hexciri/logo.txt"
  fi
fi
logo_ok=0
if [[ -z $logo_src ]]; then
  logo_ok=1
elif [[ -f $SYSTEM_LOGO ]]; then
  if cmp -s <(printf '%s\\n' "$logo_content") "$SYSTEM_LOGO"; then
    logo_ok=1
  fi
fi
if [[ -f $SYSTEM_COPY && -f $SHUTDOWN_ICON && $logo_ok -eq 1 && $(<"$SYSTEM_COPY") == "$expected" ]]; then
  exit 0
fi
""",
     "logo_ok=0")

# 6. The dracut start hook: mask Plymouth's boot splash for this boot.
# The plymouth package wants plymouth-start.service from sysinit.target,
# and without the mask plymouthd --mode=boot would start in the real root
# and fight the dracut splash (181) for DRM. The mask is per-boot (/run
# moves into the real root), never persistent, so the shutdown units are
# unaffected. Upstream's run_hook does the same, before its splash check.
edit("hook", "start-hook-mask",
     """# getargbool's default is 0 here: no `splash` on the command line means
# no splash, the opposite of Plymouth's default-on.
getargbool 0 splash || return 0
""",
     """# The plymouth package stays installed for the shutdown splash, but its
# boot splash would start again in the real root after the switch
# (plymouth-start.service is wanted by sysinit.target). Mask that for
# this boot: /run moves into the real root.
mkdir -p /run/systemd/system
ln -sf /dev/null /run/systemd/system/plymouth-start.service

# getargbool's default is 0 here: no `splash` on the command line means
# no splash, the opposite of Plymouth's default-on.
getargbool 0 splash || return 0
""",
     "plymouth-start.service")

if not seen:
    _die("no staged-file edits applied or present")
for key, path in files.items():
    tmp = path + ".tmp183"
    open(tmp, "w").write(texts[key])
    os.replace(tmp, path)
print("patch 183: staged-file edits applied")
