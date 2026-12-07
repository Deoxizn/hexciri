import sys

fork = sys.argv[1]
target = fork + "/shell/plugins/README.md"
ROW_OLD = "| Lock screen   | `hexciri.lock`            | `service`               | `lock/Service.qml`                    |"
ROW_NEW = ROW_OLD + "\n| Fingerprint   | `hexciri.fingerprint`     | `panel`                 | `panels/fingerprint/Panel.qml`        |"
SECTION_OLD = "## Polkit agent"
SECTION_NEW = """## Fingerprint

Full-screen fingerprint setup, summoned by `hexciri-setup-security-fingerprint`: a fingerprint on a darkened scrim whose ridges light up as the touches come in, over one status line. It opens and signs off on a scratchy transmission. The panel registers the next free finger by running `hexciri-setup-security-fingerprint-enroll` through `pkexec`, which installs the packages, enrolls, asks for a verifying touch and sets up PAM for sudo, polkit and the lock screen, printing one event per line; `EnrollmentModel.js` validates those lines. A failure one line can't explain closes the panel and opens the run's log (`~/.local/state/hexciri/fingerprint.log`) in a floating terminal, and a reader its platform keeps off hands over to `hexciri-setup-security-fingerprint --terminal`. Summon it with `{"demo": true}` or `{"demo": "fail"}` to look at it without touching root or the reader.

## Polkit agent"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


try:
    with open(target, encoding="utf-8") as f:
        text = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)
applied = 0
if "`hexciri.fingerprint`" in text and "## Fingerprint" in text:
    print("plugins README: fingerprint row + section already present, skipping")
else:
    if text.count(ROW_OLD) != 1:
        _die("plugins README lock row anchor occurs %d times, want exactly 1" % text.count(ROW_OLD))
    text = text.replace(ROW_OLD, ROW_NEW, 1)
    applied += 1
    if text.count(SECTION_OLD) != 1:
        _die("plugins README Polkit section anchor occurs %d times, want exactly 1" % text.count(SECTION_OLD))
    text = text.replace(SECTION_OLD, SECTION_NEW, 1)
    applied += 1
    with open(target, "w", encoding="utf-8") as f:
        f.write(text)
    print("patched: %s (catalog row + Fingerprint section)" % target)
