#!/usr/bin/env python3
"""Unit 57 block44: Upstream #26342 — match quoted terminal app IDs in dock entries."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/plugins/dock/DockModel.js', '  var list = entries || []\n  var flag = "--app-id=" + id\n  for (var i = 0; i < list.length; i++) {\n    var words = String(list[i].execString || "").split(/\\s+/)\n    if (words.indexOf(flag) >= 0) return list[i].id\n  }\n', '  var list = entries || []\n  var flag = "--app-id=" + id\n  for (var i = 0; i < list.length; i++) {\n    // A quoted --app-id argument still has its quotes in the raw Exec line.\n    if ((list[i].command || []).indexOf(flag) >= 0) return list[i].id\n    var words = String(list[i].execString || "").split(/\\s+/)\n    if (words.indexOf(flag) >= 0) return list[i].id\n  }\n'),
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
