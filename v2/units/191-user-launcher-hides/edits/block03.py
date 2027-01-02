#!/usr/bin/env python3
"""Unit 191 block03: Upstream #26249 — match localized app names by initials."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/services/AppSearch.js', '}\n\nfunction words(value) {\n  var values = wordText(value).split(/[^a-z0-9]+/)\n  var result = []\n  for (var i = 0; i < values.length; i++) {\n    if (values[i]) result.push(values[i])\n  }\n  return result\n}\n\nfunction entryAcronym(entry) {\n', '}\n\nfunction words(value) {\n  // wordText lowercases the input, so letters like ü and т have an uppercase form.\n  return wordText(value)\n    .replace(/[^a-z0-9\\s]/g, function(ch) { return ch.toUpperCase() !== ch ? ch : " " })\n    .split(/\\s+/)\n    .filter(Boolean)\n}\n\nfunction entryAcronym(entry) {\n'),
]

changed = 0
for rel, old, new in edits:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if old not in raw and new in raw:
        continue
    if raw.count(old) != 1:
        raise SystemExit(f"{rel}: expected 1 match, got {raw.count(old)}")
    p.write_text(raw.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {rel}")

if changed:
    print(f"{Path(__file__).name}: {changed} edit(s) applied")
else:
    print(f"{Path(__file__).name}: already present, skipping")
