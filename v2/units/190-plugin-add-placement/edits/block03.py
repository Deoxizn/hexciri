#!/usr/bin/env python3
"""Unit 190 block03: Upstream #25963 — add bin/hexciri-plugin-info."""
import os
import sys
from pathlib import Path

fork = Path(sys.argv[1])
target = fork / "bin/hexciri-plugin-info"
content = '''#!/bin/bash

# hexciri:summary=Show details for an installed shell plugin
# hexciri:group=plugin
# hexciri:args=<id> [--json]

set -euo pipefail

fail() {
  echo "hexciri-plugin-info: $*" >&2
  exit 1
}

id=""
json=false
for arg in "$@"; do
  case $arg in
  -h | --help)
    echo "Usage: hexciri plugin info <id> [--json]"
    exit 0
    ;;
  --json) json=true ;;
  -*) fail "unknown option: $arg" ;;
  *)
    [[ -z $id ]] || fail "expected one plugin id"
    id=$arg
    ;;
  esac
done
[[ -n $id ]] || fail "plugin id is required"

plugin=$(hexciri-plugin-catalog | jq -c --arg id "$id" '.[] | select(.id == $id)')
[[ -n $plugin ]] || fail "unknown plugin '$id'"

dir=$(jq -r '.sourceDir' <<<"$plugin")
manifest=$(jq -r '.manifestPath' <<<"$plugin")
repository=""
commit=""
if [[ -e $dir/.git ]]; then
  repository=$(git -C "$dir" remote get-url origin 2>/dev/null || true)
  commit=$(git -C "$dir" rev-parse --verify HEAD 2>/dev/null || true)
fi

# Keep local details available outside a running desktop session.
plugins=$(hexciri-plugin-list --json 2>/dev/null) || plugins='[]'
info=$(jq --argjson plugin "$plugin" --argjson plugins "${plugins:-[]}" \\
  --arg repository "$repository" --arg commit "$commit" '
  . + $plugin + {
    enabled: (first($plugins[] | select(.id == $plugin.id)) // {} | .enabled),
    repository: ($repository | select(length > 0) // null),
    commit: ($commit | select(length > 0) // null)
  }
' "$manifest")

if [[ $json == "true" ]]; then
  echo "$info"
else
  jq -r '
    "Name:        \\(.name)",
    "ID:          \\(.id)",
    "Source:      \\(if .firstParty then "built-in" else "third-party" end)",
    "Enabled:     \\(if .enabled == null then "unknown" else .enabled end)",
    "Version:     \\(.version // "unknown")",
    (if .repository then "Repository:  \\(.repository)" else empty end),
    (if .commit then "Commit:      \\(.commit)" else empty end),
    "Location:    \\(.sourceDir)",
    "Description: \\(.description)"
  ' <<<"$info"
fi
'''

if target.exists() and target.read_text(encoding="utf-8") == content:
    os.chmod(target, 0o755)
    print("bin/hexciri-plugin-info: already patched (#25963), skipping")
else:
    target.parent.mkdir(parents=True, exist_ok=True)
    target.write_text(content, encoding="utf-8")
    os.chmod(target, 0o755)
    print("patched: bin/hexciri-plugin-info (#25963)")
