#!/usr/bin/env python3
"""Unit 151 block10: Upstream #26067 — keep post-wake battery use out of sleeping hours."""
import sys
from pathlib import Path

fork = Path(sys.argv[1])


def patch_file(rel: str, pairs: list[tuple[str, str]], sentinel: str) -> None:
    p = fork / rel
    raw = p.read_text(encoding="utf-8")
    if sentinel in raw:
        print(f"{rel}: already patched (#26067), skipping")
        return
    for old, new in pairs:
        if raw.count(old) != 1:
            raise SystemExit(f"{rel}: expected 1 match for anchor, got {raw.count(old)}:\n{old}")
        raw = raw.replace(old, new, 1)
    p.write_text(raw, encoding="utf-8")
    print(f"patched: {rel} (#26067)")


patch_file(
    "shell/plugins/panels/power/Model.js",
    [
        (
            "    if (before >= 0) {\n"
            "      for (var gap = before + 1; gap < c; gap++)\n"
            "        columns[gap].level = columns[before].level + (columns[c].level - columns[before].level) * (gap - before) / (c - before)\n"
            "    }",
            "    if (before >= 0) {\n"
            "      // Later use in the wake hour must not change the slope across sleep.\n"
            "      var startLevel = tallies[columns[c].start].startLevel\n"
            "      var endLevel = typeof startLevel === \"number\" ? startLevel : columns[c].level\n"
            "      for (var gap = before + 1; gap < c; gap++)\n"
            "        columns[gap].level = columns[before].level + (endLevel - columns[before].level) * (gap - before) / (c - before)\n"
            "    }",
        ),
    ],
    "var startLevel = tallies[columns[c].start].startLevel",
)

patch_file(
    "shell/plugins/services/battery/BatteryModel.js",
    [
        (
            "        used: hour.used,\n"
            "        level: hour.level",
            "        used: hour.used,\n"
            "        startLevel: hour.startLevel,\n"
            "        level: hour.level",
        ),
        (
            "    used: (last.used || 0) + (held && held.at >= oldest ? Math.max(0, held.level - now.level) : 0),\n"
            "    level: now.level",
            "    used: (last.used || 0) + (held && held.at >= oldest ? Math.max(0, held.level - now.level) : 0),\n"
            "    startLevel: last.startLevel ?? last.level ?? now.level,\n"
            "    level: now.level",
        ),
    ],
    "startLevel: last.startLevel ?? last.level ?? now.level",
)
