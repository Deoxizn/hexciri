#!/usr/bin/env python3
"""Focused fixture test for the opencode scan memory fix in unit 88
(upstream omarchy #24408): scan_opencode slims message JSON over 4 KB as it
is read, dropping summary (unless true) and system before keeping rows.

Cases: summary/system stripped above 4 KB, summary true kept for compaction,
small and damaged rows unchanged/ignored, and a 30-turn database with 1 MB
file diffs stays under 15 MB peak traced memory while booking all 30 prompts.

Run: python3 v2/tests/agent-usage-opencode-slim-test.py
Override the source copy with HEXCIRI_COLLECTORS=/path/to/collectors.py.
"""
import importlib.util
import json
import os
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import time
import tracemalloc
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
UNIT_EDIT = ROOT / "v2" / "units" / "88-agents-panel-stall-fix" / "edits" / "block06.py"
SOURCE = Path(os.environ.get(
  "HEXCIRI_COLLECTORS",
  "/usr/share/hexciri/shell/plugins/agents/collectors.py",
))

fail = 0


def check(description, condition, detail=""):
  global fail
  if condition:
    print("ok: " + description)
    return
  print("FAIL: " + description + (": " + detail if detail else ""))
  fail = 1


if not SOURCE.is_file():
  print("ERROR: collectors.py not found: %s" % SOURCE, file=sys.stderr)
  sys.exit(1)
if not UNIT_EDIT.is_file():
  print("ERROR: unit edit not found: %s" % UNIT_EDIT, file=sys.stderr)
  sys.exit(1)

tmp = Path(tempfile.mkdtemp(prefix="hexciri-agent-usage-slim-"))
try:
  target = tmp / "shell" / "plugins" / "agents" / "collectors.py"
  target.parent.mkdir(parents=True)
  shutil.copy2(SOURCE, target)
  proc = subprocess.run([sys.executable, str(UNIT_EDIT), str(tmp)], capture_output=True, text=True)
  check(
    "unit 88 edit applies to collectors.py",
    proc.returncode == 0,
    (proc.stdout + proc.stderr).strip(),
  )

  sys.dont_write_bytecode = True
  spec = importlib.util.spec_from_file_location("hexciri_test_collectors", target)
  collectors = importlib.util.module_from_spec(spec)
  spec.loader.exec_module(collectors)

  check("collectors.py exposes _opencode_slim", hasattr(collectors, "_opencode_slim"))
  if hasattr(collectors, "_opencode_slim"):
    slim = collectors._opencode_slim
    big = {
      "role": "user",
      "summary": {"diffs": [{"file": "big.txt", "patch": "+" * 10000}]},
      "system": "s" * 10000,
      "keep": 7,
    }
    slimmed = json.loads(slim(json.dumps(big)))
    check(
      "large summary and system fields are dropped",
      "summary" not in slimmed and "system" not in slimmed and slimmed.get("keep") == 7,
      json.dumps(slimmed),
    )
    compacted = {
      "role": "assistant",
      "summary": True,
      "system": "s" * 10000,
      "keep": 8,
    }
    slimmed = json.loads(slim(json.dumps(compacted)))
    check(
      "summary true is kept for compaction while system is dropped",
      slimmed.get("summary") is True and "system" not in slimmed and slimmed.get("keep") == 8,
      json.dumps(slimmed),
    )
    small = json.dumps({"role": "user", "summary": {"diffs": []}})
    check("small messages stay untouched", slim(small) == small)
    check("large invalid JSON is discarded", slim("x" * 5000) == "")
    check("non-text values stay untouched", slim(123) == 123)

  work = tmp / "work"
  home = work / "home"
  home.mkdir(parents=True)
  os.environ["HOME"] = str(home)
  os.environ["XDG_CACHE_HOME"] = str(work / "cache")
  os.environ["XDG_DATA_HOME"] = str(home / ".local" / "share")
  for name in ("PI_CODING_AGENT_DIR", "PI_CODING_AGENT_SESSION_DIR", "OPENCODE_DB"):
    os.environ.pop(name, None)

  now_ms = int(time.time() * 1000) - 1000
  diffs_db = work / "diffs.db"
  conn = sqlite3.connect(diffs_db)
  conn.execute("CREATE TABLE message (id text PRIMARY KEY, session_id text NOT NULL, data text NOT NULL)")
  diff = {"file": "big.txt", "patch": "+" * 1_000_000, "additions": 1, "deletions": 0}
  for turn in range(30):
    conn.executemany("INSERT INTO message VALUES (?, 'ses_diffs', ?)", [
      (f"u{turn}", json.dumps({
        "role": "user",
        "time": {"created": now_ms},
        "model": {"providerID": "demo", "modelID": "m"},
        "summary": {"diffs": [diff]},
      })),
      (f"a{turn}", json.dumps({
        "role": "assistant",
        "parentID": f"u{turn}",
        "providerID": "demo",
        "modelID": "m",
        "time": {"created": now_ms},
        "tokens": {"input": 1},
      })),
    ])
  conn.commit()
  conn.close()

  accept_demo = lambda provider, model, entry: provider == "demo"  # noqa: E731
  os.environ["OPENCODE_DB"] = str(diffs_db)
  tracemalloc.start()
  rows, complete = collectors.scan_opencode(["demo"], accept_demo)
  peak = tracemalloc.get_traced_memory()[1]
  tracemalloc.stop()
  os.environ.pop("OPENCODE_DB", None)

  prompts = sum(row.prompts for row in rows)
  check(
    "scanning opencode does not hold every message's file diffs in memory",
    complete and prompts == 30 and peak < 15_000_000,
    f"{prompts} prompts, {peak} bytes",
  )
finally:
  shutil.rmtree(tmp, ignore_errors=True)

sys.exit(fail)
