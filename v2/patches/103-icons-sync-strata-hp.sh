#!/usr/bin/env bash
# Hexciri fork patch 103: icons-sync Strata + HP fixes (two fixes on top of
# patch 49) + the patch 104 HP Scan missing-icon fallback, folded in
# 2026-12-05 (patch 104 deleted; its three edits run in this same block,
# after 103's own edits). Hexciri-original (no upstream PR).
#
# Fix 1 — hicolor real-file shadow (Strata): when a template is drawn to
# ~/.local/state/hexciri/current/icons/<name>.svg but
# ~/.local/share/icons/hicolor/scalable/apps/<name>.svg is a real file (the
# app's packaged icon), the icon lookup returns the brand-color file and
# the themed render is shadowed. The sync now backs the real file up once
# (never overwriting an existing backup) and symlinks the hicolor entry at
# the render, so the whole desktop shows the themed icon. Only a name with
# a render is ever touched; a hicolor file with no render is left alone.
# The symlink points at the stable current-render path, so it survives
# theme changes (the renderer redraws the same path).
#
# Fix 2 — absolute-path repoint-every-entry (HP Scan): the scan skipped
# Hidden/NoDisplay entries, so HP Scan (NoDisplay) was never recorded and
# never repointed even though it shares hp_logo.png with HP Device Manager
# (the claim phase already repoints every recorded entry, so the defect
# was the scan, not the dedup). Absolute-path entries are now recorded
# regardless of Hidden/NoDisplay; the themed file is still generated once
# per source path. Named icons keep the Hidden/NoDisplay skip.
#
# What this patch does NOT do: no restore of shadow links under the
# `original` set (the render persists there, so a shadow link does not
# dangle the way a repoint would; it may show a stale render until the
# theme is set again). No change to the abspath claim/prune logic, which
# already repoints every recorded entry and already handles a system file
# whose Icon= moved on (e.g. hplip.desktop now points at the Humanity
# printer.svg instead of hp_logo.png).
#
# This patch edits bin/hexciri-icons-sync with anchored python edits (the
# patch-48 pattern): each anchor must occur exactly once, and the patch
# dies rather than editing unknown content. The file must already be the
# patch-49 version (guarded by the icons-abspath.tsv fingerprint).
#
# Standalone: bash v2/patches/103-icons-sync-strata-hp.sh [FORK_OUT]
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
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "103-icons-sync-strata-hp.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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
# --- Icons-sync Strata + HP fixes + HP Scan missing-icon fallback ---
# (Hexciri-original, patch 103; patch 104 folded in 2026-12-05) ---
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


# Fix 2a — scan: read Icon= before the Hidden/NoDisplay skip, so the
# absolute-path branch below sees every entry (the skip moves to A2).
edit("scan: read Icon before the Hidden/NoDisplay skip", r"""    type=$(sed -n 's/^Type=//p' "$f" | head -n 1)
    [[ -z $type || $type == "Application" ]] || continue
    [[ $(sed -n 's/^Hidden=//p' "$f" | head -n 1) == "true" ]] && continue
    [[ $(sed -n 's/^NoDisplay=//p' "$f" | head -n 1) == "true" ]] && continue
    icon=$(sed -n 's/^Icon=//p' "$f" | head -n 1)
""", r"""    type=$(sed -n 's/^Type=//p' "$f" | head -n 1)
    [[ -z $type || $type == "Application" ]] || continue
    icon=$(sed -n 's/^Icon=//p' "$f" | head -n 1)
""")

# Fix 2b — scan: the Hidden/NoDisplay skip now applies to named icons only,
# after the absolute-path branch already recorded those entries.
edit("scan: Hidden/NoDisplay skip applies to named icons only", r"""    [[ $icon == */* ]] && continue
    installed["$icon"]=1
""", r"""    # Hidden/NoDisplay entries are skipped for named icons only (patch 103:
    # the absolute-path branch above already recorded those, because a
    # hidden entry's icon still shows in the workspaces bar -- HP Scan is
    # NoDisplay but its window carries the icon).
    [[ $(sed -n 's/^Hidden=//p' "$f" | head -n 1) == "true" ]] && continue
    [[ $(sed -n 's/^NoDisplay=//p' "$f" | head -n 1) == "true" ]] && continue
    [[ $icon == */* ]] && continue
    installed["$icon"]=1
""")

# Fix 2c — note on the absolute-path branch itself.
edit("scan: note absolute-path entries are recorded hidden or not", r"""      # Absolute-path icon (patch 49): keyed by source path, not by name.
""", r"""      # Absolute-path icon (patch 49): keyed by source path, not by name.
      # Patch 103: recorded regardless of Hidden/NoDisplay (see the scan
      # loop above) -- a hidden entry's icon still shows in the bar.
""")

# Fix 1a — counter for shadow-linked hicolor files.
edit("counters: add SHADOWED", r"""REPOINTED=0
SKIPPED=0
""", r"""REPOINTED=0
SHADOWED=0
SKIPPED=0
""")

# Fix 1b — header note.
edit("header: patch 103 note", r"""# Patch 49 (three fixes on top of patch 48):
""", r"""# Patch 103 (two fixes on top of patch 49):
# 4. Hicolor real-file shadow: when a template is drawn to
#    ~/.local/state/hexciri/current/icons/<name>.svg but
#    ~/.local/share/icons/hicolor/scalable/apps/<name>.svg is a real file
#    (the app's packaged icon), the lookup returns the brand-color file
#    and the themed render is shadowed (Strata). The sync now backs the
#    real file up once (never overwriting an existing backup) and symlinks
#    the hicolor entry at the render. Only a name with a render is ever
#    touched; a hicolor file with no render is left alone.
# 5. Absolute-path repoint-every-entry: the scan skipped Hidden/NoDisplay
#    entries, so HP Scan (NoDisplay) was never recorded and never
#    repointed even though it shares hp_logo.png with HP Device Manager.
#    Absolute-path entries are now recorded regardless of Hidden/NoDisplay
#    (the themed file is still generated once per source); the claim phase
#    already repoints every recorded entry.
# Patch 49 (three fixes on top of patch 48):
""")

# Fix 1c — the shadow-link function, before main.
edit("add ensure_hicolor_shadow_links", r"""# --- main ---
""", r"""# Shadow-link hicolor SVGs at their themed render (patch 103, Strata case).
# When a template covers an app and the renderer drew it to
# $ICONS_DIR/<name>.svg, but ~/.local/share/icons/hicolor/scalable/apps/
# <name>.svg is a REAL file (the app's packaged icon, e.g. Strata's), the
# icon lookup returns the brand-color file and the themed render is
# shadowed. Back the real file up once (never overwriting an existing
# backup) and symlink the hicolor entry at the render, so the whole desktop
# shows the themed icon. Only a name with a render is ever touched: a
# hicolor file with no render is left alone, a name whose template is gone
# (stale render) is skipped via template_covers, and a symlink already
# pointing at our render is a no-op. The symlink points at the stable
# current-render path, so it survives theme changes (the renderer redraws
# the same path). Creating a link counts as a links change, so the shell
# rescans.
ensure_hicolor_shadow_links() {
  local render name link backup n tpl backup_mtime
  [[ -d $LINKS ]] || return 0
  [[ -d $ICONS_DIR ]] || return 0
  for render in "$ICONS_DIR"/*.svg; do
    [[ -f $render ]] || continue
    name=${render##*/}
    name=${name%.svg}
    # Only when a template currently covers the name: a stale render from
    # a removed template must not shadow a real icon.
    template_covers "$name" || continue
    link="$LINKS/$name.svg"
    if [[ -L $link ]]; then
      [[ $(readlink "$link") == "$render" ]] && continue
      # A symlink pointing elsewhere is the user's own: never touch it.
      skip "$name" "hicolor $name.svg is a symlink pointing elsewhere, leaving it alone"
      continue
    fi
    [[ -f $link ]] || continue
    if (( DRY_RUN == 1 )); then
      SHADOWED=$((SHADOWED + 1))
      LINKS_CHANGED=1
      continue
    fi
    backup="$link.hexciri-bak"
    if [[ -e $backup ]]; then
      n=1
      while [[ -e "$link.hexciri-bak.$n" ]]; do
        n=$((n + 1))
      done
      backup="$link.hexciri-bak.$n"
    fi
    if mv "$link" "$backup"; then
      if ln -s "$render" "$link"; then
        SHADOWED=$((SHADOWED + 1))
        LINKS_CHANGED=1
        # The generated template's recorded source was the hicolor file we
        # just replaced with a symlink to the render. Point the marker at
        # the preserved original (the backup): otherwise the next run stats
        # the render through the symlink, finds a different mtime, and
        # regenerates the template from the render on every run.
        tpl="$USER_SET/$name.svg.tpl"
        if [[ -f $tpl ]] && is_generated_template "$tpl" && (( MARKED_LINE == 2 )) && [[ $MARKED_SOURCE == "$link" ]]; then
          backup_mtime=$(stat -c %Y "$backup" 2>/dev/null || echo 0)
          sed -i "${MARKED_LINE}s|.*|<!-- hexciri-generated: source=$(sed_repl_escape "$backup") mtime=$backup_mtime kind=svg -->|" "$tpl" || skip "$name" "could not repoint template marker at the backup"
        fi
      else
        mv "$backup" "$link" 2>/dev/null || true
        skip "$name" "could not shadow-link hicolor $name.svg"
      fi
    else
      skip "$name" "could not back up hicolor $name.svg"
    fi
  done
}

# --- main ---
""")

# Fix 1d — call the shadow-link after the render draw, before the revision
# bump, so a fresh render is linked too and the bump covers the new link.
edit("call ensure_hicolor_shadow_links after the draw", r"""if (( RENDER_NEEDED == 1 )) && (( DRY_RUN == 0 )); then
  # New or removed templates: draw them now, in the current theme's colors.
  hexciri-theme-set-icons || true
fi
if (( LINKS_CHANGED == 1 )) && (( DRY_RUN == 0 )); then
  bump_icons_revision 1
fi
""", r"""if (( RENDER_NEEDED == 1 )) && (( DRY_RUN == 0 )); then
  # New or removed templates: draw them now, in the current theme's colors.
  hexciri-theme-set-icons || true
fi
# Shadow-link hicolor SVGs at their generated renders (patch 103, Strata):
# runs after the draw so fresh renders are linked too; a pre-existing
# render is linked as well. Sets LINKS_CHANGED when it links, so the
# revision below bumps and the shell rescans.
ensure_hicolor_shadow_links
if (( LINKS_CHANGED == 1 )) && (( DRY_RUN == 0 )); then
  bump_icons_revision 1
fi
""")

# Fix 1e — summary lines carry the shadow-link count.
edit("summary: carry SHADOWED", r"""if (( DRY_RUN == 1 )); then
  echo "icons-sync: dry run, $GENERATED templates to generate, $RECOLORED raster icons to recolor, $REMOVED files to remove, $REPOINTED entries to repoint"
  printf '%s\n' "${SKIP_LINES[@]}"
elif (( GENERATED + RECOLORED + REMOVED + REPOINTED > 0 )); then
  echo "icons-sync: $GENERATED generated, $RECOLORED recolored, $REMOVED removed, $REPOINTED repointed, $SKIPPED skipped"
fi
""", r"""if (( DRY_RUN == 1 )); then
  echo "icons-sync: dry run, $GENERATED templates to generate, $RECOLORED raster icons to recolor, $REMOVED files to remove, $REPOINTED entries to repoint, $SHADOWED hicolor files to shadow-link"
  printf '%s\n' "${SKIP_LINES[@]}"
elif (( GENERATED + RECOLORED + REMOVED + REPOINTED + SHADOWED > 0 )); then
  echo "icons-sync: $GENERATED generated, $RECOLORED recolored, $REMOVED removed, $REPOINTED repointed, $SHADOWED shadow-linked, $SKIPPED skipped"
fi
""")

# --- Folded from patch 104 (2026-12-05): HP Scan missing-icon fallback. ---
# 104's edits run in this same block, after 103's: its header anchor
# (# Patch 103 ...) is created by Fix 1b above, and its guard on
# ensure_hicolor_shadow_links is subsumed (Fix 1c above inserts it).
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
print("icons-sync patch 103 python edits: %d" % len(changed))
PY
py_edits="$(cat "$PY_COUNT_FILE")"
rm -f "$PY_COUNT_FILE"
total_edits=$((py_edits + CHANGED))
printf 'icons-sync strata-hp patch: %d file edits applied\n' "$total_edits" >>"$_patch_log"

# Syntax-check the edited file.
bash -n "$FORK_OUT/bin/hexciri-icons-sync" || die "bash -n failed on patched hexciri-icons-sync"
info "  icons-sync strata-hp: hicolor real-file shadow-link (Strata) + absolute-path repoint for Hidden/NoDisplay entries (HP Scan) + themed HP logo for a missing-icon HP Scan entry (patch 103, 104 folded in)"
