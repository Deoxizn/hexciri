#!/usr/bin/env bash
# Hexciri fork patch 104: HP Scan's themed logo when its entry points at a
# missing icon file. Hexciri-original (no upstream PR).
#
# hplip 3.26.6-2 changed hp-uiscan.desktop to
# Icon=/usr/share/icons/Humanity/devices/48/printer.svg, and the Humanity
# theme is not installed, so the file does not exist: the normal claim
# phase skips the missing source and the grid shows Scan with no icon.
# Patch 103's NoDisplay fix does not apply here (that was correct for old
# hplip, and it fixed the desktop, which is still on old hplip with
# Icon=hp_logo.png + NoDisplay=true). Only HP Scan gets this treatment:
# when its Icon is an absolute path whose file does not exist, point it at
# the themed hp_logo.png (the same hicolor copy Device Manager uses),
# generating that copy first if it is missing. Driven off the entry content
# (missing absolute Icon + hp-uiscan identity), never a version number or
# hostname, so it also covers a machine whose hplip updates later. Never
# writes a dangling override: if the hp_logo source itself is missing, warn
# and leave the entry alone.
#
# What this patch does NOT do: no override for any other app with a missing
# absolute icon (those are left alone); no change to the normal claim /
# prune logic, which already repoints every recorded entry and already
# handles a system file whose Icon= moved on; no change to the Strata
# shadow-link from patch 103.
#
# This patch edits bin/hexciri-icons-sync with anchored python edits (the
# patch-48 pattern): each anchor must occur exactly once, and the patch
# dies rather than editing unknown content. The file must already be the
# patch-103 version (guarded by the ensure_hicolor_shadow_links marker).
#
# Standalone: bash v2/patches/104-hp-scan-missing-icon.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Syntax check note: the edited file is bash, so the end-of-patch check
# is bash -n on it. The sync script itself is never executed by this patch
# (it needs a live HOME + theme + magick).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "104-hp-scan-missing-icon.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "$1" >&2; exit 1; }
fork_detail() {
  : >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  printf '[hexciri] %s\n' "$1" >> "${FORK_LOG:-/tmp/hexciri-install-fork.log}" 2>/dev/null || true
  if [[ "${HEXCIRI_INSTALL_VERBOSE:-0}" == "1" || "${HEXCIRI_UPDATE_VERBOSE:-0}" == "1" ]]; then
    printf '[hexciri] %s\n' "$1"
  fi
}
CHANGED=0
# --- HP Scan missing-icon fallback (Hexciri-original, patch 104) ---
PY_COUNT_FILE="$(mktemp)"
export PY_COUNT_FILE
python3 - "$FORK_OUT" <<'PY' >>"$_patch_log"
import os
import sys

root = sys.argv[1]
rel = "bin/hexciri-icons-sync"
path = root + "/" + rel

try:
    with open(path) as f:
        s = f.read()
except FileNotFoundError:
    print("ERROR: %s not in fork output, patch 49 must be applied first" % rel, file=sys.stderr)
    sys.exit(1)
if "icons-abspath.tsv" not in s:
    print("ERROR: %s does not look like the patch-49 version, refusing to edit it" % rel, file=sys.stderr)
    sys.exit(1)
if "ensure_hicolor_shadow_links" not in s:
    print("ERROR: %s does not look like the patch-103 version, refusing to edit it" % rel, file=sys.stderr)
    sys.exit(1)

changed = []


def edit(label, old, new):
    global s
    if new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed.append(label)


# Header note.
edit("header: patch 104 note", r"""# Patch 103 (two fixes on top of patch 49):
""", r"""# Patch 104 (one fix on top of patch 103):
# 6. HP Scan's themed logo when its entry points at a missing icon:
#    hplip 3.26.6-2 changed hp-uiscan.desktop to Icon=.../Humanity/.../
#    printer.svg, and the Humanity theme is not installed, so the file
#    does not exist: the normal claim phase skips the missing source and
#    the grid shows Scan with no icon. Only HP Scan gets this treatment:
#    when its Icon is an absolute path whose file does not exist, it is
#    pointed at the themed hp_logo.png (the same hicolor copy Device
#    Manager uses), generating that copy first if it is missing. Driven
#    off the entry content, never a version number or hostname.
# Patch 103 (two fixes on top of patch 49):
""")

# The fallback helper, before the absolute-path claim phase.
edit("add ensure_hp_scan_logo", r"""# --- absolute-path icons (patch 49) ---
""", r"""# HP Scan's themed logo when its entry points at a missing icon (patch 104).
# hplip 3.26.6-2 changed hp-uiscan.desktop to
# Icon=/usr/share/icons/Humanity/devices/48/printer.svg, and the Humanity
# theme is not installed, so the file does not exist: the normal claim
# phase skips the missing source and the grid shows Scan with no icon.
# Only HP Scan gets this treatment: when its Icon is an absolute path whose
# file does not exist, point it at the themed hp_logo.png (the same hicolor
# copy Device Manager uses), generating that copy first if it is missing.
# Driven off the entry content (missing absolute Icon + hp-uiscan
# identity), never a version number or hostname, so it also covers a
# machine whose hplip updates later. Never writes a dangling override: if
# the hp_logo source itself is missing, warn and leave the entry alone.
ensure_hp_scan_logo() {
  # Testing seam: HEXCIRI_HP_LOGO_SRC overrides the logo source path (the
  # real path is fixed: the HP logo file hplip ships).
  local logo_src="${HEXCIRI_HP_LOGO_SRC:-/usr/share/hplip/data/images/128x128/hp_logo.png}"
  local key target need stale dir entry cur
  key=$(key_for_source "$logo_src")
  target="$LINKS/$key.png"
  for dir in "${DESKTOP_DIRS[@]}"; do
    entry="$dir/hp-uiscan.desktop"
    [[ -f $entry ]] || continue
    cur=$(read_icon "$entry")
    [[ $cur == "$target" ]] && continue
    [[ $cur == /* ]] || continue
    [[ -f $cur ]] && continue
    # Missing absolute icon: the themed copy is the fallback, but only
    # when its source exists; never write a dangling override.
    if [[ ! -f $logo_src ]]; then
      skip "hp_logo" "HP logo source $logo_src not found, leaving HP Scan alone"
      echo "icons-sync: HP logo source $logo_src not found, leaving HP Scan alone" >&2
      continue
    fi
    need=1
    if [[ -f $target && -n ${STATE_THEME[$key]:-} && ${STATE_SOURCE[$key]:-} == "$logo_src" ]]; then
      stale=0
      (( FORCE == 1 )) && stale=1
      [[ ${STATE_THEME[$key]} != "$THEME_NAME" ]] && stale=1
      [[ $(stat -c %Y "$logo_src" 2>/dev/null || echo 0) != "${STATE_MTIME[$key]}" ]] && stale=1
      (( stale == 0 )) && need=0
    fi
    if (( need == 1 )) && ! plan_or_generate_raster "$logo_src" "$key"; then
      [[ -f $target ]] || { skip "hp_logo" "could not generate the themed HP logo, leaving HP Scan alone"; continue; }
    fi
    abs_installed["$key"]=1
    repoint_desktop_entry "$cur" "$key" "raster" "$entry" "$target" || true
  done
}

# --- absolute-path icons (patch 49) ---
""")

# Call the fallback after the claim phase, before the prune phase, so the
# normal hp_logo generation (when the source is referenced) has already
# run and the helper only generates the copy when it is missing.
edit("call ensure_hp_scan_logo after the claim phase", r"""done

# Prune my generated files for apps no longer installed.
""", r"""done

# HP Scan's themed logo when its entry points at a missing icon (patch 104):
# runs after the claim phase so the normal hp_logo generation (when the
# source is referenced) has already run; the helper generates the copy
# itself when it is missing.
ensure_hp_scan_logo

# Prune my generated files for apps no longer installed.
""")

with open(path, "w") as f:
    f.write(s)
with open(os.environ["PY_COUNT_FILE"], "w") as f:
    f.write(str(len(changed)))
for label in changed:
    print("patched: %s" % label)
print("icons-sync patch 104 python edits: %d" % len(changed))
PY
py_edits="$(cat "$PY_COUNT_FILE")"
rm -f "$PY_COUNT_FILE"
total_edits=$((py_edits + CHANGED))
printf 'icons-sync hp-scan-missing-icon patch: %d file edits applied\n' "$total_edits" >>"$_patch_log"

# Syntax-check the edited file.
bash -n "$FORK_OUT/bin/hexciri-icons-sync" || die "bash -n failed on patched hexciri-icons-sync"
info "  icons-sync hp-scan-missing-icon: HP Scan points at the themed HP logo when its entry references a missing icon file (patch 104)"
