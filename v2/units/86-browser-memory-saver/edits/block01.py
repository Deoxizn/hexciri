import sys

fork = sys.argv[1]
helper = fork + "/install/helpers/browser-policy.sh"

# Upstream installs the policy only when MemTotal <= 9 GiB; image builds
# run on the build host, not the target machine, and
# hexciri-provision-owner re-runs browser_policy_setup_dir on the
# target machine's first boot.
LOW_MEMORY_FN = r'''browser_policy_low_memory() {
  local total_kib image_root=""
  # 9 GiB catches 8 GiB machines (MemTotal ~7.3-7.9 GiB) while leaving 12 GiB
  # and larger machines user-controlled.
  local low_memory_kib=9437184

  # Image builds run on the build host, not the target machine; hexciri-provision-owner
  # re-runs browser_policy_setup_dir on the target machine's first boot.
  (( EUID != 0 )) && image_root=${HEXCIRI_IMAGE_ROOT:-}
  [[ ! -e $image_root/var/lib/hexciri/image/target ]] || return 1

  total_kib=$(awk '$1 == "MemTotal:" { print $2; exit }' "${HEXCIRI_MEMINFO:-/proc/meminfo}" 2>/dev/null)
  [[ $total_kib =~ ^[0-9]+$ ]] && (( total_kib > 0 && total_kib <= low_memory_kib ))
}

'''

LINKS_COMMENT = ("# Links reach the browser through hexciri-browser.desktop, so the browser never\n")

DEFAULTS_OLD = ("  if [[ $policy_dir == \"/etc/opt/chrome/policies/managed\" ]]; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/chrome-extensions.json\" \"$policy_dir/hexciri-extensions.json\"\n"
                "  fi\n"
                "}\n")
DEFAULTS_NEW = ("  if [[ $policy_dir == \"/etc/opt/chrome/policies/managed\" ]]; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/chrome-extensions.json\" \"$policy_dir/hexciri-extensions.json\"\n"
                "  fi\n"
                "\n"
                "  # On <=8 GiB machines, enforce Memory Saver in Balanced mode for Chrome,\n"
                "  # Chromium, and Brave (Edge ignores these keys). Upstream Chromium marks\n"
                "  # HighEfficiencyModeEnabled and MemorySaverModeSavings mandatory-only, so\n"
                "  # policies/recommended/ ignores them; per-site exceptions stay editable.\n"
                "  if browser_policy_low_memory; then\n"
                "    as_root install -m 644 -o root -g root -T \"$HEXCIRI_PATH/default/chromium/policies/hexciri-low-memory.json\" \"$policy_dir/hexciri-low-memory.json\"\n"
                "  else\n"
                "    as_root rm -f \"$policy_dir/hexciri-low-memory.json\"\n"
                "  fi\n"
                "}\n")


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(helper) as f:
        raw = f.read()
except FileNotFoundError:
    print("WARN: install/helpers/browser-policy.sh not in fork output, browser-policy edit skipped")
    sys.exit(0)

if "browser_policy_low_memory" in raw:
    print("browser-policy.sh low-memory probe already present, skipping")
else:
    if raw.count(LINKS_COMMENT) != 1:
        _die('browser-policy.sh anchor "Links reach the browser" occurs %d times, want exactly 1' % raw.count(LINKS_COMMENT))
    if raw.count(DEFAULTS_OLD) != 1:
        _die('browser-policy.sh install_defaults anchor occurs %d times, want exactly 1' % raw.count(DEFAULTS_OLD))
    if "/etc/brave/policies/managed" not in raw:
        _die('browser-policy.sh has no /etc/brave/policies/managed in BROWSER_POLICY_MANAGED_DIRS, Brave Origin would miss the policy')
    raw = raw.replace(LINKS_COMMENT, LOW_MEMORY_FN + LINKS_COMMENT, 1)
    raw = raw.replace(DEFAULTS_OLD, DEFAULTS_NEW, 1)
    with open(helper, "w") as f:
        f.write(raw)
    print("patched: browser-policy.sh low-memory probe + install branch added")

with open(helper) as f:
    raw = f.read()
for needle in ("browser_policy_low_memory() {",
               "local low_memory_kib=9437184",
               "${HEXCIRI_MEMINFO:-/proc/meminfo}",
               "${HEXCIRI_IMAGE_ROOT:-}",
               "/var/lib/hexciri/image/target",
               "$policy_dir/hexciri-low-memory.json"):
    if raw.count(needle) < 1:
        _die('patched browser-policy.sh lacks %r' % needle)
if "OMARCHY_MEMINFO" in raw or "OMARCHY_IMAGE_ROOT" in raw or "/var/lib/omarchy/image/target" in raw:
    _die('patched browser-policy.sh still carries an OMARCHY_* name in the low-memory hunk')
print("browser-policy.sh edit verified (probe + install/remove branch, Brave dir present)")
