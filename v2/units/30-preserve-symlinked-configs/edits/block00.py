import sys

root = sys.argv[1]
changed = []

TEXT_SIZE = "bin/hexciri-display-text-size"
GLASS = "bin/hexciri-theme-set-glass"
RETROARCH = "bin/hexciri-install-gaming-retroarch"
SUNSHINE = "bin/hexciri-remove-service-sunshine"

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # set_base_size: awk becomes the if condition, mv becomes cat-through.
    (TEXT_SIZE,
     '  awk -v val="$size" \'',
     '  if awk -v val="$size" \'',
     "text-size: set_base_size awk guards the write"),
    (TEXT_SIZE,
     '    }\n  \' "$shell_config" >"$tmp"\n  mv "$tmp" "$shell_config"\n}',
     '    }\n  \' "$shell_config" >"$tmp"; then\n    cat "$tmp" >"$shell_config"\n  fi\n\n  rm -f "$tmp"\n}',
     "text-size: set_base_size writes through the symlink"),
    # reset_base_size: same shape; the awk body (not the bare `awk '` line,
    # which current_base_size also has) makes the anchor unique.
    (TEXT_SIZE,
     r'''  awk '
    /^[[:space:]]*\[/ { in_font = ($0 ~ /^[[:space:]]*\[font\]([[:space:]]|$)/) }
    in_font && /^[[:space:]]*base-size[[:space:]]*=/ { next }
    { print }''',
     r'''  if awk '
    /^[[:space:]]*\[/ { in_font = ($0 ~ /^[[:space:]]*\[font\]([[:space:]]|$)/) }
    in_font && /^[[:space:]]*base-size[[:space:]]*=/ { next }
    { print }''',
     "text-size: reset_base_size awk guards the write"),
    (TEXT_SIZE,
     '    { print }\n  \' "$shell_config" >"$tmp"\n  mv "$tmp" "$shell_config"\n}',
     '    { print }\n  \' "$shell_config" >"$tmp"; then\n    cat "$tmp" >"$shell_config"\n  fi\n\n  rm -f "$tmp"\n}',
     "text-size: reset_base_size writes through the symlink"),
    # Terminal size seds (kitty already had --follow-symlinks at the pin).
    (TEXT_SIZE,
     '    sed -i -E "s/^size[[:space:]]*=.*/size = $pt/" ~/.config/alacritty/alacritty.toml',
     '    sed --follow-symlinks -i -E "s/^size[[:space:]]*=.*/size = $pt/" ~/.config/alacritty/alacritty.toml',
     "text-size: alacritty size follows symlinks"),
    (TEXT_SIZE,
     '    sed -i -E "s/^font-size = .*/font-size = $pt/" ~/.config/ghostty/config',
     '    sed --follow-symlinks -i -E "s/^font-size = .*/font-size = $pt/" ~/.config/ghostty/config',
     "text-size: ghostty size follows symlinks"),
    (TEXT_SIZE,
     r'''    sed -i -E "s/(:size=)[0-9.]+/\1$pt/" ~/.config/foot/foot.ini''',
     r'''    sed --follow-symlinks -i -E "s/(:size=)[0-9.]+/\1$pt/" ~/.config/foot/foot.ini''',
     "text-size: foot size follows symlinks"),
    # Glass: both sed sites (remove_block + glass section insert).
    (GLASS,
     '  sed -i "/^$begin/,/^$end\$/d" "$file" || return 1',
     '  sed --follow-symlinks -i "/^$begin/,/^$end\$/d" "$file" || return 1',
     "glass: remove_block follows symlinks"),
    (GLASS,
     '    sed -i -E "0,/$header/{/$header/r $block',
     '    sed --follow-symlinks -i -E "0,/$header/{/$header/r $block',
     "glass: section insert follows symlinks"),
    # RetroArch: set_cfg writes through a symlinked retroarch.cfg.
    (RETROARCH,
     r'''    sed -i "s|^$key = .*|$key = \"$value\"|" "$CFG"''',
     r'''    sed --follow-symlinks -i "s|^$key = .*|$key = \"$value\"|" "$CFG"''',
     "retroarch: set_cfg follows symlinks"),
    # Sunshine: hyprland autostart removal writes through the link.
    (SUNSHINE,
     r'''    sed -i "\|^$HYPR_AUTOSTART_ENTRY$|d" "$HYPR_AUTOSTART_FILE"''',
     r'''    sed --follow-symlinks -i "\|^$HYPR_AUTOSTART_ENTRY$|d" "$HYPR_AUTOSTART_FILE"''',
     "sunshine: autostart removal follows symlinks"),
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

for label in changed:
    print("patched: %s" % label)
print("preserve-symlinked-configs patch: %d file edits applied" % len(changed))
