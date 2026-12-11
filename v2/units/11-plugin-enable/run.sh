#!/usr/bin/env bash
# Unit 11-plugin-enable: hexciri-plugin-enable accepts multiple ids. (legacy patch 11).
#
# Phase 3 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/block*.py); run.sh only wires argv and the
# validations. The unit never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-11}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
# --- hexciri-plugin-enable accepts multiple ids (2026-11-24, Nyxiri bar enable bug) ---
# Upstream `plugin enable` takes exactly one id; any second argument is
# placement. Devi ran `hexciri plugin enable pizza.dirty.nyxiri
# pizza.dirty.nyxiri-menu ...` and got "unknown placement option:
# pizza.dirty.clock" (bar first id: the bar guard) and nothing was
# enabled at all. This patch rewrites bin/hexciri-plugin-enable in the
# fork output: several ids with no placement are enabled one by one (a
# bar id switches via `hexciri bar use`, which edits shell.json directly
# and works from tty3; unknown ids error but do not stop the rest), while
# any placement option keeps single-plugin upstream behaviour verbatim.
# Idempotent: the Hexciri marker inside the new script; the anchor
# asserts the file still looks like the renamed upstream script.
PLUGIN_ENABLE_BIN="$FORK_OUT/bin/hexciri-plugin-enable"
if [ -f "$PLUGIN_ENABLE_BIN" ]; then
  python3 - "$PLUGIN_ENABLE_BIN" <<'PY' >>"$_patch_log"
import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
new_script = r'''#!/bin/bash

# omarchy:summary=Enable a shell plugin
# omarchy:group=plugin
# omarchy:args=<id>... [placement]
# omarchy:examples=hexciri plugin enable acme.weather --section right | hexciri plugin enable acme.clock acme.weather

set -euo pipefail

fail() {
  echo "hexciri-plugin-enable: $*" >&2
  exit 1
}

if [[ ${1:-} == "-h" || ${1:-} == "--help" ]]; then
  echo "Usage: hexciri plugin enable <id>... [placement]"
  echo "  Enable one or more plugins. Placement (--section, --index,"
  echo "  --before, --after, or a positional section) applies to a"
  echo "  single plugin only. A bar plugin switches the active bar:"
  echo "  hexciri bar use <id>"
  exit 0
fi

[[ -n ${1:-} ]] || fail "plugin id is required"

is_bar() {
  hexciri-plugin-catalog | jq -e --arg id "$1" '
    any(.[]; .id == $id and (.kinds | index("bar")))
  ' >/dev/null
}

enable_one() {
  local id="$1" placement="$2" result=""
  if is_bar "$id"; then
    # Hexciri: a bar is enabled by switching to it. `hexciri bar use`
    # edits shell.json directly, so this works even when the shell is
    # not running (tty3), unlike enablePlugin over shell IPC.
    if hexciri bar use "$id" >/dev/null; then
      echo "Now using $id as the bar"
      return 0
    fi
    echo "hexciri-plugin-enable: could not switch to bar '$id'" >&2
    return 1
  fi
  # Enabling loads the plugin into the shell, which can take longer than the
  # default IPC timeout on slow disks. A timed-out call may still have been
  # applied, so give it a wider window by default and respect an explicit one.
  result=$(HEXCIRI_SHELL_IPC_TIMEOUT="${HEXCIRI_SHELL_IPC_TIMEOUT:-10s}" \
    hexciri-shell shell enablePlugin "$id" "$placement")
  if [[ $result == "unknown" ]]; then
    echo "hexciri-plugin-enable: plugin '$id' is not known; run: hexciri-shell shell rescanPlugins" >&2
    return 1
  elif [[ $result != "ok" ]]; then
    echo "hexciri-plugin-enable: $result" >&2
    return 1
  fi
  if [[ $placement != "{}" ]]; then
    echo "Enabled and moved $id"
  else
    echo "Enabled $id"
  fi
  return 0
}

# Hexciri: enable multiple plugins (2026-11-24). Upstream takes exactly
# one id and treats any second argument as placement, so
# `plugin enable a b c` died with "unknown placement option: c" (and a
# bar as first id died with the bar guard) and enabled nothing at all.
# A placement option (--section/--index/--before/--after, or a positional
# section name as the second argument) still means single-plugin mode,
# with upstream behaviour unchanged.
has_placement=0
for arg in "$@"; do
  case "$arg" in
    --section|--index|--before|--after) has_placement=1 ;;
  esac
done
if (( has_placement == 0 )) && (( $# >= 2 )) && [[ $2 != left && $2 != centerBegin && $2 != center && $2 != centerEnd && $2 != tray && $2 != right ]]; then
  failed=0
  for id in "$@"; do
    enable_one "$id" "{}" || failed=1
  done
  exit "$failed"
fi

# Single-plugin mode: upstream behaviour, verbatim.
id="$1"
shift

if (( $# > 0 )) && is_bar "$id"; then
  fail "'$id' is a bar; it replaces the bar in use rather than taking a place in one"
fi

section=""
index=""
before=""
after=""
if (( $# > 0 )) && [[ $1 != --* ]]; then
  section="$1"
  shift
fi
while (( $# > 0 )); do
  case "$1" in
    --section)
      [[ -z $section ]] || fail "specify a section positionally or with --section, not both"
      section="${2:-}"
      [[ -n $section ]] || fail "--section requires a section"
      shift 2
      ;;
    --index)
      index="${2:-}"
      [[ -n $index ]] || fail "--index requires an index"
      shift 2
      ;;
    --before)
      before="${2:-}"
      [[ -n $before ]] || fail "--before requires a widget id"
      shift 2
      ;;
    --after)
      after="${2:-}"
      [[ -n $after ]] || fail "--after requires a widget id"
      shift 2
      ;;
    *)
      fail "unknown placement option: $1"
      ;;
  esac
done

[[ -z $section || $section =~ ^(left|centerBegin|center|centerEnd|tray|right)$ ]] ||
  fail "section must be left, centerBegin, center, centerEnd, tray, or right"
[[ -z $index || $index =~ ^[0-9]+$ ]] ||
  fail "index must be a non-negative integer"
[[ -z $before || -z $after ]] || fail "use only one of --before or --after"

placement=$(jq -cn \
  --arg section "$section" \
  --arg index "$index" \
  --arg before "$before" \
  --arg after "$after" '
    {}
    + (if $section == "" then {} else {section: $section} end)
    + (if $index == "" then {} else {index: ($index | tonumber)} end)
    + (if $before == "" then {} else {before: $before} end)
    + (if $after == "" then {} else {after: $after} end)
  ')

enable_one "$id" "$placement"'''
if "Hexciri: enable multiple plugins" in s:
    _timeout = 'HEXCIRI_SHELL_IPC_TIMEOUT="${HEXCIRI_SHELL_IPC_TIMEOUT:-10s}"'
    if _timeout in s:
        print("plugin-enable: multi-id + IPC timeout already present, skipping")
    else:
        _old = '  result=$(hexciri-shell shell enablePlugin "$id" "$placement")'
        assert s.count(_old) == 1, "plugin-enable enablePlugin call not found exactly once"
        s = s.replace(_old, '  result=$(' + _timeout + ' \\\n    hexciri-shell shell enablePlugin "$id" "$placement")', 1)
        with open(path, "w") as f:
            f.write(s)
        print("plugin-enable: enablePlugin gets a wider default IPC timeout")
else:
    assert s.count("# omarchy:args=<id> [placement]") == 1, "plugin-enable upstream anchor not found exactly once"
    assert "hexciri-plugin-catalog" in s, "plugin-enable does not look like the renamed upstream script"
    with open(path, "w") as f:
        f.write(new_script)
    print("plugin-enable: rewritten for multiple ids (bar ids via hexciri bar use)")
PY
  bash -n "$PLUGIN_ENABLE_BIN" || die "bash -n failed on patched $PLUGIN_ENABLE_BIN"
  info "  plugin-enable: accepts multiple ids (bar ids switch via hexciri bar use)"
else
  warn "  plugin-enable: bin/hexciri-plugin-enable not in fork output, multi-id enable not patched"
fi
