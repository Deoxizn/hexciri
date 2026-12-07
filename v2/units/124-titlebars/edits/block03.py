import os
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/icons/papercraft/hexciri.svg.tpl"

CONTENT = r"""<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512" viewBox="0 0 512 512">
  <title>Hexciri</title>
  <desc>Hexciri's square maze mark in the theme's main color, with a hard shadow.</desc>
  <defs>
    <linearGradient id="main" x1="0" y1="0" x2="1" y2="1">
      <stop stop-color="{{ icon_main }}"/>
      <stop offset="1" stop-color="{{ icon_main_end }}"/>
    </linearGradient>
  </defs>
  <g transform="translate(256 256) scale(1.2) translate(-256 -256)">
    <g transform="translate(88 88) scale(22.4)">
      <path d="M0 0H15V15H9V14H14V1H8V3H3V12H12V3H11V2H13V13H8V15H0ZM1 1V7H2V2H7V1ZM2 8H1V14H7V13H2Z" fill="{{ icon_shadow }}" transform="translate(0 .38)"/>
      <path d="M0 0H15V15H9V14H14V1H8V3H3V12H12V3H11V2H13V13H8V15H0ZM1 1V7H2V2H7V1ZM2 8H1V14H7V13H2Z" fill="url(#main)"/>
    </g>
  </g>
</svg>
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write_new(path, text, mode):
    d = os.path.dirname(path)
    os.makedirs(d, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.124.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


if os.path.exists(target):
    with open(target, encoding="utf-8") as f:
        existing = f.read()
    if existing == CONTENT:
        print("icons/papercraft/hexciri.svg.tpl already present, skipping")
        sys.exit(0)
    _die("icons/papercraft/hexciri.svg.tpl exists but differs from the upstream post-commit content, live file drifted")

_atomic_write_new(target, CONTENT, 0o644)
print("patched: icons/papercraft/hexciri.svg.tpl created (16 lines)")
