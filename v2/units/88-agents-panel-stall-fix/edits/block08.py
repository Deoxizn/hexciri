import sys
from pathlib import Path

root = Path(sys.argv[1])
changed = 0


def edit(rel, old, new, label):
    global changed
    fp = root / rel
    if not fp.is_file():
        print(f"WARN: {rel} not in fork output, skipping ({label})")
        return
    s = fp.read_text(encoding="utf-8")
    if old not in s and new in s:
        print(f"{label}: already present, skipping")
        return
    count = s.count(old)
    if count != 1:
        print(f"ERROR: anchor not found exactly once in {fp} (count {count}): {label}", file=sys.stderr)
        sys.exit(1)
    fp.write_text(s.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {label}")


ADD = "bin/hexciri-agent-account-add"
REMOVE = "bin/hexciri-agent-account-remove"
AGY = "bin/hexciri-agent-usage-agy"
PANEL = "shell/plugins/agents/Panel.qml"
README = "shell/plugins/agents/README.md"

# 1. Add-agent / sign-in CLI flow: label as Antigravity (id stays agy, login
# stays `agy acp --login`, legacy `gemini` CLI alias stays accepted).
edit(
    ADD,
    '# A Gemini subscription is signed in to through Antigravity, its harness.\n'
    'agy | gemini) provider="agy"; name="Gemini"; app="Antigravity"; package="antigravity-cli"; login_command=(agy acp --login) ;;',
    '# Antigravity CLI sign-in (`agy`).\n'
    'agy | gemini) provider="agy"; name="Antigravity"; app="Antigravity"; package="antigravity-cli"; login_command=(agy acp --login) ;;',
    "hexciri-agent-account-add: label agy as Antigravity",
)
edit(
    ADD,
    "  # Gemini's page ends on a code to paste back, and a key is all there is to\n",
    "  # Antigravity's page ends on a code to paste back, and a key is all there is to\n",
    "hexciri-agent-account-add: update paste comment to Antigravity",
)

# 2. Remove-agent CLI flow: label as Antigravity while keeping the real keyring
# attribute (`service gemini username antigravity`).
edit(
    REMOVE,
    'agy) name="Gemini" ;;',
    'agy) name="Antigravity" ;;',
    "hexciri-agent-account-remove: label agy as Antigravity",
)
edit(
    REMOVE,
    "# 0 when the keyring holds Gemini's sign-in, 1 when it doesn't (a quiet\n",
    "# 0 when the keyring holds Antigravity's sign-in, 1 when it doesn't (a quiet\n",
    "hexciri-agent-account-remove: update keyring comment",
)
edit(
    REMOVE,
    '    echo "Couldn\'t check the keyring for Gemini\'s sign-in." >&2\n',
    '    echo "Couldn\'t check the keyring for Antigravity\'s sign-in." >&2\n',
    "hexciri-agent-account-remove: update keyring check error",
)
edit(
    REMOVE,
    '      echo "Couldn\'t clear Gemini\'s sign-in from the keyring." >&2\n',
    '      echo "Couldn\'t clear Antigravity\'s sign-in from the keyring." >&2\n',
    "hexciri-agent-account-remove: update keyring clear error",
)

# 3. Usage collector: status text says Antigravity, keeping genuine Gemini
# model/pool/path/keyring identifiers intact.
edit(
    AGY,
    '      result["usageStatusText"] = "Gemini limits unavailable"\n',
    '      result["usageStatusText"] = "Antigravity limits unavailable"\n',
    "hexciri-agent-usage-agy: rename limits unavailable status to Antigravity",
)

# 4. Panel.qml: remaining non-model Gemini comment.
edit(
    PANEL,
    "  // What to paste, when the sign-in says: Gemini's code, an API key.\n",
    "  // What to paste, when the sign-in says: Antigravity's code, an API key.\n",
    "Panel.qml: update paste comment to Antigravity",
)

# 5. README.md: rename non-model Gemini section/labels to Antigravity while
# preserving real API/path/keyring names (`~/.gemini/antigravity-cli/`,
# `service gemini`, `Gemini's or Vertex AI's API`).
edit(
    README,
    "  three blocks: _Use a subscription_ (Claude, Codex, Grok, Gemini,\n"
    "  signed in through Antigravity, Muse, Cursor, Copilot, and More: the\n",
    "  three blocks: _Use a subscription_ (Claude, Codex, Grok, Antigravity,\n"
    "  Muse, Cursor, Copilot, and More: the\n",
    "README.md: rename subscription block entry to Antigravity",
)
edit(
    README,
    "  a field to paste back the code Gemini's page shows (or Claude's, if its\n",
    "  a field to paste back the code Antigravity's page shows (or Claude's, if its\n",
    "README.md: update paste code wording to Antigravity",
)
edit(
    README,
    "Gemini's sign-in is cleared from the keyring and agy's token file",
    "Antigravity's sign-in is cleared from the keyring and agy's token file",
    "README.md: update delete wording to Antigravity",
)
edit(
    README,
    "### Gemini\n\nThe panel names the section for the subscription, Gemini; Antigravity is the harness that codes on it. The record's id is `agy`, the name the default agent knows it by.",
    "### Antigravity\n\nThe panel names the section Antigravity (`agy`), matching the CLI and default agent.",
    "README.md: rename section header to Antigravity",
)

print(f"agy catalog labels cleanup: {changed} edits applied")
