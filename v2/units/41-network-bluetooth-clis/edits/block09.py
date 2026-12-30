import sys

root = sys.argv[1]
path = root + "/bin/hexciri-network-wifi"
with open(path, encoding="utf-8") as f:
    s = f.read()

# PR #22937: preserve spaces in Wi-Fi passphrases. nmcli trims inline
# `set prop value` arguments, so use the separate value prompt instead.
old1 = ('    if "\\n" in secret or "\\r" in secret:\n'
        '        raise UsageError("passphrase cannot contain newlines")\n'
        '    if secret != secret.strip():\n'
        '        raise UsageError("passphrase cannot start or end with whitespace")\n')
new1 = ('    if "\\n" in secret or "\\r" in secret:\n'
        '        raise UsageError("passphrase cannot contain newlines")\n')
if old1 in s:
    s = s.replace(old1, new1, 1)
    print("patched: network-wifi drops leading/trailing whitespace rejection")
elif new1 in s and 'if secret != secret.strip()' not in s:
    print("network-wifi whitespace rejection: already removed, skipping")
else:
    sys.exit("ERROR: network-wifi whitespace anchor not found")

old2 = '    lines = [f"set {prop} {secret}"]\n'
new2 = '    # nmcli trims inline values, but its separate value prompt preserves spaces.\n    lines = [f"set {prop}", secret]\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
    print("patched: network-wifi uses nmcli value prompt for the PSK")
elif new2 in s:
    print("network-wifi value prompt: already present, skipping")
else:
    sys.exit("ERROR: network-wifi script anchor not found")

with open(path, "w", encoding="utf-8") as f:
    f.write(s)
