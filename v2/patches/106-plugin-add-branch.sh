#!/usr/bin/env bash
# Hexciri fork patch 106: hexciri-plugin-add gains --branch <name>.
#
# Bug: the arch-updates README (Deoxizn/arch-updates, nyx branch, line 8)
# documents this install command:
#   hexciri plugin add https://github.com/Deoxizn/Arch-Updates --branch nyx --enable --yes
# but hexciri-plugin-add rejects it: "hexciri-plugin-add: unknown add
# option: --branch". The script comes from the upstream tarball
# (bin/omarchy-plugin-add, renamed at install time, NOT in the hexciri
# repo), and upstream only parses --enable and --yes, cloning with plain
# `git clone -- "$url" "$stage"`, always the default branch. Every
# Nyxiri plugin README telling users to install from nyx with --branch
# documents a command that cannot work.
#
# Fix (this patch, FORK_OUT bin/hexciri-plugin-add only):
#  - New --branch <name> option. When given, the clone runs as
#    `git clone --branch <name> -- "$url" "$stage"`. Omitting it keeps
#    the old plain clone of the default branch.
#  - Branch validation before cloning: a missing value fails; a value
#    is accepted only if it matches ^[A-Za-z0-9._/-]+$ and does not
#    start with `-` or contain `..`, so it cannot smuggle a git option
#    (e.g. --upload-pack, -c) or a ref traversal. A missing branch
#    fails loudly from git clone itself, never silently falls back to
#    the default branch.
#  - The URL safety check (hexciri-git-url-check) still runs before
#    cloning, --enable/--yes behavior is unchanged, and the usage/help
#    line plus the omarchy:args header comment list --branch.
#
# Fork notes (verified against the renamed tree, produced by running
# install.sh's own rename_files + rewrite_contents on the upstream
# file at the pin 94a8c3c):
#  - The `# omarchy:args=` header prefix is deliberately NOT renamed:
#    the rename map leaves it as omarchy:, and the fork router parses
#    it. Only the value gains [--branch <name>].
#  - Anchors use the renamed text (hexciri-plugin-add, "Usage: hexciri
#    plugin add ...", hexciri-git-url-check untouched). The file contains
#    no "branch" string before this patch, so the new markers are
#    unambiguous.
#
# Standalone: bash v2/patches/106-plugin-add-branch.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing. A file missing from FORK_OUT is warned and skipped
#   (partial sim trees); a present file whose anchor is not found dies,
#   so a real upstream drift fails loud instead of shipping unpatched.
#
# Syntax check note: the edited file is bash, so the end-of-patch
# check is bash -n on it.

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "106-plugin-add-branch.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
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

# --- hexciri-plugin-add: --branch <name> ---
python3 - "$FORK_OUT" <<'PY' >>"$_patch_log"
import sys

root = sys.argv[1]
changed = []

# (file, old, new, label, done_marker). done_marker defaults to new; it is
# the string whose presence means this edit is already applied.
REPLACEMENTS = [
    # omarchy:args header: list --branch (prefix stays omarchy:, the
    # rename map leaves it and the fork router parses it).
    ("bin/hexciri-plugin-add",
     "# omarchy:args=[git-url] [--enable] [--yes]\n",
     "# omarchy:args=[git-url] [--branch <name>] [--enable] [--yes]\n",
     "plugin-add: omarchy:args lists --branch",
     None),
    # Init: branch starts empty (no --branch = default branch, old path).
    ("bin/hexciri-plugin-add",
     "url=\"\"\n"
     "enable_after=\"\"\n",
     "url=\"\"\n"
     "enable_after=\"\"\n"
     "branch=\"\"\n",
     "plugin-add: branch var init",
     None),
    # Usage/help line: list --branch.
    ("bin/hexciri-plugin-add",
     "    echo \"Usage: hexciri plugin add [git-url] [--enable] [--yes]\"\n",
     "    echo \"Usage: hexciri plugin add [git-url] [--branch <name>] [--enable] [--yes]\"\n",
     "plugin-add: usage lists --branch",
     None),
    # Arg parsing: --branch <name> with validation. Allowlist keeps it
    # to ref-safe characters; the leading-dash and .. checks close the
    # git-option-smuggling and ref-traversal cases explicitly. A missing
    # value dies before anything is cloned.
    ("bin/hexciri-plugin-add",
     "  --enable)\n"
     "    enable_after=true\n"
     "    shift\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "  --enable)\n"
     "    enable_after=true\n"
     "    shift\n"
     "    ;;\n"
     "  --branch)\n"
     "    [[ -n ${2:-} ]] || fail \"--branch requires a branch name\"\n"
     "    branch=\"$2\"\n"
     "    if ! [[ $branch =~ ^[A-Za-z0-9._/-]+$ ]] || [[ $branch == -* ]] || [[ $branch == *..* ]]; then\n"
     "      fail \"invalid branch name: $branch\"\n"
     "    fi\n"
     "    shift 2\n"
     "    ;;\n"
     "  --yes | -y)\n",
     "plugin-add: --branch parsing + validation",
     None),
    # Clone: --branch goes through a clone_args array (empty when no
    # --branch, so the no-branch call is byte-identical to before).
    # The fail message names the branch when one was requested.
    ("bin/hexciri-plugin-add",
     "if ! git clone -- \"$url\" \"$stage\"; then\n"
     "  rm -rf \"$stage\"\n"
     "  fail \"failed to clone $url\"\n"
     "fi\n",
     "clone_args=()\n"
     "clone_desc=\"$url\"\n"
     "if [[ -n ${branch:-} ]]; then\n"
     "  clone_args=(--branch \"$branch\")\n"
     "  clone_desc=\"$url (branch $branch)\"\n"
     "fi\n"
     "if ! git clone \"${clone_args[@]}\" -- \"$url\" \"$stage\"; then\n"
     "  rm -rf \"$stage\"\n"
     "  fail \"failed to clone $clone_desc\"\n"
     "fi\n",
     "plugin-add: clone honors --branch",
     None),
]

for rel, old, new, label, *rest in REPLACEMENTS:
    done_marker = rest[0] if rest else None
    if done_marker is None:
        done_marker = new
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if done_marker and done_marker in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("plugin-add-branch patch: %d file edits applied" % len(changed))
PY

# Syntax-check the edited file. It is bash, so bash -n applies here.
if [ -f "$FORK_OUT/bin/hexciri-plugin-add" ]; then
  bash -n "$FORK_OUT/bin/hexciri-plugin-add" || die "bash -n failed on patched bin/hexciri-plugin-add"
fi
info "  plugin-add-branch: hexciri plugin add gains --branch <name>"
