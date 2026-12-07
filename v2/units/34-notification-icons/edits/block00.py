import sys

root = sys.argv[1]
changed = []

DOCS_NEW = (
    "When Qt's themed lookup misses a name, the card also checks the app library's file index, which refreshes when desktop entries change. "
    "This picks up newly installed app icons without restarting the shell, including names whose earlier lookup failed. "
    "The index contains app and device icons across installed themes and `/usr/share/pixmaps`; it is checked only when the active theme misses. "
    "Copying an icon file alone does not trigger a rescan. A missing name still falls through to the glyph or letter.\n"
)

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). A list of olds
# means: try each in order, first exact-once match wins (used for the
# docs anchor, whose sender name the rename map may have changed).
REPLACEMENTS = [
    # Icons.js: comment wording, "icon-theme names" -> "icon names".
    ("shell/plugins/notifications/Icons.js",
     "// site's names only as exact icon-theme names: a fuzzy desktop-entry match on",
     "// site's names only as exact icon names: a fuzzy desktop-entry match on",
     "Icons.js: comment wording (exact icon names)"),
    # Toast.qml: entryIcon() falls back to the app library's file index
    # when Qt's themed lookup misses.
    ("shell/plugins/notifications/Toast.qml",
     "        function entryIcon(icon) {\n"
     "          var value = String(icon || \"\")\n"
     "          return value.charAt(0) === \"/\" ? Util.fileUrl(value) : value ? Quickshell.iconPath(value, true) : \"\"\n"
     "        }",
     "        function entryIcon(icon) {\n"
     "          var value = String(icon || \"\")\n"
     "          if (value.charAt(0) === \"/\") return Util.fileUrl(value)\n"
     "          if (!value) return \"\"\n"
     "          var themed = Quickshell.iconPath(value, true)\n"
     "          if (themed) return themed\n"
     "          // Qt can keep missing an installed icon; the app library's index\n"
     "          // refreshes on app changes and keeps these icons available live.\n"
     "          var library = card.scene && card.scene.shell ? card.scene.shell.appLibrary : null\n"
     "          if (!library || !library.iconIndex || !Object.prototype.hasOwnProperty.call(library.iconIndex, value)) return \"\"\n"
     "          return library.iconSource(value)\n"
     "        }",
     "Toast.qml entryIcon(): fall back to the app library icon index"),
    # Toast.qml: themed candidates go through entryIcon() too.
    ("shell/plugins/notifications/Toast.qml",
     "            firstOf(want.themed, function(name) { return Quickshell.iconPath(name, true) }),",
     "            firstOf(want.themed, function(name) { return thumb.entryIcon(name) }),",
     "Toast.qml sources: themed candidates via entryIcon()"),
    # docs/notifications.md: document the index fallback. The rename map
    # may already have turned "Omarchy sender" into "Hexciri sender".
    ("docs/notifications.md",
     ["4. The glyph an Omarchy sender asked for, else the first letter of the source.\n",
      "4. The glyph an Hexciri sender asked for, else the first letter of the source.\n"],
     None,  # new text is built from the matched old below
     "docs/notifications.md: document the app-index fallback"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if label.startswith("docs/") and DOCS_NEW.strip().split("\n")[0] in s:
        print("%s: already present, skipping" % label)
        continue
    if new is not None and new in s:
        print("%s: already present, skipping" % label)
        continue
    olds = old if isinstance(old, list) else [old]
    matched = None
    for cand in olds:
        if s.count(cand) == 1:
            matched = cand
            break
    if matched is None:
        print("ERROR: anchor not found exactly once in %s (counts %s): %s" % (rel, [s.count(c) for c in olds], label), file=sys.stderr)
        sys.exit(1)
    replacement = (matched + "\n" + DOCS_NEW) if new is None else new
    s = s.replace(matched, replacement, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("notification-icons patch: %d file edits applied" % len(changed))
