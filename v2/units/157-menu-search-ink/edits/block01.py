import sys

root = sys.argv[1]
fp = root + "/shell/plugins/menu/Menu.qml"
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


# Upstream #23295: read the active power profile and the list in one call,
# and re-run the provider whenever the submenu opens.
edit(r'''      script: "current=$(powerprofilesctl get 2>/dev/null); hexciri-powerprofiles-list 2>/dev/null | while read -r p; do [[ -z $p ]] && continue; printf '%s\\t%s\\t%s\\n' \"$p\" \"$p\" \"$current\"; done",
      icon: "\udb81\udc0b",
''',
     r'''      script: "profiles=(); current=\"\"; while IFS=$'\\t' read -r p a; do [[ -n $p ]] || continue; profiles+=(\"$p\"); [[ $a == 1 ]] && current=$p; done < <(hexciri-powerprofiles-list --active-state 2>/dev/null); for p in \"${profiles[@]}\"; do printf '%s\\t%s\\t%s\\n' \"$p\" \"$p\" \"$current\"; done",
      icon: "\udb81\udc0b",
      volatile: true,
''',
     'Menu.qml: power-profiles provider uses --active-state and volatile')

print("23295 menu power provider: %d edits applied" % changed)
