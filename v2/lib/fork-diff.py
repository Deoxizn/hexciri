#!/usr/bin/env python3
"""v2/lib/fork-diff.py — list files that differ between two directory trees.

Usage:
  fork-diff.py <old-tree> <new-tree>

Prints one relative path per line (sorted) for every regular file that
was added, deleted, or modified between the old tree and the new tree.
Symlinks are compared by their target. Directories are not listed.
Exits 0 on success (including when the trees are identical, in which
case it prints nothing).

Used by the incremental rebase (Dec 2026): when the upstream fork moves,
install.sh diffs the cached upstream tree against the fresh fork and
passes the list to apply.sh, which re-runs only the units that touch
a changed file (plus units whose own content changed) and restores the
rest from the cached patched tree.
"""
import hashlib
import os
import sys


def _snapshot(tree):
    """Map relative path -> ('f', sha256) for files, ('l', target) for symlinks."""
    out = {}
    for root, dirs, names in os.walk(tree):
        dirs.sort()
        for name in sorted(names):
            full = os.path.join(root, name)
            rel = os.path.relpath(full, tree)
            if os.path.islink(full):
                out[rel] = ("l", os.readlink(full))
            elif os.path.isfile(full):
                h = hashlib.sha256()
                with open(full, "rb") as f:
                    for chunk in iter(lambda: f.read(1 << 20), b""):
                        h.update(chunk)
                out[rel] = ("f", h.hexdigest())
    return out


def main(argv):
    if len(argv) != 3:
        print(__doc__, file=sys.stderr)
        return 2
    old_tree, new_tree = argv[1], argv[2]
    if not os.path.isdir(old_tree):
        print(f"fork-diff: not a directory: {old_tree}", file=sys.stderr)
        return 1
    if not os.path.isdir(new_tree):
        print(f"fork-diff: not a directory: {new_tree}", file=sys.stderr)
        return 1
    old = _snapshot(old_tree)
    new = _snapshot(new_tree)
    changed = set()
    for rel in old:
        if rel not in new:
            changed.add(rel)
        elif old[rel] != new[rel]:
            changed.add(rel)
    for rel in new:
        if rel not in old:
            changed.add(rel)
    for rel in sorted(changed):
        print(rel)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
