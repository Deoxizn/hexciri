#!/usr/bin/env python3
"""Unit 14 block05: Upstream #26415 — rank multi-word app matches above menu actions."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/plugins/menu/MenuModel.js', 'function termInSearchWords(term, text) {\n  var words = foldSearchText(text).split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n\nfunction descriptionTextMatches(query, text) {', 'function termInSearchWords(term, text) {\n  var words = foldSearchText(text).split(/\\s+/)\n  for (var i = 0; i < words.length; i++) {\n    if (words[i] === term) return true\n  }\n  return false\n}\n\nfunction phraseInSearchWords(needle, label) {\n  if (!needle) return false\n  var words = " " + String(label || "").replace(/\\s+/g, " ") + " "\n  return words.indexOf(" " + String(needle).replace(/\\s+/g, " ") + " ") >= 0\n}\n\nfunction descriptionTextMatches(query, text) {'),
  ('shell/plugins/menu/MenuModel.js', '  // An installed app whose name contains the query as a whole word ("zen"\n  // for Zen Browser) beats exact-labeled menu entries like Install > Zen.\n  else if (entry.kind === "app" && label.split(/\\s+/).indexOf(needle) >= 0) score = 0', '  // An installed app whose name contains the query as whole words ("zen" for\n  // Zen Browser, "grok build" for Grok Build CLI) beats exact-labeled menu\n  // entries like Install > Zen.\n  else if (entry.kind === "app" && phraseInSearchWords(needle, label)) score = 0'),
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
