import sys

root = sys.argv[1]
changed = 0


def edit(old, new, label):
    global changed
    fp = root + "/shell/services/desktop-entries.sh"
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


# Upstream #23035: keep the untranslated GenericName/Keywords when a translation
# exists, and honor XDG_DATA_HOME + symlinked local overrides.
edit("""#   dock-click<TAB><mode><TAB><id>
#     its X-Hexciri-Dock-Click: how a dock click on the running app answers,
#     with a new window (new) or one on this workspace if any (workspace)
""",
     """#   search<TAB><terms><TAB><id>
#     base keywords and generic name that a translation may replace
#   dock-click<TAB><mode><TAB><id>
#     its X-Hexciri-Dock-Click: how a dock click on the running app answers,
#     with a new window (new) or one on this workspace if any (workspace)
""",
     "document the search line")

edit("""  done < <(find "$dir" -type f -name '*.desktop' -print0 2>/dev/null | sort -z)
""",
     """  done < <(find "$dir" -name '*.desktop' -xtype f -print0 2>/dev/null | sort -z)
""",
     "follow symlinked desktop entries")

edit("""collect_dir "$HOME/.local/share/applications"
""",
     """collect_dir "${XDG_DATA_HOME:-$HOME/.local/share}/applications"
""",
     "honor XDG_DATA_HOME")

edit("""    dock_click = ""
    if (ERRNO != "") nextfile
""",
     """    dock_click = ""
    generic = keywords = ""
    translated_generic = translated_keywords = 0
    if (ERRNO != "") nextfile
""",
     "reset base-term state per entry")

edit("""    } else if (key == "X-Hexciri-Dock-Click") {
      dock_click = value
    }
""",
     """    } else if (key == "X-Hexciri-Dock-Click") {
      dock_click = value
    } else if (key == "GenericName") {
      generic = value
    } else if (key == "Keywords") {
      keywords = value
    } else if (key ~ /^GenericName\\[/) {
      translated_generic = 1
    } else if (key ~ /^Keywords\\[/) {
      translated_keywords = 1
    }
""",
     "collect base GenericName/Keywords")

edit("""      if (dock_click != "") printf "dock-click\\t%s\\t%s\\n", dock_click, id
""",
     """      if (dock_click != "") printf "dock-click\\t%s\\t%s\\n", dock_click, id
      if (!hidden && (translated_generic || translated_keywords)) {
        terms = (translated_generic ? generic : "") " " (translated_keywords ? keywords : "")
        gsub(/[;[:space:]]+/, " ", terms)
        gsub(/^ | $/, "", terms)
        if (terms != "") printf "search\\t%s\\t%s\\n", terms, id
      }
""",
     "emit base search terms")

print("desktop entry search terms: %d edits applied" % changed)
