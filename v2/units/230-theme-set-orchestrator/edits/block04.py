import json
import os
import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = os.path.join(root, path)
    if not os.path.isfile(fp):
        print("ERROR: %s not in fork output, cannot apply %s" % (path, label), file=sys.stderr)
        sys.exit(1)
    with open(fp, encoding="utf-8") as f:
        s = f.read()
    if old in s:
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        with open(fp, "w", encoding="utf-8") as f:
            f.write(s.replace(old, new, 1))
        changed += 1
        print("patched: %s" % label)
        return
    if new in s:
        print("%s: already present, skipping" % label)
        return
    print("ERROR: anchor not found in %s: %s" % (fp, label), file=sys.stderr)
    sys.exit(1)


# --- nameThemeFonts: staged theme fonts folder gets a content hash + shell.toml folder token ---
edit(
    "bin/hexciri-theme-set",
    "# Generate dynamic configs\n"
    "hexciri-theme-set-templates\n",
    "# Generate dynamic configs\n"
    "hexciri-theme-set-templates\n"
    "\n"
    "# Name a staged theme's fonts folder after what is in it, and say so in\n"
    "# shell.toml. Qt keeps a font by its path for as long as the shell runs, and\n"
    "# would draw this theme's letters with an earlier one's font of the same\n"
    "# name. A theme's own shell.toml may be a link, which is replaced rather\n"
    "# than written through.\n"
    "name_theme_fonts() {\n"
    "  local dir=\"$1\" fonts=\"$1/fonts\" f hash name shell_file tmp\n"
    "  local -a files=()\n"
    "  [[ -d $fonts ]] || return 0\n"
    "  for f in \"$fonts\"/*; do\n"
    "    [[ -f $f ]] || continue\n"
    "    files+=(\"$f\")\n"
    "  done\n"
    "  (( ${#files[@]} > 0 )) || return 0\n"
    "  hash=$(cat -- \"${files[@]}\" | sha256sum) || return 1\n"
    "  name=\"fonts-${hash:0:12}\"\n"
    "  mv \"$fonts\" \"$dir/$name\" || return 1\n"
    "  shell_file=\"$dir/shell.toml\"\n"
    "  tmp=$(mktemp \"$dir/.shell.toml.XXXXXX\") || return 1\n"
    "  if [[ -f $shell_file || -L $shell_file ]]; then\n"
    "    cat \"$shell_file\" > \"$tmp\" || { rm -f \"$tmp\"; return 1; }\n"
    "    printf '\\n\\n[fonts]\\nfolder = \"%s\"\\n' \"$name\" >> \"$tmp\"\n"
    "  else\n"
    "    printf '[fonts]\\nfolder = \"%s\"\\n' \"$name\" > \"$tmp\"\n"
    "  fi\n"
    "  chmod 644 \"$tmp\"\n"
    "  mv -f \"$tmp\" \"$shell_file\" || return 1\n"
    "  if [[ -f $dir/unpacked/fontconfig.conf ]]; then\n"
    "    sed -i \"s#/theme/fonts#/theme/$name#g\" \"$dir/unpacked/fontconfig.conf\" || true\n"
    "  fi\n"
    "}\n"
    "name_theme_fonts \"$NEXT_THEME_PATH\" || { rm -rf \"$NEXT_THEME_PATH\"; exit 1; }\n",
    "hexciri-theme-set names staged fonts folder",
)

print("theme set fonts: %d edits applied" % changed)
