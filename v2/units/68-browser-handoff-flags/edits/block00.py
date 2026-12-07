import sys

fork = sys.argv[1]
target = fork + "/bin/hexciri-cmd-browser-handoff"


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _replace_once(text, old, new, where):
    if text.count(old) != 1:
        _die("anchor occurs %d times in %s, want exactly 1: %s" % (text.count(old), where, old.splitlines()[0][:80]))
    return text.replace(old, new, 1)


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

MARKER = "# The running browser already has the process-wide startup flags from the flags"
if MARKER in raw:
    print("browser-handoff: process-wide flags gate already present, skipping")
else:
    raw = _replace_once(raw, r'''# The running browser already has the process flags Hexciri ships in the flags
# file. Any other flag there may be meant for each launch, and a data directory
# from the environment is another browser, so leave those to the launcher.
if [[ -n ${CHROME_USER_DATA_DIR:-}${CHROME_CONFIG_HOME:-} ]] ||
  cat "/etc/$flags" "$config/$flags" 2>/dev/null | sed 's/#.*//' | tr -s '[:space:]' '\n' |
    grep -vE '^(--(ozone-platform|ozone-platform-hint|password-store|enable-features|load-extension)=.*|--no-default-browser-check|--no-first-run)?$' | grep -q .; then
  exit 1
fi

for arg in "$@"; do
  [[ $arg == --user-data-dir* ]] && exit 1
done

# The socket lives in a /tmp dir, which another user could recreate once a
# crashed browser's is cleaned away, so only a socket of our own gets the URL.
socket="$config/$profile/SingletonSocket"
[[ -S $socket && -O $socket ]] || exit 1''',
                        r'''# A data directory from the environment or command line belongs to another
# browser, and a cold launch (no live socket) can exit before reading flags.
[[ -z ${CHROME_USER_DATA_DIR:-}${CHROME_CONFIG_HOME:-} ]] || exit 1

for arg in "$@"; do
  [[ $arg == --user-data-dir* ]] && exit 1
done

# The socket lives in a /tmp dir, which another user could recreate once a
# crashed browser's is cleaned away, so only a socket of our own gets the URL.
socket="$config/$profile/SingletonSocket"
[[ -S $socket && -O $socket ]] || exit 1

# The running browser already has the process-wide startup flags from the flags
# file. Any other flag there may be meant for each launch, so leave those to
# the launcher.
for file in "/etc/$flags" "$config/$flags"; do
  [[ -r $file ]] || continue
  while IFS= read -r line || [[ -n $line ]]; do
    read -ra words <<<"${line%%#*}"
    for word in "${words[@]}"; do
      case $word in
      --ozone-platform=* | --ozone-platform-hint=* | --password-store=* | \
        --enable-features=* | --disable-features=* | --load-extension=* | \
        --use-gl=* | --use-angle=* | --wayland-text-input-version=* | \
        --no-default-browser-check | --no-first-run | --enable-gpu-rasterization | \
        --enable-zero-copy | --enable-wayland-ime | --ignore-gpu-blocklist) ;;
      *) exit 1 ;;
      esac
    done
  done <"$file"
done''', target)
    with open(target, "w", encoding="utf-8") as f:
        f.write(raw)
    print("patched: process-wide flags gate in bin/hexciri-cmd-browser-handoff")

with open(target, encoding="utf-8") as f:
    raw = f.read()
for needle in ("--use-angle=*", "--enable-gpu-rasterization", "--enable-zero-copy",
               "--enable-wayland-ime", "--ignore-gpu-blocklist", "--disable-features=*",
               "--wayland-text-input-version=*", 'for file in "/etc/$flags" "$config/$flags"'):
    if needle not in raw:
        _die("handoff lost %r after edit" % needle)
if "grep -vE" in raw:
    _die("old grep-based flags gate still present after edit")
if raw.count(MARKER) != 1:
    _die("process-wide flags marker occurs %d times after edit" % raw.count(MARKER))
if "CHROME_USER_DATA_DIR" not in raw or "--user-data-dir*" not in raw:
    _die("data-directory guards lost after edit")
print("browser handoff validates (%d lines)" % len(raw.splitlines()))
