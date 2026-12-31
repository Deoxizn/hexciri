#!/usr/bin/env python3
"""Unit 28 block09: Upstream #26039 — regenerate empty and missing theme picker thumbnails."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])
p = fork / "bin/hexciri-menu-images"
raw = p.read_text(encoding="utf-8")

sentinel = "load_cached_rows()"
if sentinel in raw:
    print("bin/hexciri-menu-images: already patched (#26039), skipping")
    sys.exit(0)

pairs = [
    (
        'if [[ -f $rows_cache_file && -f $rows_fast_signature_file ]] && cmp -s "$rows_fast_signature_file" <(printf \'%s\' "$rows_fast_signature"); then\n'
        '  rows=$(<"$rows_cache_file")\n',
        '# Both signatures describe the sources. A cached thumbnail can disappear or\n'
        '# be truncated without changing either signature.\n'
        'load_cached_rows() {\n'
        '  local cached image thumbnail\n'
        '  cached=$(<"$rows_cache_file") || return 1\n'
        '  [[ -z $cached ]] && return 0\n\n'
        '  while IFS=$\'\\t\' read -r image thumbnail; do\n'
        '    [[ -f $thumbnail && -s $thumbnail ]] || return 1\n'
        '  done <<<"$cached"\n'
        '  rows="$cached"\n'
        '}\n\n'
        'if [[ -f $rows_cache_file && -f $rows_fast_signature_file ]] && \\\n'
        '   cmp -s "$rows_fast_signature_file" <(printf \'%s\' "$rows_fast_signature") && load_cached_rows; then\n',
    ),
    (
        '  [[ -f $thumbnail ]] && return\n',
        '  [[ -f $thumbnail && -s $thumbnail ]] && return\n',
    ),
    (
        '  if [[ ! -f $thumbnail ]]; then\n',
        '  if [[ ! -f $thumbnail || ! -s $thumbnail ]]; then\n',
    ),
    (
        'if [[ $rows_cache_hit != true && -f $rows_cache_file && -f $rows_signature_file ]] && cmp -s "$rows_signature_file" <(printf \'%s\' "$rows_signature"); then\n'
        '  rows=$(<"$rows_cache_file")\n',
        'if [[ $rows_cache_hit != true && -f $rows_cache_file && -f $rows_signature_file ]] && \\\n'
        '   cmp -s "$rows_signature_file" <(printf \'%s\' "$rows_signature") && load_cached_rows; then\n',
    ),
    (
        '      if [[ ! -e $row_thumbnail ]]; then\n',
        '      if [[ ! -e $row_thumbnail || ( $row_thumbnail != "$row_image" && ! -s $row_thumbnail ) ]]; then\n',
    ),
]

for old, new in pairs:
    if raw.count(old) != 1:
        raise SystemExit(f"hexciri-menu-images: expected 1 match, got {raw.count(old)}:\n{old}")
    raw = raw.replace(old, new, 1)

p.write_text(raw, encoding="utf-8")
print("patched: bin/hexciri-menu-images (#26039)")
