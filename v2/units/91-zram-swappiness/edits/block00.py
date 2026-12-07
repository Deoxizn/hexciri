import re
import sys

fork = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


with open(fork + "/install/hardware/low-memory.sh", encoding="utf-8") as f:
    script = f.read()

for conf_name, staged_rel in (
    ("95-hexciri-low-memory.conf", "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf"),
    ("zz-hexciri-low-memory.conf", "etc/sysctl.d/zz-hexciri-low-memory.conf"),
):
    m = re.search(
        r'write_atomic "\$[a-z_]+dir/%s" <<\'CONF\'\n(.*?)\nCONF' % re.escape(conf_name),
        script,
        re.DOTALL,
    )
    if not m:
        _die("low-memory.sh has no heredoc for %s" % conf_name)
    with open(fork + "/" + staged_rel, encoding="utf-8") as f:
        staged = f.read()
    if m.group(1) + "\n" != staged:
        _die("staged %s differs from the low-memory.sh heredoc for it" % staged_rel)

if "omarchy" in script:
    _die("upstream 'omarchy' reference survived in staged low-memory.sh")
for rel in (
    "etc/systemd/zram-generator.conf.d/95-hexciri-low-memory.conf",
    "etc/sysctl.d/zz-hexciri-low-memory.conf",
):
    with open(fork + "/" + rel, encoding="utf-8") as f:
        if "omarchy" in f.read():
            _die("upstream 'omarchy' reference survived in staged %s" % rel)
print("staged confs match the low-memory.sh heredocs, no omarchy references")
