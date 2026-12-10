#!/usr/bin/env python3
# runpath-fix.py -- rewrite $ORIGIN DT_RPATH/DT_RUNPATH entries to /usr/lib,
# in place, for the hexciri-splash dracut module (50hexciri-splash).
#
# dracut-install's lazy resolver expands $ORIGIN against the initramfs
# path and then fails to strip the destination-root prefix when source
# and destination are the same path, so it installs to
# $initdir/$initdir/... on every hop. convert_abs_rel() builds the
# relative symlink paths in fixed-size buffers with unchecked copies,
# and the fortified __strcpy_chk aborts with "*** buffer overflow
# detected ***" (Kitten's PC, 2026-12-10: the kernel install died, no
# boot entries were written, the machine booted straight to BIOS).
# The ELFs this module installs carry $ORIGIN RUNPATHs (quickshell,
# the Qt QML plugins); rewriting those strings to the absolute /usr/lib
# they resolve to, in place in .dynstr, keeps $ORIGIN out of the lazy
# phase entirely. No patchelf: every $ORIGIN string here is longer
# than "/usr/lib", so the replacement is NUL-padded in place and no
# ELF offset moves.
#
# Usage: runpath-fix.py <file> [<file> ...]
# Only files whose DT_RPATH/DT_RUNPATH contains $ORIGIN are touched,
# and only when every component of that string resolves to /usr/lib or
# to the file's own directory (the two places an initramfs ELF may
# legitimately look); anything else is left alone with a warning.
# Per-file failures warn on stderr and the run continues, so one odd
# file never breaks the build. Exit 0 unless a file cannot be read.
#
# This file runs on the host at dracut-build time (invoked by
# module-setup.sh), never inside the initramfs.

import os
import posixpath
import struct
import sys

DT_RPATH = 15
DT_RUNPATH = 29
DT_STRTAB = 5
PT_LOAD = 1
PT_DYNAMIC = 2
TARGET = b"/usr/lib"


def _read_cstr(data, off):
    end = data.index(b"\x00", off)
    return bytes(data[off:end])


def _vaddr_to_offset(loads, vaddr):
    for p_offset, p_vaddr, p_filesz in loads:
        if p_vaddr <= vaddr < p_vaddr + p_filesz:
            return p_offset + (vaddr - p_vaddr)
    return None


def _resolve_origin(component, dirname):
    """Resolve one $ORIGIN-based RUNPATH component against dirname.

    Returns the resolved path, or None when the component is not
    $ORIGIN-based (absolute path or other variable).
    """
    comp = component.replace("${ORIGIN}", "$ORIGIN")
    if comp == "$ORIGIN":
        return dirname
    if comp.startswith("$ORIGIN/"):
        return posixpath.normpath(dirname + comp[len("$ORIGIN"):])
    return None


def _component_ok(component, dirname):
    """True when one RUNPATH component may be replaced by /usr/lib."""
    if not component:
        return False
    resolved = _resolve_origin(component, dirname)
    if resolved is None:
        return component == "/usr/lib"
    return resolved == dirname or resolved.endswith("/usr/lib")


def rewrite(path):
    """Rewrite $ORIGIN RPATH/RUNPATH in path in place.

    Returns "rewrote", "unchanged", or a "skip-..." reason.
    """
    if os.path.islink(path):
        return "skip-symlink"
    try:
        with open(path, "rb") as f:
            data = bytearray(f.read())
    except OSError as exc:
        print(f"runpath-fix: {path}: cannot read ({exc}); leaving it alone",
              file=sys.stderr)
        return "skip-unreadable"
    if data[:4] != b"\x7fELF":
        return "skip-not-elf"
    is64 = data[4] == 2
    is_le = data[5] != 2
    e = "<" if is_le else ">"
    try:
        if is64:
            e_phoff = struct.unpack_from(e + "Q", data, 32)[0]
            e_phentsize = struct.unpack_from(e + "H", data, 54)[0]
            e_phnum = struct.unpack_from(e + "H", data, 56)[0]
            dyn_fmt, dyn_size = e + "qQ", 16
        else:
            e_phoff = struct.unpack_from(e + "I", data, 28)[0]
            e_phentsize = struct.unpack_from(e + "H", data, 42)[0]
            e_phnum = struct.unpack_from(e + "H", data, 44)[0]
            dyn_fmt, dyn_size = e + "iI", 8
    except struct.error:
        return "skip-truncated-ehdr"
    loads = []
    dyn_off = None
    dyn_len = None
    try:
        for i in range(e_phnum):
            ph = e_phoff + i * e_phentsize
            p_type = struct.unpack_from(e + "I", data, ph)[0]
            if is64:
                p_offset = struct.unpack_from(e + "Q", data, ph + 8)[0]
                p_vaddr = struct.unpack_from(e + "Q", data, ph + 16)[0]
                p_filesz = struct.unpack_from(e + "Q", data, ph + 32)[0]
            else:
                p_offset = struct.unpack_from(e + "I", data, ph + 4)[0]
                p_vaddr = struct.unpack_from(e + "I", data, ph + 8)[0]
                p_filesz = struct.unpack_from(e + "I", data, ph + 16)[0]
            if p_type == PT_LOAD:
                loads.append((p_offset, p_vaddr, p_filesz))
            elif p_type == PT_DYNAMIC:
                dyn_off = p_offset
                dyn_len = p_filesz
    except struct.error:
        return "skip-truncated-phdr"
    if dyn_off is None:
        return "skip-no-dynamic"
    strtab_addr = None
    runpath_vals = []
    j = 0
    try:
        while True:
            d = dyn_off + j * dyn_size
            if dyn_len is not None and j * dyn_size >= dyn_len:
                break
            if d + dyn_size > len(data):
                break
            tag, val = struct.unpack_from(dyn_fmt, data, d)
            if tag == 0:
                break
            if tag == DT_STRTAB:
                strtab_addr = val
            elif tag in (DT_RPATH, DT_RUNPATH):
                runpath_vals.append(val)
            j += 1
    except struct.error:
        return "skip-truncated-dynamic"
    if strtab_addr is None or not runpath_vals:
        return "skip-no-runpath"
    strtab_off = _vaddr_to_offset(loads, strtab_addr)
    if strtab_off is None:
        return "skip-no-strtab"
    dirname = os.path.dirname(os.path.abspath(path))
    changed = False
    for val in runpath_vals:
        try:
            old = _read_cstr(data, strtab_off + val)
        except ValueError:
            continue
        if b"$ORIGIN" not in old and b"${ORIGIN}" not in old:
            continue
        comps = old.decode("utf-8", "surrogateescape").split(":")
        if not all(_component_ok(c, dirname) for c in comps):
            print(f"runpath-fix: {path}: RUNPATH {old!r} has a component "
                  "outside /usr/lib; leaving it alone", file=sys.stderr)
            continue
        if len(TARGET) > len(old):
            print(f"runpath-fix: {path}: RUNPATH {old!r} shorter than "
                  "/usr/lib; leaving it alone", file=sys.stderr)
            continue
        new = TARGET + b"\x00" * (len(old) - len(TARGET))
        data[strtab_off + val:strtab_off + val + len(old)] = new
        changed = True
        print(f"runpath-fix: {path}: RUNPATH "
              f"{old.decode('utf-8', 'replace')!r} -> '/usr/lib'")
    if not changed:
        return "unchanged"
    # Verify the rewritten strings parse back clean before writing.
    for val in runpath_vals:
        try:
            now = _read_cstr(data, strtab_off + val)
        except ValueError:
            print(f"runpath-fix: {path}: rewritten string table is "
                  "damaged; not writing", file=sys.stderr)
            return "skip-verify-failed"
        if b"$ORIGIN" in now or b"${ORIGIN}" in now:
            print(f"runpath-fix: {path}: $ORIGIN still present after "
                  "rewrite; not writing", file=sys.stderr)
            return "skip-verify-failed"
    try:
        with open(path, "r+b") as f:
            f.seek(0)
            f.write(data)
    except OSError as exc:
        print(f"runpath-fix: {path}: cannot write ({exc})", file=sys.stderr)
        return "skip-unwritable"
    return "rewrote"


def main(argv):
    if len(argv) < 2:
        print("usage: runpath-fix.py <file> [<file> ...]", file=sys.stderr)
        return 2
    failed = False
    for path in argv[1:]:
        try:
            result = rewrite(path)
        except Exception as exc:  # never let one file break the build
            print(f"runpath-fix: {path}: {exc}; leaving it alone",
                  file=sys.stderr)
            failed = True
            continue
        if result.startswith("skip-") and result not in (
                "skip-not-elf", "skip-no-dynamic", "skip-no-runpath",
                "skip-symlink"):
            failed = True
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
