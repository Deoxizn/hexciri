#!/usr/bin/env python3
"""Unit 24 block03: Upstream #26084 + #26117 — harden plugin catalog and prevent backup copies replacing plugins.

Adapts reserved prefix omarchy. -> hexciri. and ~/.config/omarchy/plugins ->
~/.config/hexciri/plugins. Also handles duplicate third-party ids in
PluginRegistry.qml by preferring the directory matching the plugin id.
"""
import sys
from pathlib import Path

fork = Path(sys.argv[1])

# 1. Rewrite bin/hexciri-plugin-catalog safely (#26084 + #26117)
cat_path = fork / "bin/hexciri-plugin-catalog"
cat_raw = cat_path.read_text(encoding="utf-8")
if "read_group()" in cat_raw:
    print("bin/hexciri-plugin-catalog: already patched (#26084/#26117), skipping")
else:
    cat_new = r'''#!/bin/bash

# omarchy:summary=Emit every first-party and user plugin manifest as JSON
# omarchy:group=plugin
# omarchy:hidden=true

# Walks $HEXCIRI_PATH/shell/plugins and ~/.config/hexciri/plugins, reads every
# manifest.json / *.manifest.json, and emits one JSON object per plugin with
# computed fields (sourceDir, barWidgetPath, barPath, firstParty). This is the
# single source of truth used by bar selection and plugin enable/clone, so
# those commands never re-implement manifest walking.

set -o pipefail

first_party_paths=()
first_party_dir="${HEXCIRI_PATH%/}/shell/plugins"
if [[ -d $first_party_dir ]]; then
  mapfile -d '' -t first_party_paths < <(find "$first_party_dir" -mindepth 2 -maxdepth 4 -type f \( -name manifest.json -o -name '*.manifest.json' \) -print0 | sort -z)
fi

user_paths=()
user_dir="${HOME%/}/.config/hexciri/plugins"
if [[ -d $user_dir ]]; then
  shopt -s nullglob
  for dir in "$user_dir"/*; do
    [[ $dir != *$'\n'* && -d $dir && -f $dir/manifest.json ]] || continue
    user_paths+=("$dir/manifest.json")
  done
  shopt -u nullglob
fi

JQ_EXTRACT='
  def safe_ep:
    (type == "string")
    and length > 0
    and (startswith("/") | not)
    and (contains("..") | not)
    and (contains("\\") | not)
    and (test("[\\x00-\\x1f]") | not);

  [ inputs | { path: input_filename, manifest: . } ]
  | group_by(.path)
  | map(
      select(length == 1) | .[0]
      | select(.manifest | type == "object")
      | .manifest as $manifest
      | .path as $manifestPath
      | ($manifestPath | sub("/[^/]+$"; "")) as $sourceDir
      | ($manifest.id | select(type == "string" and . != "")) as $id
      | select($firstParty or ($id | startswith("hexciri.") | not))
      | ($manifest.entryPoints | if type == "object" then . else {} end) as $entryPoints
      | {
          id: $id,
          name: ($manifest.name | if type == "string" and . != "" then . else $id end),
          description: ($manifest.description | if type == "string" then . else "" end),
          kinds: ($manifest.kinds | if type == "array" then map(select(type == "string")) else [] end),
          firstParty: $firstParty,
          manifestPath: $manifestPath,
          sourceDir: $sourceDir,
          entryPoints: $entryPoints,
          barWidget: ($manifest.barWidget | if type == "object" then . else null end),
          bar: ($manifest.bar | if type == "object" then . else null end)
        }
      | .barWidgetPath = (
          if (.entryPoints.barWidget | safe_ep)
          then (.sourceDir + "/" + .entryPoints.barWidget)
          else null end)
      | .barPath = (
          if (.entryPoints.bar | safe_ep)
          then (.sourceDir + "/" + .entryPoints.bar)
          else null end)
    )
'

# A failed batch can still emit partial output. Discard it before retrying each file.
read_group() {
  local is_first_party=$1
  shift
  if (( $# == 0 )); then
    echo "[]"
    return 0
  fi

  local out
  if out=$(jq -cn --argjson firstParty "$is_first_party" "$JQ_EXTRACT" -- "$@" 2>/dev/null); then
    printf '%s\n' "$out"
    return 0
  fi

  local file
  for file in "$@"; do
    jq -cn --argjson firstParty "$is_first_party" "$JQ_EXTRACT" -- "$file" 2>/dev/null || true
  done | jq -cs 'add // []'
}

{
  read_group true "${first_party_paths[@]}"
  read_group false "${user_paths[@]}"
} | jq -s '
  . as [$first, $user]
  | ($first | map({(.id): true}) | add // {}) as $reserved
  | ($first + ($user | map(select($reserved[.id] | not))))
  | group_by(.id)
  | map(if .[0].firstParty then .[0]
        else max_by((.sourceDir | split("/") | last) == .id, .sourceDir)
        end)
'
'''
    cat_path.write_text(cat_new, encoding="utf-8")
    print("patched: bin/hexciri-plugin-catalog (#26084/#26117)")

# 2. Duplicate third-party plugin id handling in PluginRegistry.qml (#26084)
reg_path = fork / "shell/services/PluginRegistry.qml"
reg_raw = reg_path.read_text(encoding="utf-8")
if "duplicate plugin id" in reg_raw:
    print("shell/services/PluginRegistry.qml: already patched (#26084), skipping")
else:
    old = """        if (validated) {
          if (kind === "firstparty") firstParty[validated.id] = validated
          else thirdParty[validated.id] = validated
        }"""
    new = """        if (validated) {
          if (kind === "firstparty") {
            firstParty[validated.id] = validated
            continue
          }
          var used = validated
          var ignored = thirdParty[validated.id]
          if (ignored && ignored.__sourceDir) {
            if (ignored.__sourceDir.endsWith("/" + validated.id)) {
              used = ignored
              ignored = validated
            }
            console.warn("PluginRegistry: duplicate plugin id '" + validated.id + "': using "
              + used.__sourceDir + ", ignoring " + ignored.__sourceDir)
          }
          thirdParty[validated.id] = used
        }"""
    if reg_raw.count(old) != 1:
        raise SystemExit(f"shell/services/PluginRegistry.qml: expected 1 match, got {reg_raw.count(old)}")
    reg_path.write_text(reg_raw.replace(old, new, 1), encoding="utf-8")
    print("patched: shell/services/PluginRegistry.qml (#26084)")
