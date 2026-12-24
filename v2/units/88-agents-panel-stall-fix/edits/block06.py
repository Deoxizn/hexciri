import sys

root = sys.argv[1]
fp = root + "/shell/plugins/agents/collectors.py"
changed = 0


def edit(old, new, label):
    global changed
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


edit(
    '  return UsageRow(day, "opencode:" + str(session_id), provider, model, input_tokens, output_tokens, cache_read, cache_write, cost=cost)\n'
    '\n'
    '\n'
    'def scan_opencode(providers: Iterable[str], accept: Accept) -> tuple[list[UsageRow], bool]:\n',
    '  return UsageRow(day, "opencode:" + str(session_id), provider, model, input_tokens, output_tokens, cache_read, cache_write, cost=cost)\n'
    '\n'
    '\n'
    'def _opencode_slim(raw: Any) -> Any:\n'
    '  """A message\'s JSON without the text no collector reads: a user message\'s\n'
    '  `summary` holds the diff of every file its turn changed, megabytes at times,\n'
    '  and `system` a whole prompt. The scan keeps rows until it has looked up their\n'
    '  first steps, so it keeps them without these."""\n'
    '  if not isinstance(raw, (str, bytes)) or len(raw) <= 4096:\n'
    '    return raw\n'
    '  try:\n'
    '    entry = json.loads(raw)\n'
    '    if entry.get("summary") is not True:\n'
    '      entry.pop("summary", None)\n'
    '    entry.pop("system", None)\n'
    '    return json.dumps(entry)\n'
    '  except Exception:\n'
    '    # Not a message object, so no reader would take it.\n'
    '    return ""\n'
    '\n'
    '\n'
    'def scan_opencode(providers: Iterable[str], accept: Accept) -> tuple[list[UsageRow], bool]:\n',
    'collectors.py: _opencode_slim helper',
)

edit(
    r'''      # This collector's own steps and prompts, read before the first steps
      # they need, which are looked up for their sessions alone.
      own_steps = list(conn.execute(
        f"SELECT {row_id}, m.session_id, m.data, {session_created} FROM {source}"
        f" WHERE m.data LIKE '%\"role\"%:%\"assistant\"%' AND ({gate})",
        patterns,
      ))
      own_prompts = list(conn.execute(
        f"SELECT {row_id}, m.session_id, m.data, {session_created} FROM {source}"
        f" WHERE m.data LIKE '%\"role\"%:%\"user\"%' AND ({gate})",
        patterns,
      ))
''',
    r'''      # This collector's own steps and prompts, read before the first steps
      # they need, which are looked up for their sessions alone.
      own_steps, own_prompts = (
        [(message_id, session_id, _opencode_slim(raw), since) for message_id, session_id, raw, since in conn.execute(
          f"SELECT {row_id}, m.session_id, m.data, {session_created} FROM {source}"
          f" WHERE m.data LIKE '%\"role\"%:%\"{role}\"%' AND ({gate})",
          patterns,
        )]
        for role in ("assistant", "user")
      )
''',
    'collectors.py: slim scan_opencode rows as they are read',
)

with open(fp) as f:
    raw = f.read()
for needle in ("def _opencode_slim(raw: Any) -> Any:",
               "_opencode_slim(raw), since",
               'for role in ("assistant", "user")'):
    if raw.count(needle) != 1:
        print("ERROR: patched collectors.py lacks %r exactly once (%d)" % (needle, raw.count(needle)), file=sys.stderr)
        sys.exit(1)

print("collectors slim scan: %d edits applied" % changed)
