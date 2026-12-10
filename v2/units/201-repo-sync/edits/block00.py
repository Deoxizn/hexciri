import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
FORK_OUT = os.environ.get("FORK_OUT", "")
if not INSTALLER_DIR or not FORK_OUT:
    sys.exit("repo-sync-edits: INSTALLER_DIR and FORK_OUT are required")

path = os.path.join(INSTALLER_DIR, "hexciri-update-hexciri")
s = open(path).read()
seen = []


def _die(msg):
    sys.exit("repo-sync-edits: " + msg)


def edit(label, old, new, marker):
    global s
    if marker in s:
        print(f"{label}: already present, skipping")
        seen.append(label)
        return "skipped"
    if s.count(old) != 1:
        _die(f"{label} anchor not found exactly once (count {s.count(old)})")
    s = s.replace(old, new, 1)
    print(f"patched: {label}")
    seen.append(label)
    return "patched"


# --sync-only mode (hexciri repo-sync, 2026-12-10, Devi): Stellarchi and
# Noctarchi had separate repo sync options so the code could always be
# up to date without having to update the system itself. Hexciri coupled
# repo sync + system update into one `hexciri update`, which creates
# chicken-and-egg failures: a fix to install.sh cannot land because the
# update fails before it can apply the fix (Kitten's PC, 2026-12-10).
# The sync logic stays in this one file: hexciri-repo-sync is a thin
# wrapper that execs this script with --sync-only, and `hexciri update`
# calls this same script without it. Nothing is duplicated.
edit("sync-only-usage",
     """# Usage: hexciri-update-hexciri [--force]
#   --force re-runs the installer even when the sha marker matches.
""",
     """# Usage: hexciri-update-hexciri [--force] [--sync-only]
#   --force re-runs the installer even when the sha marker matches.
#   --sync-only syncs the repo and exits (hexciri repo-sync): prints the
#     HEAD short SHA and the sync method, runs nothing else.
""",
     "--sync-only syncs the repo and exits")

# Arg parsing: the old code only looked at $1. The loop accepts --force
# and --sync-only in any order, and fails loudly on anything else.
# NOTE: die() is defined later in this file, so the unknown-arg branch
# prints directly instead of calling it.
edit("sync-only-args",
     """FORCE=0
if [[ ${1:-} == "--force" ]]; then
  FORCE=1
fi
""",
     """FORCE=0
SYNC_ONLY=0
for _wu_arg in "$@"; do
  case "$_wu_arg" in
    --force) FORCE=1 ;;
    --sync-only) SYNC_ONLY=1 ;;
    *) printf 'ERROR: hexciri-update-hexciri: unknown argument %s\\n' "$_wu_arg" >&2; exit 1 ;;
  esac
done
unset _wu_arg
""",
     "SYNC_ONLY=0")

# Themed header: sync-only gets its own wording, update keeps its own.
# The 'Updating Hexciri' line must stay verbatim: install.sh health
# checks grep for it in the installed wrapper.
edit("sync-only-header",
     """# Themed section header, same pattern as the other update steps
# (keyring, system-pkgs): active theme green, blank line before it.
echo -e "$(hexciri-theme-ansi green)\\nUpdating Hexciri\\e[0m"
""",
     """# Themed section header, same pattern as the other update steps
# (keyring, system-pkgs): active theme green, blank line before it.
if [[ $SYNC_ONLY -eq 1 ]]; then
  echo -e "$(hexciri-theme-ansi green)\\nSyncing Hexciri repo\\e[0m"
else
  echo -e "$(hexciri-theme-ansi green)\\nUpdating Hexciri\\e[0m"
fi
""",
     "Syncing Hexciri repo")

# Sync-only exit: placed after NEW_SHA/SHORT are computed and before
# the light-sync block, so the tarball path has a tree sha to report
# and the git path has NEW_COMMIT. Reports what landed and exits: no
# fingerprints, no installer re-run, no packages, no shell restart.
# Tarball mode has no git HEAD, so the installer tree sha (first 12)
# is the identifier, and the git checkout is left alone (the tarball
# is extracted to /tmp, not the checkout).
edit("sync-only-exit",
     """# Short commit for the one-line status, only when git gave us one.
SHORT=""
if [[ $SYNC_METHOD == "git" && $NEW_COMMIT != "none" ]]; then
  SHORT="$NEW_COMMIT"
fi
""",
     """# Short commit for the one-line status, only when git gave us one.
SHORT=""
if [[ $SYNC_METHOD == "git" && $NEW_COMMIT != "none" ]]; then
  SHORT="$NEW_COMMIT"
fi

# --sync-only (hexciri repo-sync, 2026-12-10, Devi): repo sync decoupled
# from the system update. The sync above already ran; report what
# landed and exit. No fingerprints, no installer re-run, no packages,
# no shell restart.
if [[ $SYNC_ONLY -eq 1 ]]; then
  if [[ $SYNC_METHOD == "git" ]]; then
    if [[ $OLD_COMMIT == "$NEW_COMMIT" ]]; then
      echo "Hexciri repo is up to date ($NEW_COMMIT) (git)"
    else
      echo "Hexciri repo synced to $NEW_COMMIT (git)"
    fi
  else
    _sync_tree="${NEW_SHA#hexciri-tree-v2:}"
    echo "Hexciri repo synced via tarball (tree ${_sync_tree:0:12}); git checkout not updated"
  fi
  [[ -n ${TARBALL_WORKDIR:-} ]] && rm -rf "$TARBALL_WORKDIR"
  exit 0
fi
""",
     "Hexciri repo synced to $NEW_COMMIT (git)")

open(path, "w").write(s)
print(f"repo-sync-edits: done ({', '.join(seen)})")
