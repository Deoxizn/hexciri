import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
#
# Upstream PR #22264: allow third-party apps to ship drop-in themed icons.
# A package installs <icon name>.svg.tpl or .svg under
# <XDG data dir>/hexciri-icons/<set>/ (system /usr/share and /usr/local/share
# via XDG_DATA_DIRS, user via $XDG_DATA_HOME) and the icons are drawn in the
# theme's colors like the built-in ones. Precedence lowest to highest:
# system XDG data drop-ins (later XDG_DATA_DIRS entries first), user XDG
# data drop-ins, Hexciri's built-in set, finally the user's set of the same
# name. The `original` set always draws nothing, so drop-ins are skipped
# for it. With --if-changed the script exits immediately when the active
# set, theme colors and selected icon files match the last completed draw
# (current/icons.stamp).
#
# Anchors are written against the forked text after all 192 units: the
# header already says Hexciri paths, LINKS has no MODEL_FALLBACKS line
# above it (the PR was written against a newer upstream; MODEL_FALLBACKS
# has no consumer in the pinned file, so it is not added), run_batched is
# still defined after the scratch creation (the PR hoists it above the
# lock, which this port does too), and the tail is unit 28's two-field
# icons.revision (draw_rev/links_rev), which is the same tail the PR's
# stamp-write hunk anchors on.
REPLACEMENTS = [
    # Header comment: drop-ins, precedence, --if-changed.
    ("bin/hexciri-theme-set-icons",
     "# An icon set is a directory of app icons named after the Icon= of the desktop\n"
     "# entries they are for: <icon name>.svg.tpl is drawn in the theme's colors, and\n"
     "# <icon name>.svg is used as it is. Hexciri's own sets live in icons,\n"
     "# the user's in ~/.config/hexciri/icons, and `hexciri icons set` picks the one\n"
     "# in use. A set and a theme are chosen separately: the theme only ever supplies\n"
     "# the colors, so it ships no icons of its own.\n"
     "#\n"
     "# A user's set with the name of a built-in one is laid over it, icon by icon, so\n"
     "# ~/.config/hexciri/icons/papercraft/<icon name>.svg.tpl redraws a single icon\n"
     "# of the default set. A set that isn't there draws nothing, which is how the\n"
     "# `original` set brings every app's own icon back.\n",
     "# An icon set is a directory of app icons named after the Icon= of the desktop\n"
     "# entries they are for: <icon name>.svg.tpl is drawn in the theme's colors, and\n"
     "# <icon name>.svg is used as it is. Hexciri's own sets live in icons,\n"
     "# third-party packages and local installs may contribute drop-ins under\n"
     "# <XDG data dir>/hexciri-icons/<set>, the user's sets and overrides live in\n"
     "# ~/.config/hexciri/icons, and `hexciri icons set` picks the one in use. A set\n"
     "# and a theme are chosen separately: the theme only ever supplies the colors,\n"
     "# so it ships no icons of its own.\n"
     "#\n"
     "# Precedence is lowest to highest: system XDG data drop-ins, user XDG data\n"
     "# drop-ins, Hexciri's built-in set, and finally the user's set of the same\n"
     "# name. Thus a third-party app can ship themed icons for a set without\n"
     "# touching /usr/share/hexciri or ~/.config/hexciri, built-in icons cannot be\n"
     "# shadowed by a package, and ~/.config/hexciri/icons/papercraft/<icon>.svg.tpl\n"
     "# still overrides any single icon. The `original` set always draws nothing,\n"
     "# bringing every app's own icon back.\n"
     "#\n"
     "# With --if-changed, exit immediately when the active set, theme colors and\n"
     "# selected icon files match the last completed draw. AppLibrary uses this when\n"
     "# desktop entries change so newly installed or removed app drop-ins apply\n"
     "# without redrawing on unrelated package changes.\n",
     "theme-set-icons: drop-in header comment",
     None),
    # --if-changed argument parsing, and DATA_HOME for the drop-in search.
    ("bin/hexciri-theme-set-icons",
     "CURRENT=\"$HOME/.local/state/hexciri/current\"\n"
     "THEME=\"$CURRENT/theme\"\n"
     "ICONS=\"$CURRENT/icons\"\n"
     "LINKS=\"${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps\"\n",
     "IF_CHANGED=false\n"
     "if [[ ${1:-} == \"--if-changed\" ]]; then\n"
     "  IF_CHANGED=true\n"
     "elif (( $# > 0 )); then\n"
     "  echo \"Usage: hexciri-theme-set-icons [--if-changed]\" >&2\n"
     "  exit 1\n"
     "fi\n"
     "\n"
     "CURRENT=\"$HOME/.local/state/hexciri/current\"\n"
     "THEME=\"$CURRENT/theme\"\n"
     "ICONS=\"$CURRENT/icons\"\n"
     "DATA_HOME=\"${XDG_DATA_HOME:-$HOME/.local/share}\"\n"
     "LINKS=\"$DATA_HOME/icons/hicolor/scalable/apps\"\n",
     "theme-set-icons: --if-changed flag and DATA_HOME",
     None),
    # Hoist run_batched above the lock, add the no-theme early exit for
    # --if-changed, and build the drop-in search dirs after the set is read.
    # The scratch creation moves out of this block and back in with the
    # stamp check below, exactly as upstream does.
    ("bin/hexciri-theme-set-icons",
     "# Quick switches can start runs that overlap. One at a time, and the set and\n"
     "# theme are read once the lock is held, so the last one to run draws what is\n"
     "# current and an older choice never lands last. hexciri-icons-set writes the\n"
     "# set's name under the same lock.\n"
     "mkdir -p \"$CURRENT\"\n"
     "exec 7>\"$CURRENT/.icons.lock\"\n"
     "flock 7\n"
     "\n"
     "SET=$(hexciri-icons-current --id)\n"
     "BUILT_IN_SET=\"$HEXCIRI_PATH/icons/$SET\"\n"
     "USER_SET=\"$HOME/.config/hexciri/icons/$SET\"\n"
     "\n"
     "scratch=$(mktemp -d \"$CURRENT/.icons.XXXXXX\")\n"
     "trap 'rm -rf \"$scratch\"' EXIT\n"
     "mkdir \"$scratch/set\" \"$scratch/out\"\n"
     "\n"
     "# Run a file command in bounded argv chunks so very large custom icon sets\n"
     "# cannot hit ARG_MAX and abort mid-sync.\n"
     "run_batched() {\n"
     "  local -a cmd=()\n"
     "  while (( $# )) && [[ $1 != \"--\" ]]; do\n"
     "    cmd+=(\"$1\")\n"
     "    shift\n"
     "  done\n"
     "  (( $# )) && shift\n"
     "  (( $# > 0 )) || return 0\n"
     "  printf '%s\\0' \"$@\" | xargs -0 -r \"${cmd[@]}\" --\n"
     "}\n",
     "# Run a file command in bounded argv chunks so very large custom icon sets\n"
     "# cannot hit ARG_MAX and abort mid-sync.\n"
     "run_batched() {\n"
     "  local -a cmd=()\n"
     "  while (( $# )) && [[ $1 != \"--\" ]]; do\n"
     "    cmd+=(\"$1\")\n"
     "    shift\n"
     "  done\n"
     "  (( $# )) && shift\n"
     "  (( $# > 0 )) || return 0\n"
     "  printf '%s\\0' \"$@\" | xargs -0 -r \"${cmd[@]}\" --\n"
     "}\n"
     "\n"
     "# Quick switches can start runs that overlap. One at a time, and the set and\n"
     "# theme are read once the lock is held, so the last one to run draws what is\n"
     "# current and an older choice never lands last. hexciri-icons-set writes the\n"
     "# set's name under the same lock.\n"
     "mkdir -p \"$CURRENT\"\n"
     "exec 7>\"$CURRENT/.icons.lock\"\n"
     "flock 7\n"
     "\n"
     "if [[ $IF_CHANGED == \"true\" && ! -d $THEME ]]; then\n"
     "  exit 0\n"
     "fi\n"
     "\n"
     "SET=$(hexciri-icons-current --id)\n"
     "BUILT_IN_SET=\"$HEXCIRI_PATH/icons/$SET\"\n"
     "USER_SET=\"$HOME/.config/hexciri/icons/$SET\"\n"
     "\n"
     "# Third-party drop-ins sit below the built-in set so a package can supply icons\n"
     "# for apps Hexciri doesn't ship without shadowing Hexciri's own drawings.\n"
     "# Original always draws nothing, so drop-ins are skipped for it.\n"
     "search_dirs=()\n"
     "if [[ $SET != \"original\" ]]; then\n"
     "  IFS=':' read -ra xdg_data_dirs <<<\"${XDG_DATA_DIRS:-/usr/local/share:/usr/share}\"\n"
     "  for (( i = ${#xdg_data_dirs[@]} - 1; i >= 0; i-- )); do\n"
     "    base=${xdg_data_dirs[$i]%/}\n"
     "    [[ $base == /* ]] || continue\n"
     "    search_dirs+=(\"$base/hexciri-icons/$SET\")\n"
     "  done\n"
     "  user_data_home=${DATA_HOME%/}\n"
     "  if [[ $user_data_home == /* ]]; then\n"
     "    search_dirs+=(\"$user_data_home/hexciri-icons/$SET\")\n"
     "  fi\n"
     "fi\n"
     "search_dirs+=(\"$BUILT_IN_SET\" \"$USER_SET\")\n",
     "theme-set-icons: hoist run_batched, drop-in search dirs",
     None),
    # Selection loop walks the search dirs in precedence order instead of
    # just built-in + user.
    ("bin/hexciri-theme-set-icons",
     "# The user's set goes over the built-in one of the same name. An icon is given\n"
     "# once, so the user's drawing replaces the built-in template of that name and\n"
     "# the other way around. A set cloned from a git repo holds whatever its author\n"
     "# pushed, so its symlinks, which point wherever they chose, are left out.\n"
     "declare -A selected=()\n"
     "for dir in \"$BUILT_IN_SET\" \"$USER_SET\"; do\n",
     "# Higher-precedence directories overwrite lower ones icon by icon, so a user's\n"
     "# drawing replaces a built-in or drop-in template of that name and the other way\n"
     "# around. A set cloned from a git repo holds whatever its author pushed, so its\n"
     "# symlinks, which point wherever they chose, are left out.\n"
     "declare -A selected=()\n"
     "for dir in \"${search_dirs[@]}\"; do\n"
     "  [[ -d $dir ]] || continue\n",
     "theme-set-icons: select from drop-in search dirs",
     None),
    # Stamp computation, --if-changed early exit, and the scratch creation
    # that moved here from above the lock.
    ("bin/hexciri-theme-set-icons",
     "run_batched cp -t \"$scratch/set\" -- \"${selected[@]}\" || exit 1\n",
     "stamp=\"\"\n"
     "if stamp_out=$(\n"
     "  set -o pipefail\n"
     "  {\n"
     "    printf 'set\\t%s\\n' \"$SET\"\n"
     "    printf 'links\\t%s\\n' \"$LINKS\"\n"
     "    if [[ -f $THEME/colors.toml ]]; then\n"
     "      printf 'colors\\n'\n"
     "      cat \"$THEME/colors.toml\" || exit 1\n"
     "      printf '\\n'\n"
     "    fi\n"
     "    if (( ${#selected[@]} > 0 )); then\n"
     "      run_batched stat -L --printf='%n\\t%s\\t%y\\n' -- \"${selected[@]}\" | LC_ALL=C sort\n"
     "    fi\n"
     "  } | sha256sum\n"
     "); then\n"
     "  stamp=${stamp_out%% *}\n"
     "fi\n"
     "\n"
     "if [[ $IF_CHANGED == \"true\" && -n $stamp && -f $CURRENT/icons.stamp && -s $CURRENT/icons.revision && $(<\"$CURRENT/icons.stamp\") == \"$stamp\" ]]; then\n"
     "  exit 0\n"
     "fi\n"
     "\n"
     "scratch=$(mktemp -d \"$CURRENT/.icons.XXXXXX\")\n"
     "trap 'rm -rf \"$scratch\"' EXIT\n"
     "mkdir \"$scratch/set\" \"$scratch/out\"\n"
     "\n"
     "run_batched cp -t \"$scratch/set\" -- \"${selected[@]}\" || exit 1\n",
     "theme-set-icons: stamp, --if-changed exit, scratch",
     None),
    # Persist the stamp next to the revision write (unit 28's two-field tail).
    ("bin/hexciri-theme-set-icons",
     "printf '%s\\t%s\\n' \"$draw_rev\" \"$links_rev\" >\"$CURRENT/icons.revision\"\n",
     "if [[ -n $stamp ]]; then\n"
     "  printf '%s\\n' \"$stamp\" >\"$scratch/icons.stamp\"\n"
     "  mv -f \"$scratch/icons.stamp\" \"$CURRENT/icons.stamp\"\n"
     "fi\n"
     "\n"
     "printf '%s\\t%s\\n' \"$draw_rev\" \"$links_rev\" >\"$CURRENT/icons.revision\"\n",
     "theme-set-icons: persist icons.stamp",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("drop-in-icons patch: %d file edits applied" % len(changed))
