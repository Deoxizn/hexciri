#!/usr/bin/env python3
"""v2/lib/unit-meta.py — unit.toml parsing, unit sha, unit lint (Phase 1).

Usage:
  unit-meta.py sha <unit-dir>    print the unit sha (design §2.7)
  unit-meta.py get <unit-dir> <key>
                                 print a metadata value (id, kind, group,
                                 anchor_edit, after/merges/provides as
                                 comma-joined lists)
  unit-meta.py lint <unit-dir>   validate the unit; exit 0/1 with a message

unit.toml is a flat subset of TOML: `key = "string"`, `key = true/false`,
`key = ["a", "b"]`, comments (#) and blank lines. No nested tables.

Unit sha (design §2.7): sha256 over every regular file in the unit dir,
sorted by relative path, as relpath + NUL + file-sha + NUL. No list to
forget: any file added to the unit changes its sha.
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


CMDS = {"sha": cmd_sha, "get": cmd_get, "lint": cmd_lint}
if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in CMDS:
        print(__doc__, file=sys.stderr)
        sys.exit(2)
    CMDS[sys.argv[1]](sys.argv[2:])
