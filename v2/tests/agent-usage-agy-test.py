#!/usr/bin/env python3
"""Tests for hexciri-agent-usage-agy CLI fallback, session status, and model reporting."""

import json
import os
import sqlite3
import subprocess
import sys
import tempfile
from pathlib import Path


def make_summaries_db(agy_dir: Path, rows: list[tuple[str, str, int, int]]) -> None:
  db = agy_dir / "conversation_summaries.db"
  db.unlink(missing_ok=True)
  conn = sqlite3.connect(db)
  try:
    conn.execute(
      "CREATE TABLE conversation_summaries ("
      "conversation_id TEXT, last_modified_time TEXT, status TEXT, "
      "not_fully_idle INTEGER, killed INTEGER)"
    )
    for cid, status, not_idle, killed in rows:
      conn.execute(
        "INSERT INTO conversation_summaries VALUES (?, ?, ?, ?, ?)",
        (cid, "2026-12-30 15:00:00+00:00", status, not_idle, killed),
      )
    conn.commit()
  finally:
    conn.close()


def write_transcript(agy_dir: Path, cid: str, model: str) -> None:
  log = agy_dir / "brain" / cid / ".system_generated" / "logs" / "transcript.jsonl"
  log.parent.mkdir(parents=True, exist_ok=True)
  step = {
    "created_at": "2026-12-30T15:00:00Z",
    "model": model,
    "input_tokens": 1000,
    "output_tokens": 200,
    "cache_read_tokens": 500,
    "cache_write_tokens": 0,
  }
  log.write_text(json.dumps(step) + "\n", encoding="utf-8")


def write_stub_agy(bin_dir: Path, mode_file: Path) -> None:
  stub = bin_dir / "agy"
  stub.write_text(
    f"""#!/usr/bin/env python3
import json, sys
from pathlib import Path
mode = Path({str(mode_file)!r}).read_text().strip()
if sys.argv[1:] == ["usage", "--json"]:
  if mode == "ok":
    print(json.dumps({{
      "status": "SUCCESS",
      "command": {{
        "name": "usage",
        "data": {{
          "groups": [{{
            "name": "Gemini Models",
            "buckets": [
              {{"id": "gemini-weekly", "name": "Weekly Limit Remaining", "window": "weekly", "remaining_fraction": 0.90, "reset_time": "2027-01-06T00:00:00Z"}},
              {{"id": "gemini-5h", "name": "Five Hour Limit Remaining", "window": "5h", "remaining_fraction": 0.75, "reset_time": "2026-12-30T20:00:00Z"}}
            ]
          }}]
        }}
      }}
    }}))
    sys.exit(0)
  sys.exit(1)
sys.exit(1)
""",
    encoding="utf-8",
  )
  stub.chmod(0o755)


def write_stub_secret_tool(bin_dir: Path) -> None:
  stub = bin_dir / "secret-tool"
  stub.write_text("#!/bin/sh\nexit 1\n", encoding="utf-8")
  stub.chmod(0o755)


def run_collector(hexciri_path: Path, agy_dir: Path, cache_dir: Path, bin_dir: Path, *args: str) -> dict:
  env = os.environ.copy()
  env.update({
    "HEXCIRI_PATH": str(hexciri_path),
    "AGY_DIR": str(agy_dir),
    "HOME": str(cache_dir.parent),
    "XDG_CACHE_HOME": str(cache_dir),
    "XDG_CONFIG_HOME": str(cache_dir.parent / "cfg"),
    "XDG_DATA_HOME": str(cache_dir.parent / "data"),
    "XDG_STATE_HOME": str(cache_dir.parent / "state"),
    "PATH": f"{bin_dir}:/usr/bin:/bin",
  })
  proc = subprocess.run(
    [sys.executable, str(hexciri_path / "bin" / "hexciri-agent-usage-agy"), *args],
    env=env, capture_output=True, text=True, check=True, timeout=15,
  )
  return json.loads(proc.stdout)


def main() -> int:
  hexciri_path = Path(sys.argv[1] if len(sys.argv) > 1 else "/usr/share/hexciri").resolve()
  with tempfile.TemporaryDirectory(prefix="hexciri-agy-test-") as tmp:
    root = Path(tmp)
    bin_dir = root / "bin"
    agy_dir = root / "agy"
    cache_dir = root / "cache"
    bin_dir.mkdir()
    agy_dir.mkdir()
    cache_dir.mkdir()
    mode_file = root / "mode"
    write_stub_agy(bin_dir, mode_file)
    write_stub_secret_tool(bin_dir)

    # 1. Live `agy usage --json` + active session + model reporting.
    mode_file.write_text("ok")
    make_summaries_db(agy_dir, [
      ("c1", "CASCADE_RUN_STATUS_RUNNING", 1, 0),
      ("c2", "CASCADE_RUN_STATUS_IDLE", 0, 0),
      ("c3", "CASCADE_RUN_STATUS_RUNNING", 1, 1),
    ])
    write_transcript(agy_dir, "c1", "gemini-helium-high")
    rec = run_collector(hexciri_path, agy_dir, cache_dir, bin_dir, "--force")
    assert rec["id"] == "agy", rec
    assert rec["name"] == "Antigravity", rec
    assert rec["ready"] is True, rec
    assert rec["tierLabel"] == "", rec
    assert rec["usageStatusText"] == "", rec
    assert rec["limitsStale"] is False, rec
    assert len(rec["limits"]) == 2, rec
    by_title = {lim["title"]: lim for lim in rec["limits"]}
    assert by_title["Session"]["percent"] == 0.25, by_title
    assert by_title["Weekly"]["percent"] == 0.1, by_title
    assert rec["sessionStatus"] == "active", rec
    assert rec["activeSessions"] == 1, rec
    assert rec["currentModel"] == "gemini-helium-high", rec

    # 2. Failed forced refresh keeps cached limits marked stale (no fake zeros).
    mode_file.write_text("fail")
    rec_stale = run_collector(hexciri_path, agy_dir, cache_dir, bin_dir, "--force")
    assert len(rec_stale["limits"]) == 2, rec_stale
    assert rec_stale["limitsStale"] is True, rec_stale
    assert rec_stale["retryAdvised"] is True, rec_stale

    # 3. Idle sessions reported accurately.
    make_summaries_db(agy_dir, [("c2", "CASCADE_RUN_STATUS_IDLE", 0, 0)])
    rec_idle = run_collector(hexciri_path, agy_dir, cache_dir, bin_dir)
    assert rec_idle["sessionStatus"] == "idle", rec_idle
    assert rec_idle["activeSessions"] == 0, rec_idle

    # 4. No DB, no transcripts, no cache, failing `agy usage --json` -> unknown / unavailable, no fake numbers.
    empty_agy = root / "empty-agy"
    empty_cache = root / "empty-cache"
    empty_agy.mkdir()
    empty_cache.mkdir()
    rec_empty = run_collector(hexciri_path, empty_agy, empty_cache, bin_dir, "--force")
    assert rec_empty["name"] == "Antigravity", rec_empty
    assert rec_empty["limits"] == [], rec_empty
    assert rec_empty["limitsStale"] is False, rec_empty
    assert rec_empty["usageStatusText"] == "Limits unavailable", rec_empty
    assert rec_empty["sessionStatus"] == "unknown", rec_empty
    assert rec_empty["activeSessions"] == 0, rec_empty
    assert rec_empty["currentModel"] == "", rec_empty

    # 5. Verify no stale "Gemini" UI labels remain in agents plugin/account scripts
    # (genuine Gemini model/pool/path/keyring names are allowed).
    checks = {
      hexciri_path / "shell" / "plugins" / "agents" / "Panel.qml": [
        'providerName: "Gemini"',
        "Gemini's code",
      ],
      hexciri_path / "bin" / "hexciri-agent-usage-agy": [
        'AGENT_NAME = "Gemini"',
        '"Gemini limits unavailable"',
      ],
      hexciri_path / "bin" / "hexciri-agent-account-add": [
        'name="Gemini"',
        "Gemini's page",
      ],
      hexciri_path / "bin" / "hexciri-agent-account-remove": [
        'name="Gemini"',
        "Gemini's sign-in",
      ],
    }
    for fp, forbidden in checks.items():
      if not fp.is_file():
        continue
      text = fp.read_text(encoding="utf-8")
      for needle in forbidden:
        assert needle not in text, f"stale label {needle!r} found in {fp}"
    panel = hexciri_path / "shell" / "plugins" / "agents" / "Panel.qml"
    if panel.is_file():
      assert '{ providerId: "agy", providerName: "Antigravity", group: "subscription" }' in panel.read_text(encoding="utf-8")

  print("agent-usage-agy tests passed")
  return 0


if __name__ == "__main__":
  sys.exit(main())
