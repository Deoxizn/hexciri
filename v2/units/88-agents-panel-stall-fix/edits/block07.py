import sys
from pathlib import Path

root = Path(sys.argv[1])
changed = 0


def edit(rel, old, new, label):
    global changed
    fp = root / rel
    if not fp.is_file():
        print(f"WARN: {rel} not in fork output, skipping ({label})")
        return
    s = fp.read_text(encoding="utf-8")
    if old not in s and new in s:
        print(f"{label}: already present, skipping")
        return
    count = s.count(old)
    if count != 1:
        print(f"ERROR: anchor not found exactly once in {fp} (count {count}): {label}", file=sys.stderr)
        sys.exit(1)
    fp.write_text(s.replace(old, new, 1), encoding="utf-8")
    changed += 1
    print(f"patched: {label}")


AGY = "bin/hexciri-agent-usage-agy"
MAIN = "shell/plugins/agents/Main.qml"
PANEL = "shell/plugins/agents/Panel.qml"

# 1. Name the agy entry "Antigravity" (keeping id="agy" for compatibility with
# default-agent, manifest.json, order.json, and assets/agy.svg).
edit(
    AGY,
    'AGENT_NAME = "Gemini"\n',
    'AGENT_NAME = "Antigravity"\n',
    "agy collector: rename display name to Antigravity",
)

# 2. Fall back to `agy usage --json` when no keyring/token-file/omp/pi/opencode
# sign-in answers, so Antigravity CLI installs with their own auth still show
# real 5-hour and weekly quota limits. Reuse LimitsCache and extract_limits().
edit(
    AGY,
    """def collect_limits(entries, force):
  result = {"limits": [], "tierLabel": "", "accountName": "", "usageStatusText": "", "authHelpText": "", "live": False, "fetchedAtMs": 0, "retryAdvised": False}
  now = time.time()
  # Each harness refreshes its own token while it runs, so the one lapsing
  # last was refreshed most recently. A token of unknown expiry comes after
  # those, since only Google can say whether it still holds, and a lapsed
  # one last.
  ordered = sorted(entries, key=lambda e: (not token_fresh(e, now), -e["expiresAt"]))
  fresh = [e for e in ordered if token_fresh(e, now)]
  lead = next(iter(fresh or [e for e in ordered if e["accessToken"]] or ordered), None)
  omp = shutil.which("omp") if any(e["source"] == "omp" for e in entries) else None
  omp_entries = [e for e in ordered if e["source"] == "omp"] if omp else []
""",
    """def agy_cli_usage(agy):
  try:
    output = subprocess.run(
      [agy, "usage", "--json"],
      stdin=subprocess.DEVNULL, capture_output=True, text=True, timeout=20, check=True,
    ).stdout
    payload = json.loads(output)
  except (OSError, ValueError, subprocess.SubprocessError):
    return None
  if not isinstance(payload, dict) or str(payload.get("status") or "").upper() != "SUCCESS":
    return None
  command = payload.get("command") if isinstance(payload.get("command"), dict) else {}
  data = command.get("data") if isinstance(command.get("data"), dict) else {}
  raw_groups = data.get("groups")
  if not isinstance(raw_groups, list):
    return None
  groups = []
  for group in raw_groups:
    if not isinstance(group, dict):
      continue
    raw_buckets = group.get("buckets")
    if not isinstance(raw_buckets, list):
      return None
    buckets = []
    for bucket in raw_buckets:
      if not isinstance(bucket, dict):
        continue
      normalized = dict(bucket)
      if "displayName" not in normalized and "name" in normalized:
        normalized["displayName"] = normalized["name"]
      if "bucketId" not in normalized and "id" in normalized:
        normalized["bucketId"] = normalized["id"]
      buckets.append(normalized)
    groups.append({
      "displayName": group.get("displayName") or group.get("name") or "",
      "buckets": buckets,
    })
  return extract_limits({"groups": groups})


def agy_cli_answer(agy, force):
  if not agy:
    return None
  cache = LimitsCache(AGENT_ID, "agy-cli")
  if cache.fresh(force, allow_empty=True):
    return {
      "limits": cache.limits,
      "tierLabel": str(cache.data.get("tierLabel") or ""),
      "accountName": "",
      "usageStatusText": "",
      "authHelpText": "",
      "live": True,
      "fetchedAtMs": cache.fetched_at,
      "retryAdvised": False,
    }
  limits = agy_cli_usage(agy)
  if limits is not None:
    fetched = cache.save(limits, tierLabel="")
    return {
      "limits": limits,
      "tierLabel": "",
      "accountName": "",
      "usageStatusText": "",
      "authHelpText": "",
      "live": True,
      "fetchedAtMs": fetched,
      "retryAdvised": False,
    }
  return {
    "limits": cache.limits,
    "tierLabel": str(cache.data.get("tierLabel") or ""),
    "accountName": "",
    "usageStatusText": "" if cache.limits else "Limits unavailable",
    "authHelpText": "Couldn't read quota from `agy usage --json`. Retrying shortly.",
    "live": False,
    "fetchedAtMs": cache.fetched_at,
    "retryAdvised": True,
  }


def collect_limits(entries, force):
  result = {"limits": [], "tierLabel": "", "accountName": "", "usageStatusText": "", "authHelpText": "", "live": False, "fetchedAtMs": 0, "retryAdvised": False}
  now = time.time()
  # Each harness refreshes its own token while it runs, so the one lapsing
  # last was refreshed most recently. A token of unknown expiry comes after
  # those, since only Google can say whether it still holds, and a lapsed
  # one last.
  ordered = sorted(entries, key=lambda e: (not token_fresh(e, now), -e["expiresAt"]))
  fresh = [e for e in ordered if token_fresh(e, now)]
  lead = next(iter(fresh or [e for e in ordered if e["accessToken"]] or ordered), None)
  agy_cli = shutil.which("agy")
  omp = shutil.which("omp") if any(e["source"] == "omp" for e in entries) else None
  omp_entries = [e for e in ordered if e["source"] == "omp"] if omp else []
""",
    "agy collector: add agy_cli_usage and agy_cli_answer helpers",
)

edit(
    AGY,
    """  keep(lead)
  if not lead or not lead["accessToken"]:
    result.update(usageStatusText="Waiting for auth", authHelpText=AUTH_HELP)
    return result
""",
    """  keep(lead)
  if not lead or not lead["accessToken"]:
    cli_answer = agy_cli_answer(agy_cli, force)
    if cli_answer is not None:
      return cli_answer
    result.update(usageStatusText="Waiting for auth", authHelpText=AUTH_HELP)
    return result
""",
    "agy collector: use agy usage --json when no token store has auth",
)

edit(
    AGY,
    """  if refused:
    keep(refused[0])
    result.update(usageStatusText="Sign-in expired", authHelpText=refused_help(refused[0]))
    return result
""",
    """  cli_answer = agy_cli_answer(agy_cli, force)
  if cli_answer is not None and (cli_answer["live"] or not result["limits"]):
    return cli_answer

  if refused:
    keep(refused[0])
    result.update(usageStatusText="Sign-in expired", authHelpText=refused_help(refused[0]))
    return result
""",
    "agy collector: fall back to agy usage --json after refused/lapsed tokens",
)

# 3. Expose real sessionStatus / activeSessions / currentModel from agy's own
# conversation_summaries.db and local transcript stats (never fake numbers).
edit(
    AGY,
    """def main():
  parser = argparse.ArgumentParser()
  parser.add_argument("--force", action="store_true")
  parser.add_argument("--limits-only", action="store_true")
  args = parser.parse_args()

  stats = cached_local_stats(app_root(), scan_max_age(args.force, args.limits_only))

  # Nobody signed in to Antigravity here and no local history: no limits and
  # no plan, and the panel skips the record.
  entries = logins()
  ready = bool(entries) or bool(stats.get("hasLocalStats"))
""",
    """def session_status(root):
  summaries = root / "conversation_summaries.db"
  if not summaries.is_file():
    return "unknown", 0
  try:
    conn = sqlite3.connect(summaries.resolve().as_uri() + "?mode=ro", uri=True, timeout=2)
    try:
      columns = {row[1] for row in conn.execute("PRAGMA table_info(conversation_summaries)")}
      if "status" not in columns:
        return "unknown", 0
      has_idle = "not_fully_idle" in columns
      has_killed = "killed" in columns
      select_idle = "not_fully_idle" if has_idle else "0"
      where = " WHERE COALESCE(killed, 0) = 0" if has_killed else ""
      rows = conn.execute(f"SELECT status, {select_idle} FROM conversation_summaries{where}").fetchall()
    finally:
      conn.close()
  except sqlite3.Error:
    return "unknown", 0
  if not rows:
    return "unknown", 0
  active = sum(
    1 for status, not_idle in rows
    if str(status or "").upper() == "CASCADE_RUN_STATUS_RUNNING" or bool(not_idle)
  )
  return ("active", active) if active > 0 else ("idle", 0)


def current_model(stats):
  today_models = stats.get("todayTokensByModel")
  if isinstance(today_models, dict) and today_models:
    best = max(today_models.items(), key=lambda item: number(item[1]))
    if best[0] and number(best[1]) > 0:
      return str(best[0])
  model_usage = stats.get("modelUsage")
  if isinstance(model_usage, dict) and model_usage:
    def _total(bucket):
      if not isinstance(bucket, dict):
        return 0
      return sum(number(bucket.get(k)) for k in ("inputTokens", "outputTokens", "cacheReadInputTokens", "cacheCreationInputTokens"))
    best = max(model_usage.items(), key=lambda item: _total(item[1]))
    if best[0] and _total(best[1]) > 0:
      return str(best[0])
  return ""


def main():
  parser = argparse.ArgumentParser()
  parser.add_argument("--force", action="store_true")
  parser.add_argument("--limits-only", action="store_true")
  args = parser.parse_args()

  root = app_root()
  stats = cached_local_stats(root, scan_max_age(args.force, args.limits_only))
  state, active_sessions = session_status(root)
  model = current_model(stats)

  # Nobody signed in to Antigravity here, no agy binary, and no local history:
  # no limits and no plan, and the panel skips the record.
  entries = logins()
  ready = bool(entries) or bool(stats.get("hasLocalStats")) or bool(shutil.which("agy"))
""",
    "agy collector: add session_status and current_model helpers",
)

edit(
    AGY,
    """  if limits["accountName"]:
    record["accountName"] = limits["accountName"]
  record.update(stats)
  emit(record)
""",
    """  if limits["accountName"]:
    record["accountName"] = limits["accountName"]
  record["sessionStatus"] = state
  record["activeSessions"] = active_sessions
  record["currentModel"] = model
  record.update(stats)
  emit(record)
""",
    "agy collector: emit sessionStatus, activeSessions, and currentModel",
)

# 4. Main.qml: pass through optional sessionStatus / activeSessions / currentModel,
# and keep an agent reporting sessionStatus visible in the panel even when its
# quota probe is temporarily unavailable.
edit(
    MAIN,
    """  function providerHasSubscription(p) {
    return (p.limits && p.limits.length > 0) || (p.accounts && p.accounts.length > 0)
      || !!p.balance || !!p.spend || p.tierLabel !== ""
  }
""",
    """  function providerHasSubscription(p) {
    return (p.limits && p.limits.length > 0) || (p.accounts && p.accounts.length > 0)
      || !!p.balance || !!p.spend || p.tierLabel !== "" || p.sessionStatus !== ""
  }
""",
    "Main.qml: show agents reporting sessionStatus in panel sections",
)

edit(
    MAIN,
    """      tierLabel: String(record.tierLabel || ""),
      accountName: String(record.accountName || ""),
""",
    """      tierLabel: String(record.tierLabel || ""),
      accountName: String(record.accountName || ""),
      sessionStatus: String(record.sessionStatus || ""),
      activeSessions: numberValue(record.activeSessions),
      currentModel: String(record.currentModel || ""),
""",
    "Main.qml: forward sessionStatus, activeSessions, and currentModel",
)

# 5. Panel.qml: label agy as Antigravity and render real model + session status
# when a provider emits them (without changing agents that don't, like OpenCode).
edit(
    PANEL,
    '    { providerId: "agy", providerName: "Gemini", group: "subscription" },\n',
    '    { providerId: "agy", providerName: "Antigravity", group: "subscription" },\n',
    "Panel.qml: rename agy signInProviders entry to Antigravity",
)

edit(
    PANEL,
    """    // The machine a local model runs on when that isn't this one, then its
    // memory, speed, and context.
    Text {
      visible: !!section.local && text !== ""
""",
    """    // Agents that report live model and session status (such as agy) show it
    // directly under their header; never invent values when unavailable.
    Text {
      visible: !!section.provider && (section.provider.sessionStatus !== "" || section.provider.currentModel !== "")
      width: parent.width
      textFormat: Text.PlainText
      text: {
        if (!section.provider) return ""
        var model = section.provider.currentModel !== "" ? usage.friendlyModelName(section.provider.currentModel) : "unknown"
        var state = section.provider.sessionStatus !== "" ? section.provider.sessionStatus : "unknown"
        var active = Number(section.provider.activeSessions || 0)
        if (state === "active" && active > 0) state = "active (" + active + ")"
        return "Model: " + model + " · Session: " + state
      }
      color: root.dim
      opacity: section.resting ? 0.6 : 1
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      elide: Text.ElideRight
    }

    // The machine a local model runs on when that isn't this one, then its
    // memory, speed, and context.
    Text {
      visible: !!section.local && text !== ""
""",
    "Panel.qml: render model and session status under provider header",
)

print(f"agy agents panel integration: {changed} edits applied")
