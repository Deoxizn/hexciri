import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/bin/hexciri-shell-config"

# hunk 1 (5b024bd9a, 917d859e9): # version=1, a plugins array, and, when it has a bar,
OLD_0 = r"""}

# jq pipeline that normalizes shell.json into a well-shaped object with
# version=1, bar.layout.{left,centerBegin,center,centerEnd,right} arrays, and
# plugins array. Every mutation pipes through this so downstream jq can assume
# structure.
NORMALIZE='
  def object_or_empty: if type == "object" then . else {} end;
  def array_or_empty: if type == "array" then . else [] end;
"""

NEW_0 = r"""}

# jq pipeline that normalizes shell.json into a well-shaped object with
# version=1, a plugins array, and, when it has a bar,
# bar.layout.{left,centerBegin,center,centerEnd,right} arrays. Every mutation
# pipes through this. A file without a bar keeps none, so the shell's fallback
# bar stays.
NORMALIZE='
  def object_or_empty: if type == "object" then . else {} end;
  def array_or_empty: if type == "array" then . else [] end;
"""

# hunk 2 (5b024bd9a, 917d859e9): def array_or_empty: if type == "array" then . else [] end;
OLD_1 = r"""  def array_or_empty: if type == "array" then . else [] end;
  object_or_empty
  | .version = 1
  | .bar = (.bar | object_or_empty)
  | .bar.layout = (.bar.layout | object_or_empty)
  | .bar.layout.left = (.bar.layout.left | array_or_empty)
  | .bar.layout.centerBegin = (.bar.layout.centerBegin | array_or_empty)
  | .bar.layout.center = (.bar.layout.center | array_or_empty)
  | .bar.layout.centerEnd = (.bar.layout.centerEnd | array_or_empty)
  | .bar.layout.right = (.bar.layout.right | array_or_empty)
  | .plugins = (.plugins | array_or_empty)
'
"""

NEW_1 = r"""  def array_or_empty: if type == "array" then . else [] end;
  object_or_empty
  | .version = 1
  | if (.bar | type) == "object" then
      .bar.layout = (.bar.layout | object_or_empty)
      | .bar.layout.left = (.bar.layout.left | array_or_empty)
      | .bar.layout.centerBegin = (.bar.layout.centerBegin | array_or_empty)
      | .bar.layout.center = (.bar.layout.center | array_or_empty)
      | .bar.layout.centerEnd = (.bar.layout.centerEnd | array_or_empty)
      | .bar.layout.right = (.bar.layout.right | array_or_empty)
    else
      del(.bar)
    end
  | .plugins = (.plugins | array_or_empty)
'
"""

# hunk 3 (5b024bd9a, 917d859e9): local program="$1" target
OLD_2 = r"""trap cleanup_shell_config_tmp EXIT

commit() {
  local program="$1"
  shift
  mkdir -p "$(dirname "$CONFIG_FILE")"
  _SHELL_CONFIG_TMP=$(mktemp)
  jq -S -e "$@" "$program" "$(source_file)" >"$_SHELL_CONFIG_TMP" || fail "could not update shell config"
  mv "$_SHELL_CONFIG_TMP" "$CONFIG_FILE"
  _SHELL_CONFIG_TMP=""
  refresh_shell_config
}
"""

NEW_2 = r"""trap cleanup_shell_config_tmp EXIT

commit() {
  local program="$1" target
  shift
  mkdir -p "$(dirname "$CONFIG_FILE")"
  # A shell.json linked from dotfiles is written where it points, so it stays a link,
  # unless the link is dangling or read-only, when it is replaced as before.
  target=$(readlink -f "$CONFIG_FILE" 2>/dev/null) || target=""
  [[ -n $target && -w $(dirname "$target") ]] || target="$CONFIG_FILE"
  _SHELL_CONFIG_TMP=$(mktemp "$target.XXXXXX")
  jq -S -e "$@" "$program" "$(source_file)" >"$_SHELL_CONFIG_TMP" || fail "could not update shell config"
  mv "$_SHELL_CONFIG_TMP" "$target"
  _SHELL_CONFIG_TMP=""
  refresh_shell_config
}
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".dock-rework.123.", suffix=".tmp")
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


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
except FileNotFoundError:
    _die("%s not found in fork output" % target)

pairs = [(OLD_0, NEW_0), (OLD_1, NEW_1), (OLD_2, NEW_2)]
applied = 0
out = raw
# Bottom-to-top: no replacement disturbs a later anchor.
for old, new in reversed(pairs):
    if new in out:
        if out.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1" % (target, out.count(new)))
        continue
    if out.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1" % (target, out.count(old)))
    out = out.replace(old, new, 1)
    applied += 1

if applied:
    _atomic_write(target, out)
    _m = '      del(.bar)'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    _m = '  target=$(readlink -f "$CONFIG_FILE" 2>/dev/null) || target=""'
    if out.count(_m) != 1:
        _die(target + ": validation marker " + _m + " occurs %d times after edit, want exactly 1" % out.count(_m))
    print("patched: hexciri-shell-config symlink commit + fallback-bar normalize")
else:
    print("bin/hexciri-shell-config already present, skipping")
