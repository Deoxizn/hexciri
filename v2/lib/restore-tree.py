#!/usr/bin/env python3
"""v2/lib/restore-tree.py — restore unit outputs from a cached patched tree.

Usage:
  restore-tree.py <cached-tree> <fresh-tree> <fork-changed-file>
                  <running-writes-file> [log-file]

Restores, into <fresh-tree>, every file from <cached-tree> whose content
differs from (or is absent in) the fresh tree, EXCEPT:
  - paths listed in <fork-changed-file> (the upstream fork changed them;
    the fresh base version stands and the units that touch them re-run),
  - paths listed in <running-writes-file> (a unit that will run in this
    pass writes them; it re-applies its edit on the fresh base),
  - any path under a __pycache__ directory (a runtime artifact of running
    units, not a unit output; stale bytecode must not be propagated).

Why a tree diff instead of a per-unit write-set copy: the write-set is a
static scan of literals in run.sh / edits/*.py, and it misses outputs a
unit builds dynamically (a generated file such as
default/hypr/bindings/hexciri.lua or icons/*/*.svg.tpl, an edit applied
through a loop or a variable, a path under a fork top dir the scan does
not know). A tree diff is complete by construction: anything that differs
between the cached patched tree and the fresh tree, and is neither
fork-changed nor about to be rewritten by a running unit, is the output
of a skipped unit, and the cached copy is exactly what a full replay
would produce for it. Running units execute after this restore, so any
file they write is overwritten by their own fresh output anyway.

Symlinks are copied as symlinks (readlink target preserved), never
followed. A dangling symlink in the cached tree is restored as the same
dangling link. File modes are preserved (shutil.copy2).

Prints the number of restored files on stdout. Exits 1 on a fatal error
(missing tree, unreadable input); a single unreadable file is logged and
skipped, not fatal, so one bad file cannot block the whole update.
"""
import os
import shutil
import sys


def load_set(path):
    out = set()
    if path and os.path.isfile(path):
        with open(path, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line:
                    out.add(line)
    return out


def main():
    if len(sys.argv) < 5:
        print("ERROR: restore-tree.py: need <cached-tree> <fresh-tree> "
              "<fork-changed-file> <running-writes-file> [log-file]",
              file=sys.stderr)
        return 1
    cached, fresh, changed_file, running_file = sys.argv[1:5]
    log_file = sys.argv[5] if len(sys.argv) > 5 else None
    if not os.path.isdir(cached):
        print(f"ERROR: restore-tree.py: no such cached tree: {cached}",
              file=sys.stderr)
        return 1
    if not os.path.isdir(fresh):
        print(f"ERROR: restore-tree.py: no such fresh tree: {fresh}",
              file=sys.stderr)
        return 1
    changed = load_set(changed_file)
    running = load_set(running_file)
    log = None
    if log_file:
        log = open(log_file, "a", encoding="utf-8")

    def note(msg):
        if log:
            log.write(msg + "\n")

    cached_files = set()
    cached_dirs = set()
    for root, dirs, names in os.walk(cached):
        dirs[:] = [d for d in dirs if d != "__pycache__"]
        relroot = os.path.relpath(root, cached)
        if relroot != ".":
            cached_dirs.add(relroot)
        for name in names:
            rel = os.path.normpath(os.path.join(relroot, name))
            if "__pycache__" in rel.split(os.sep):
                continue
            cached_files.add(rel)
        for d in list(dirs):
            src = os.path.join(root, d)
            if os.path.islink(src):
                rel = os.path.normpath(os.path.join(relroot, d))
                if "__pycache__" not in rel.split(os.sep):
                    cached_files.add(rel)

    restored = 0
    for root, dirs, names in os.walk(cached):
        # Never descend into __pycache__ (runtime artifact, not output).
        dirs[:] = [d for d in dirs if d != "__pycache__"]
        for name in names:
            src = os.path.join(root, name)
            rel = os.path.relpath(src, cached)
            if "__pycache__" in rel.split(os.sep):
                continue
            if rel in changed or rel in running:
                continue
            dst = os.path.join(fresh, rel)
            try:
                if os.path.islink(src):
                    target = os.readlink(src)
                    if os.path.islink(dst) and os.readlink(dst) == target:
                        continue
                    if os.path.lexists(dst):
                        if os.path.isdir(dst) and not os.path.islink(dst):
                            shutil.rmtree(dst)
                        else:
                            os.unlink(dst)
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    os.symlink(target, dst)
                    restored += 1
                    note(f"restore: {rel} (symlink)")
                else:
                    if os.path.islink(dst):
                        os.unlink(dst)
                    elif os.path.isdir(dst):
                        shutil.rmtree(dst)
                    if os.path.isfile(dst) and not os.path.islink(dst):
                        with open(src, "rb") as f:
                            src_bytes = f.read()
                        with open(dst, "rb") as f:
                            dst_bytes = f.read()
                        if src_bytes == dst_bytes:
                            # Same content, but the mode may still differ
                            # (a unit chmods the file). Sync the mode so
                            # the restored tree matches the replayed one.
                            src_mode = os.stat(src).st_mode & 0o7777
                            dst_mode = os.stat(dst).st_mode & 0o7777
                            if src_mode != dst_mode:
                                try:
                                    os.chmod(dst, src_mode)
                                    restored += 1
                                    note(f"restore: {rel} (mode)")
                                except OSError as e:
                                    note(f"restore: {rel}: skipped ({e})")
                            continue
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    shutil.copy2(src, dst)
                    restored += 1
                    note(f"restore: {rel}")
            except OSError as e:
                note(f"restore: {rel}: skipped ({e})")
                continue
        # Symlinked directories in the cached tree: os.walk does not
        # descend into them (followlinks is off), and names above only
        # covers regular entries, so handle dir symlinks explicitly.
        for d in list(dirs):
            src = os.path.join(root, d)
            if os.path.islink(src):
                rel = os.path.relpath(src, cached)
                if rel in changed or rel in running:
                    continue
                dst = os.path.join(fresh, rel)
                target = os.readlink(src)
                try:
                    if os.path.islink(dst) and os.readlink(dst) == target:
                        continue
                    if os.path.lexists(dst):
                        if os.path.isdir(dst) and not os.path.islink(dst):
                            shutil.rmtree(dst)
                        else:
                            os.unlink(dst)
                    os.makedirs(os.path.dirname(dst), exist_ok=True)
                    os.symlink(target, dst)
                    restored += 1
                    note(f"restore: {rel} (symlink dir)")
                except OSError as e:
                    note(f"restore: {rel}: skipped ({e})")
                continue
    # Files a skipped unit deleted from the cached tree are still present in
    # the fresh tree. Remove them so the restored tree matches the cached
    # one byte for byte; a file the fresh fork itself introduced is listed
    # in fork-changed and stays.
    for root, dirs, names in os.walk(fresh, topdown=False):
        entries = list(names)
        for d in dirs:
            p = os.path.join(root, d)
            if os.path.islink(p):
                entries.append(d)
        for name in entries:
            p = os.path.join(root, name)
            rel = os.path.normpath(os.path.relpath(p, fresh))
            if "__pycache__" in rel.split(os.sep):
                continue
            if rel in cached_files or rel in changed or rel in running:
                continue
            try:
                os.unlink(p)
                restored += 1
                note(f"remove: {rel} (absent from cached tree)")
            except OSError as e:
                note(f"remove: {rel}: skipped ({e})")
        if root != fresh:
            rel = os.path.relpath(root, fresh)
            if "__pycache__" in rel.split(os.sep):
                continue
            if rel in cached_dirs or rel in changed or rel in running:
                continue
            try:
                if not os.listdir(root):
                    os.rmdir(root)
                    restored += 1
                    note(f"remove: {rel}/ (empty directory absent from cached tree)")
            except OSError as e:
                note(f"remove: {rel}/: skipped ({e})")
    if log:
        log.close()
    print(restored)
    return 0


if __name__ == "__main__":
    sys.exit(main())
