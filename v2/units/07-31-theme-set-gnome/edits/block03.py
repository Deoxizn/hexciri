import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-theme-set-templates"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #19467: a palette key that exists but is empty resolved to an empty
# string instead of falling back, which broke gradients.
edit("""  if [[ -n ${THEME_COLORS[$ref]+_} ]]; then
    REPLY="${THEME_COLORS[$ref]}"
  elif [[ -n $fallback && -n ${THEME_COLORS[$fallback]+_} ]]; then
""",
     """  if [[ -n $ref && -n ${THEME_COLORS[$ref]:-} ]]; then
    REPLY="${THEME_COLORS[$ref]}"
  elif [[ -n $fallback && -n ${THEME_COLORS[$fallback]:-} ]]; then
""",
     "resolve_theme_ref treats an empty color as missing")

edit("""  trim "$1"
  if [[ -n ${THEME_COLORS[$REPLY]+_} ]]; then
    REPLY="${THEME_COLORS[$REPLY]}"
  fi
""",
     """  trim "$1"
  [[ -n $REPLY ]] || return
  if [[ -n ${THEME_COLORS[$REPLY]:-} ]]; then
    REPLY="${THEME_COLORS[$REPLY]}"
  fi
""",
     "resolve_gradient_color ignores an empty name or color")

print("empty theme colors: %d edits applied" % changed)
