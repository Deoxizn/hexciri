import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


edit('bin/hexciri-bar-text-color',
     'esac\n\n# Sample the first frame only. Without the selector a video background makes\n# ImageMagick decode the whole file and emit one value per frame, and the match\n# below then fails into the fallback colour. Let JPEG decode at about canvas size\n# and box-scale to the canvas, so a 6K or 8K photo fits the limit without a\n# second full-size resize buffer. Do not let an oversized image spill its pixel\n# cache into a memory map or /tmp (a tmpfs on Hexciri); fall back to the\n',
     'esac\n\n# Sample the first frame only. Without the selector a video background makes\n# ImageMagick decode the whole file. Let JPEG decode at about canvas size\n# and box-scale to the canvas, so a 6K or 8K photo fits the limit without a\n# second full-size resize buffer. Do not let an oversized image spill its pixel\n# cache into a memory map or /tmp (a tmpfs on Hexciri); fall back to the\n',
     'bin/hexciri-bar-text-color hunk 1')

edit('bin/hexciri-bar-text-color',
     '# glyphs; a flat block of colour or a smooth gradient is not, and text over\n# one stays legible at a low contrast, so those stay clear. Mist once speckle\n# makes up 3% of a window. A patch between the widgets counts for nothing.\nsamples=$(MAGICK_MEMORY_LIMIT=512MiB \\\n  MAGICK_MAP_LIMIT=0 \\\n  MAGICK_DISK_LIMIT=0 \\\n  MAGICK_TIME_LIMIT=5 \\\n',
     '# glyphs; a flat block of colour or a smooth gradient is not, and text over\n# one stays legible at a low contrast, so those stay clear. Mist once speckle\n# makes up 3% of a window. A patch between the widgets counts for nothing.\n[[ $widget_spans =~ ^[0-9.,-]*$ ]] || widget_spans=""\nmajor_axis=x\n[[ $position == left || $position == right ]] && major_axis=y\n\n# A 241x11 8-bit PPM fits in 32 KiB. Bound the stream before parsing in case\n# ImageMagick returns an image it did not finish sampling.\nresult=$(set -o pipefail\n  MAGICK_MEMORY_LIMIT=512MiB \\\n  MAGICK_MAP_LIMIT=0 \\\n  MAGICK_DISK_LIMIT=0 \\\n  MAGICK_TIME_LIMIT=5 \\\n',
     'bin/hexciri-bar-text-color hunk 2')

edit('bin/hexciri-bar-text-color',
     '  -scale "${screen_width}x${screen_height}^" \\\n  -gravity center -extent "${screen_width}x${screen_height}" \\\n  -gravity NorthWest -crop "$crop" +repage \\\n  -alpha off -colorspace sRGB -sample "$sample_geometry" -depth 8 -compress none ppm:- 2>/dev/null || true)\n[[ -n $samples ]] || fallback\n\n[[ $widget_spans =~ ^[0-9.,-]*$ ]] || widget_spans=""\nmajor_axis=x\n[[ $position == left || $position == right ]] && major_axis=y\n\nresult=$(awk -v fg="$text_color" -v bg="$background_color" -v spans="$widget_spans" -v major="$major_axis" \'\n  function channel(hex, start) {\n    return strtonum("0x" substr(hex, start, 2)) / 255\n  }\n',
     '  -scale "${screen_width}x${screen_height}^" \\\n  -gravity center -extent "${screen_width}x${screen_height}" \\\n  -gravity NorthWest -crop "$crop" +repage \\\n  -alpha off -colorspace sRGB -sample "$sample_geometry" -depth 8 -compress none ppm:- 2>/dev/null |\n  head -c 32768 |\n  awk -v fg="$text_color" -v bg="$background_color" -v spans="$widget_spans" -v major="$major_axis" -v size="${sample_geometry%!}" \'\n  BEGIN {\n    split(size, dimensions, "x")\n    w = dimensions[1] + 0\n    h = dimensions[2] + 0\n    n = w * h\n    expected_tokens = 4 + n * 3\n  }\n  function channel(hex, start) {\n    return strtonum("0x" substr(hex, start, 2)) / 255\n  }\n',
     'bin/hexciri-bar-text-color hunk 3')

edit('bin/hexciri-bar-text-color',
     '  {\n    sub(/#.*/, "")\n    for (i = 1; i <= NF; i++) {\n      tokens[++tok_count] = $i\n    }\n  }\n  END {\n    if (tok_count < 7 || tokens[1] != "P3") exit 1\n    w = tokens[2] + 0\n    h = tokens[3] + 0\n    maxval = tokens[4] + 0\n    n = w * h\n    if (n <= 0 || maxval <= 0 || tok_count < 4 + n * 3) exit 1\n\n    fg_lum = hex_luminance(fg)\n    bg_lum = hex_luminance(bg)\n',
     '  {\n    sub(/#.*/, "")\n    for (i = 1; i <= NF; i++) {\n      if (tok_count == 4 && (tokens[1] != "P3" || tokens[2] != w || tokens[3] != h || tokens[4] != 255)) exit 1\n      if (++tok_count > expected_tokens) exit 1\n      tokens[tok_count] = $i\n    }\n  }\n  END {\n    if (tok_count != expected_tokens) exit 1\n\n    fg_lum = hex_luminance(fg)\n    bg_lum = hex_luminance(bg)\n',
     'bin/hexciri-bar-text-color hunk 4')

edit('bin/hexciri-bar-text-color',
     '\n    for (i = 1; i <= n; i++) {\n      idx = 4 + (i - 1) * 3\n      l = rgb_luminance(tokens[idx + 1] / maxval, tokens[idx + 2] / maxval, tokens[idx + 3] / maxval)\n      fg_cr[i] = ratio(fg_lum, l)\n      bg_cr[i] = ratio(bg_lum, l)\n      fg_sum += fg_cr[i]\n',
     '\n    for (i = 1; i <= n; i++) {\n      idx = 4 + (i - 1) * 3\n      l = rgb_luminance(tokens[idx + 1] / 255, tokens[idx + 2] / 255, tokens[idx + 3] / 255)\n      fg_cr[i] = ratio(fg_lum, l)\n      bg_cr[i] = ratio(bg_lum, l)\n      fg_sum += fg_cr[i]\n',
     'bin/hexciri-bar-text-color hunk 5')

edit('bin/hexciri-bar-text-color',
     '      print best_color\n    }\n  }\n\' <<<"$samples" 2>/dev/null || true)\n\nif [[ $result == "mist" ]] || valid_hex "$result"; then\n  printf \'%s\\n\' "$result"\n',
     '      print best_color\n    }\n  }\n\' 2>/dev/null) || fallback\n\nif [[ $result == "mist" ]] || valid_hex "$result"; then\n  printf \'%s\\n\' "$result"\n',
     'bin/hexciri-bar-text-color hunk 6')

print("24164: %d edits applied" % changed)
