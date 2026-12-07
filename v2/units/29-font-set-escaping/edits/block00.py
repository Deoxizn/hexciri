import sys

root = sys.argv[1]
changed = []

FONT_SET = "bin/hexciri-font-set"

HELPERS = r'''sed_escape() {
  local value="$1"
  value=${value//\\/\\\\}
  value=${value//&/\\\&}
  value=${value//\//\\/}
  printf '%s' "$value"
}

xml_escape() {
  local value="$1"
  value=${value//&/\&amp;}
  value=${value//</\&lt;}
  value=${value//>/\&gt;}
  value=${value//\"/\&quot;}
  value=${value//\'/\&apos;}
  printf '%s' "$value"
}

sed_font_name=$(sed_escape "$font_name")
quoted_font_name=${font_name//\\/\\\\}
quoted_font_name=${quoted_font_name//\"/\\\"}
quoted_sed_font_name=$(sed_escape "$quoted_font_name")'''

REPLACEMENTS = [
    (FONT_SET,
     "fi\n\nif [[ -f ~/.config/alacritty/alacritty.toml ]]; then",
     "fi\n\n" + HELPERS + "\n\nif [[ -f ~/.config/alacritty/alacritty.toml ]]; then",
     "font-set: sed_escape/xml_escape helpers"),
    (FONT_SET,
     r'''  sed -i "s/family = \".*\"/family = \"$font_name\"/g" ~/.config/alacritty/alacritty.toml''',
     r'''  sed --follow-symlinks -i "s/family = \".*\"/family = \"$quoted_sed_font_name\"/g" ~/.config/alacritty/alacritty.toml''',
     "font-set: alacritty escapes + follow-symlinks"),
    (FONT_SET,
     r'''    kitty_font_name=$(printf '%s' "$font_name" | sed 's/[\\&/]/\\&/g')
    sed --follow-symlinks -i -E "s/^[[:space:]]*font_family[[:space:]]+.*/font_family $kitty_font_name/" ~/.config/kitty/kitty.conf''',
     r'''    sed --follow-symlinks -i -E "s/^[[:space:]]*font_family[[:space:]]+.*/font_family $sed_font_name/" ~/.config/kitty/kitty.conf''',
     "font-set: kitty uses sed_font_name"),
    (FONT_SET,
     r'''  sed -i "s/font-family = \".*\"/font-family = \"$font_name\"/g" ~/.config/ghostty/config''',
     r'''  sed --follow-symlinks -i "s/font-family = \".*\"/font-family = \"$quoted_sed_font_name\"/g" ~/.config/ghostty/config''',
     "font-set: ghostty escapes + follow-symlinks"),
    (FONT_SET,
     r'''  sed -i "s/^font=.*/font=$font_name:size=$foot_size/g" ~/.config/foot/foot.ini''',
     r'''  sed --follow-symlinks -i "s/^font=.*/font=$sed_font_name:size=$foot_size/g" ~/.config/foot/foot.ini''',
     "font-set: foot escapes + follow-symlinks"),
    (FONT_SET,
     'fontconfig_file="$HOME/.config/fontconfig/fonts.conf"\nmkdir -p "$(dirname "$fontconfig_file")"',
     'fontconfig_file="$HOME/.config/fontconfig/fonts.conf"\nxml_font_name=$(xml_escape "$font_name")\nmkdir -p "$(dirname "$fontconfig_file")"',
     "font-set: xml-escaped font name for fontconfig"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

# The fontconfig <string> line occurs once upstream but TWICE in the fork
# (patch 02's second match block for the system-assigned JetBrainsMono
# Nerd Font default); both emit the chosen family, so both get escaped.
fp = root + "/" + FONT_SET
try:
    with open(fp) as f:
        s = f.read()
except FileNotFoundError:
    s = None
if s is not None:
    fc_old = "      <string>$font_name</string>"
    fc_new = "      <string>$xml_font_name</string>"
    if fc_new in s and fc_old not in s:
        print("font-set: fontconfig family already escaped, skipping")
    elif s.count(fc_old) in (1, 2):
        s = s.replace(fc_old, fc_new)
        with open(fp, "w") as f:
            f.write(s)
        changed.append("font-set: fontconfig family XML-escaped (%d block(s))" % s.count(fc_new))
    else:
        print("ERROR: fontconfig <string> anchor count %d in %s (want 1 or 2)" % (s.count(fc_old), FONT_SET), file=sys.stderr)
        sys.exit(1)

for label in changed:
    print("patched: %s" % label)
print("font-set-escaping patch: %d file edits applied" % len(changed))
