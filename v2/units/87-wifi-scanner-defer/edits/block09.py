import sys

root = sys.argv[1]
path = root + "/default/i18n/en/shell.json"
with open(path, encoding="utf-8") as f:
    s = f.read()

MARKER = '"network.passphraseLength": "Use 8'
if MARKER in s:
    print("i18n network passphrase keys: already present, skipping")
    sys.exit(0)

old = '  "network.passphrase": "Passphrase",\n'
new = ('  "network.passphrase": "Passphrase",\n'
       '  "network.passphraseLength": "Use 8\\u201363 characters or 64 hex digits",\n'
       '  "network.passwordLineBreaks": "Password cannot contain line breaks",\n')
if s.count(old) != 1:
    sys.exit("ERROR: shell.json passphrase anchor occurs %d times, want 1" % s.count(old))
s = s.replace(old, new, 1)
with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: i18n shell.json network passphrase keys (#22937)")
