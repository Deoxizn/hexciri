#!/usr/bin/env python3
"""Unit 231 block22: Upstream #26344 — recognize mixed-case HTTP schemes in notification links."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

edits = [
  ('shell/plugins/notifications/Detect.js', '  return out.slice(0, Security.MAX_CODES)\n}\n\nfunction links(text) {\n  var out = [], seen = {}, m\n  var re = /(https?:\\/\\/[^\\s<>"\']+)/g\n  while ((m = re.exec(Security.bounded(text, Security.MAX_BODY))) !== null) {\n    // Trailing punctuation belongs to the sentence, not the URL.\n    var url = Security.safeHttpUrl(m[1].replace(/[.,;:!?)\\]}\'"]+$/, ""))\n    if (!url || seen[url]) continue\n    seen[url] = true\n    out.push(url)\n', '  return out.slice(0, Security.MAX_CODES)\n}\n\n// Skip sentence punctuation but keep balanced brackets and everything inside them.\nfunction bareUrl(text) {\n  var pairs = { "(": ")", "[": "]", "{": "}" }\n  var closing = [], end = 0\n  for (var i = 0; i < text.length; i++) {\n    var ch = text[i]\n    if (pairs[ch]) closing.push(pairs[ch])\n    else if (ch === closing[closing.length - 1]) closing.pop()\n    else if (/[.,;:!?)\\]}\'"]/.test(ch)) continue\n    end = i + 1\n  }\n  return text.slice(0, end)\n}\n\nfunction links(text) {\n  var out = [], seen = {}, m\n  var re = /(https?:\\/\\/[^\\s<>"\']+)/gi\n  while ((m = re.exec(Security.bounded(text, Security.MAX_BODY))) !== null) {\n    var url = Security.safeHttpUrl(bareUrl(m[1]))\n    if (!url || seen[url]) continue\n    seen[url] = true\n    out.push(url)\n'),
  ('shell/plugins/notifications/Markup.js', '// rendering only the safe subset of the body markup the spec allows.\n.pragma library\n.import "Security.js" as Security\n\nvar ALLOWED = ["b", "i", "u", "s", "em", "strong"]\n\n', '// rendering only the safe subset of the body markup the spec allows.\n.pragma library\n.import "Security.js" as Security\n.import "Detect.js" as Detect\n\nvar ALLOWED = ["b", "i", "u", "s", "em", "strong"]\n\n'),
  ('shell/plugins/notifications/Markup.js', '}\n\nfunction linkify(escaped) {\n  return escaped.replace(/(https?:\\/\\/[^\\s<]+)/g, function(url) {\n    var safe = Security.safeHttpUrl(decodeEntities(url))\n    return safe ? \'<a href="\' + safe.replace(/&/g, \'&amp;\') + \'">\' + url + \'</a>\' : url\n  })\n}\n\n', '}\n\nfunction linkify(escaped) {\n  return escaped.replace(/(https?:\\/\\/[^\\s<]+)/gi, function(url) {\n    // Trim after decoding so the semicolon in &amp; stays part of the entity.\n    var text = decodeEntities(url)\n    var link = Detect.bareUrl(text)\n    var safe = Security.safeHttpUrl(link)\n    return safe ? \'<a href="\' + escapeAll(safe) + \'">\' + escapeAll(link) + \'</a>\' + text.slice(link.length) : url\n  })\n}\n\n'),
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
