#!/usr/bin/env python3
"""v2/lib/unit-meta.py — unit.toml parsing, unit sha, unit lint (Phase 1).

Usage:
  unit-meta.py sha <unit-dir>    print the unit sha (design §2.7)
  unit-meta.py get <unit-dir> <key>
                                 print a metadata value (id, kind, group,
                                 anchor_edit, after/merges/provides as
                                 comma-joined lists)
  unit-meta.py lint <unit-dir>   validate the unit; exit 0/1 with a message
  unit-meta.py writes <unit-dir> print the unit's fork write-set, one
                                 relative path per line (see _write_set)
  unit-meta.py overlaps <unit-dir> <units-dir> <later-unit-id>...
                                 print the ids of the later units whose
                                 write-set intersects this unit's write-set
                                 (one per line; empty output = no overlap)
  unit-meta.py touches <unit-dir> <changed-file-list>
                                 exit 0 when the unit's fork write-set
                                 intersects any path in the list (one
                                 relative path per line), else exit 1

unit.toml is a flat subset of TOML: `key = "string"`, `key = true/false`,
`key = ["a", "b"]`, comments (#) and blank lines. No nested tables.

Unit sha (design §2.7): sha256 over every regular file in the unit dir,
sorted by relative path, as relpath + NUL + file-sha + NUL. No list to
forget: any file added to the unit changes its sha.

Write-set (unit-state incremental fix, 2026-12-07): the fork paths a
unit may write. Two units writing the same fork path are order-dependent
(the later one's output wins in a fresh run), so a changed unit whose
write-set intersects a LATER unit's write-set cannot re-run
incrementally: its re-run would clobber the later unit's work, and the
later unit is skipped as unchanged, so the work would never come back.
The concrete case is 62-session-memorylow-oomd (mirrors
etc/systemd/system/user@.service.d/20-hexciri-memory.conf) vs
146-high-memory-cap (edit.py adds a [Unit] block to that same file):
re-running 62 alone silently drops 146's edit. apply.sh's decide loop
calls `overlaps` for each changed non-anchor unit and forces a full
replay (exit 3) on any hit. The set is conservative: a fork path that
is the whole quoted string in run.sh / edits/*.py (optionally after a
$FORK_OUT/ prefix) counts as a potential write (reads and writes are not
distinguished), except validation greps (`grep -q`) and install.sh
placement lines (`place_staged_system_file` / `$_SYSROOT`), which never
write the fork tree. A path merely mentioned inside a longer string (a
comment, a log line, an install.sh splice) is prose, not a write, and
does not count. A path a unit builds dynamically (no literal) is
invisible to this check; that is a known limitation, and no unit in the
current tree does it for a fork path another unit writes.
"""
import hashlib
import os
import re
import sys


def parse_toml(path):
    meta = {}
    with open(path, encoding="utf-8") as f:
        for lineno, line in enumerate(f, 1):
            line = line.strip()
            if not line or line.startswith("#"):
                continue
            m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+)$", line)
            if not m:
                die(f"{path}:{lineno}: cannot parse line: {line!r}")
            key, raw = m.group(1), m.group(2).strip()
            meta[key] = parse_value(path, lineno, raw)
    return meta


def parse_value(path, lineno, raw):
    if raw.startswith('"') and raw.endswith('"') and len(raw) >= 2:
        return raw[1:-1]
    if raw == "true":
        return True
    if raw == "false":
        return False
    if raw.startswith("[") and raw.endswith("]"):
        inner = raw[1:-1].strip()
        if not inner:
            return []
        items = []
        for part in re.findall(r'"((?:[^"\\]|\\.)*)"', inner):
            items.append(part.encode().decode("unicode_escape"))
        return items
    die(f"{path}:{lineno}: unsupported value: {raw!r}")


def die(msg):
    print(f"ERROR: {msg}", file=sys.stderr)
    sys.exit(1)


def unit_sha(unit_dir):
    h = hashlib.sha256()
    files = []
    for root, _dirs, names in os.walk(unit_dir):
        for name in names:
            full = os.path.join(root, name)
            rel = os.path.relpath(full, unit_dir)
            files.append(rel)
    for rel in sorted(files):
        with open(os.path.join(unit_dir, rel), "rb") as f:
            fh = hashlib.sha256(f.read()).hexdigest()
        h.update(rel.encode("utf-8"))
        h.update(b"\0")
        h.update(fh.encode("utf-8"))
        h.update(b"\0")
    return h.hexdigest()


def load(unit_dir):
    toml = os.path.join(unit_dir, "unit.toml")
    if not os.path.isfile(toml):
        die(f"{unit_dir}: unit.toml missing")
    return parse_toml(toml)


def cmd_sha(args):
    print(unit_sha(args[0]))


def cmd_get(args):
    meta = load(args[0])
    key = args[1]
    if key not in meta:
        die(f"{args[0]}: unit.toml has no key {key!r}")
    v = meta[key]
    if isinstance(v, list):
        print(",".join(v))
    elif isinstance(v, bool):
        print("true" if v else "false")
    else:
        print(v)


def cmd_lint(args):
    unit_dir = args[0]
    meta = load(unit_dir)
    unit_id = os.path.basename(os.path.normpath(unit_dir))
    if meta.get("id") != unit_id:
        die(f"{unit_dir}: unit.toml id {meta.get('id')!r} != directory name {unit_id!r}")
    if meta.get("kind") not in ("fork", "provision", "fork+provision"):
        die(f"{unit_dir}: kind must be fork | provision | fork+provision, got {meta.get('kind')!r}")
    if not meta.get("group"):
        die(f"{unit_dir}: group is required")
    for key in ("after", "merges", "provides"):
        if key in meta and not isinstance(meta[key], list):
            die(f"{unit_dir}: {key} must be a list")
    if "anchor_edit" in meta and not isinstance(meta["anchor_edit"], bool):
        die(f"{unit_dir}: anchor_edit must be true/false")
    # The install.sh rule (design §2.3/§3): a unit may name install.sh
    # only through unit-lib's edit_file, and only when it declares
    # anchor_edit = true. Anything else is a design bug in the unit.
    mentions = []
    for root, _dirs, names in os.walk(unit_dir):
        for name in names:
            full = os.path.join(root, name)
            with open(full, encoding="utf-8", errors="ignore") as f:
                if "install.sh" in f.read():
                    mentions.append(os.path.relpath(full, unit_dir))
    if mentions and meta.get("anchor_edit") is not True:
        die(f"{unit_dir}: mentions install.sh in {mentions} but anchor_edit is not true")
    # run.sh / steps/*.sh must parse.
    _scripts = [os.path.join(unit_dir, "run.sh")]
    _steps_dir = os.path.join(unit_dir, "steps")
    if os.path.isdir(_steps_dir):
        _scripts += [os.path.join(_steps_dir, n) for n in sorted(os.listdir(_steps_dir))]
    for path in _scripts:
        if os.path.isfile(path):
            import subprocess
            r = subprocess.run(["bash", "-n", path], capture_output=True, text=True)
            if r.returncode != 0:
                die(f"{unit_dir}: {os.path.relpath(path, unit_dir)} fails bash -n: {r.stderr.strip()}")
    # hooks/ filenames are well-formed: <nn>-<slug>.
    hooks = os.path.join(unit_dir, "hooks")
    if os.path.isdir(hooks):
        for name in sorted(os.listdir(hooks)):
            if not re.match(r"^[0-9]+-[a-z0-9-]+$", name):
                die(f"{unit_dir}: hooks/{name} is not a well-formed hook name (<nn>-<slug>)")
    print(f"lint ok: {unit_id}")


# Fork top-level dirs, for the write-set path scan below. A literal
# fork-relative path in a unit's run.sh / edits/*.py starts with one of
# these (as `etc/...`, `"$FORK_OUT/etc/..."`, or
# `os.path.join(root, "etc/...")`).
_FORK_TOP = ("etc/", "default/", "bin/", "config/", "usr/", "themes/", "shell/", "docs/", "applications/", "icons/", "install/")
# A fork path counts only when it IS the whole quoted string (optionally
# after a $FORK_OUT/ prefix), or an unquoted $FORK_OUT/<path>. A path
# merely mentioned inside a longer string (a comment, a log line, an
# install.sh splice) is prose, not a write: e.g. 182's run.sh comment
# "deployment chmods bin/* +x anyway" and 181's splice comment naming
# etc/sudoers.d must not land in the write-set.
_QUOTED_RE = re.compile(r"""["']([^"']*)["']""")
_FORK_PATH_RE = re.compile(r"^(?:\$FORK_OUT/)?/?((?:etc|default|bin|config|usr|themes|shell|docs)/[^\s\"']+)$")
_UNQUOTED_FORK_RE = re.compile(r"\$FORK_OUT/((?:etc|default|bin|config|usr|themes|shell|docs)/[^\s\"']*)")


def _clean_path(p):
    # A match can carry a trailing literal \n (splice text) or a closing
    # paren/comma; neither is part of the fork path.
    p = re.sub(r"\\n$", "", p)
    p = p.rstrip("),;:.")
    p = p.rstrip("/")
    return p


def _write_set(unit_dir):
    """Fork paths this unit may write: its files/ payload plus literal
    fork-relative paths named in run.sh and edits/*.py. Conservative: a
    literal reference counts as a potential write (reads and writes are
    not distinguished), except validation greps (`grep -q`) and install.sh
    placement lines (`place_staged_system_file` / `$_SYSROOT`), which
    never write the fork tree."""
    paths = set()
    files_dir = os.path.join(unit_dir, "files")
    if os.path.isdir(files_dir):
        for root, _dirs, names in os.walk(files_dir):
            for name in names:
                paths.add(os.path.relpath(os.path.join(root, name), files_dir))
    run_sh = os.path.join(unit_dir, "run.sh")
    if os.path.isfile(run_sh):
        with open(run_sh, encoding="utf-8", errors="ignore") as f:
            for line in f:
                if "grep -q" in line:
                    continue
                for content in _QUOTED_RE.findall(line):
                    m = _FORK_PATH_RE.match(content)
                    if m:
                        paths.add(_clean_path(m.group(1)))
                paths.update(_clean_path(p) for p in _UNQUOTED_FORK_RE.findall(line))
    edits = os.path.join(unit_dir, "edits")
    if os.path.isdir(edits):
        for name in sorted(os.listdir(edits)):
            full = os.path.join(edits, name)
            if not os.path.isfile(full):
                continue
            with open(full, encoding="utf-8", errors="ignore") as f:
                for line in f:
                    if "place_staged_system_file" in line or "_SYSROOT" in line:
                        continue
                    for content in _QUOTED_RE.findall(line):
                        m = _FORK_PATH_RE.match(content)
                        if m:
                            paths.add(_clean_path(m.group(1)))
                    paths.update(_clean_path(p) for p in _UNQUOTED_FORK_RE.findall(line))
    return {p for p in paths if p}


def _intersects(a, b):
    # Two paths intersect when they are the same path, or one is a
    # directory prefix of the other (a directory reference covers its
    # contents).
    for p in a:
        for q in b:
            if p == q or p.startswith(q + "/") or q.startswith(p + "/"):
                return True
    return False


def cmd_writes(args):
    for p in sorted(_write_set(args[0])):
        print(p)


def cmd_overlaps(args):
    # overlaps <unit-dir> <units-dir> <later-unit-id>...
    if len(args) < 2:
        die("overlaps: need <unit-dir> <units-dir> [<later-unit-id>...]")
    unit_dir, units_dir = args[0], args[1]
    mine = _write_set(unit_dir)
    for uid in args[2:]:
        other_dir = os.path.join(units_dir, uid)
        if not os.path.isdir(other_dir):
            die(f"overlaps: no such unit directory: {other_dir}")
        if _intersects(mine, _write_set(other_dir)):
            print(uid)


def cmd_touches(args):
    # touches <unit-dir> <changed-file-list>: exit 0 when the unit's
    # fork write-set intersects any path in the list (one relative path
    # per line), else exit 1. Used by the incremental rebase (Dec 2026):
    # a unit whose write-set touches a file the upstream fork changed
    # must re-run even when the unit itself did not change, because its
    # output depends on the base content of that file.
    if len(args) != 2:
        die("touches: need <unit-dir> <changed-file-list>")
    unit_dir, changed_file = args[0], args[1]
    if not os.path.isfile(changed_file):
        die(f"touches: no such changed-file list: {changed_file}")
    mine = _write_set(unit_dir)
    if not mine:
        sys.exit(1)
    changed = set()
    with open(changed_file, encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if line:
                changed.add(line)
    if not changed:
        sys.exit(1)
    # _intersects takes two sets and returns True when any path in one
    # equals or is a directory prefix of a path in the other.
    if _intersects(mine, changed):
        sys.exit(0)
    sys.exit(1)


CMDS = {"sha": cmd_sha, "get": cmd_get, "lint": cmd_lint, "writes": cmd_writes, "overlaps": cmd_overlaps, "touches": cmd_touches}
if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in CMDS:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    CMDS[sys.argv[1]](sys.argv[2:])
