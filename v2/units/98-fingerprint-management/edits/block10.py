import importlib.util
import os
import sqlite3
import sys
import tempfile
from pathlib import Path

root = sys.argv[1]


def load(rel, name):
    spec = importlib.util.spec_from_file_location(name, root + "/" + rel)
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


sudo_pam = load("default/fingerprint/sudo_pam.py", "sudo_pam")
names = load("default/fingerprint/names.py", "names")

# sudo_pam: a stock Arch sudo stack gains the gate + fprintd pair, and
# loses them again; a FIDO2 line at either end is recognised; anything
# else is "custom" and never edited. (Upstream fixtures: sudo-test.py.)
with tempfile.TemporaryDirectory() as d:
    pam = Path(d) / "sudo"
    pam.write_bytes(b"#%PAM-1.0\nauth            include         system-auth\naccount         include         system-auth\npassword        include         system-auth\nsession         include         system-auth\n")
    assert sudo_pam.enabled(pam) is False
    sudo_pam.configure(pam, True)
    assert sudo_pam.enabled(pam) is True
    lines = pam.read_bytes().splitlines()
    # The #%PAM-1.0 header stays first; the non-TTY gate + clamshell gate + fprintd triple follow it.
    assert lines[1] == sudo_pam.TTY_GATE and lines[2] == sudo_pam.GATE and lines[3] == sudo_pam.FINGERPRINT
    sudo_pam.configure(pam, True)  # already on: no-op, same bytes
    assert sudo_pam.enabled(pam) is True
    sudo_pam.configure(pam, False)
    assert sudo_pam.enabled(pam) is False
    assert b"pam_fprintd" not in pam.read_bytes()
    assert b"pam_succeed_if.so" not in pam.read_bytes()
    # FIDO2 first (setup-security-fido2 ran after fingerprint)...
    pam.write_bytes(b"auth    sufficient pam_u2f.so cue authfile=/etc/fido2/fido2\n"
                    + sudo_pam.GATE + b"\n" + sudo_pam.FINGERPRINT + b"\n"
                    b"auth include system-auth\naccount include system-auth\n")
    assert sudo_pam.enabled(pam) is True
    # ...and FIDO2 last (fingerprint ran after FIDO2).
    pam.write_bytes(sudo_pam.TTY_GATE + b"\n" + sudo_pam.GATE + b"\n" + sudo_pam.FINGERPRINT + b"\n"
                    b"auth    sufficient pam_u2f.so cue authfile=/etc/fido2/fido2\n"
                    b"auth include system-auth\naccount include system-auth\n")
    assert sudo_pam.enabled(pam) is True
    # Custom stack: recognised as custom, never edited.
    pam.write_bytes(b"auth required pam_unix.so\n")
    assert sudo_pam.enabled(pam) is None
    try:
        sudo_pam.configure(pam, True)
        raise SystemExit("custom stack was edited, refusing")
    except ValueError as e:
        assert "Custom sudo PAM" in str(e)
    # Gate paths are the fork's, identical to patch 40's helper lines.
    helper_text = open(root + "/bin/hexciri-apply-fingerprint-pam").read()
    assert sudo_pam.GATE.decode() in helper_text, "gate drifted from hexciri-apply-fingerprint-pam"
    assert sudo_pam.TTY_GATE.decode() in helper_text, "tty gate drifted from hexciri-apply-fingerprint-pam"

# names: slots get stable numbers, renames stick, removed slots prune.
with tempfile.TemporaryDirectory() as d:
    os.environ["XDG_DATA_HOME"] = d
    store = names.Names("Goodix")
    rows = store.sync(["right-index-finger", "left-thumb"])
    assert rows == {"right-index-finger": (1, None), "left-thumb": (2, None)}, rows
    store.rename("right-index-finger", "Index")
    rows = store.sync(["right-index-finger", "left-thumb", "right-thumb"])
    assert rows["right-index-finger"] == (1, "Index"), rows
    assert rows["right-thumb"][0] == 3, rows
    rows = store.sync(["left-thumb"])  # the other two slots pruned
    assert rows == {"left-thumb": (2, None)}, rows
    db = sqlite3.connect(Path(d) / "hexciri/fingerprint-names.sqlite3")
    assert db.execute("SELECT COUNT(*) FROM names").fetchone()[0] == 1
print("fingerprint backend fixtures passed (sudo_pam enable/disable/FIDO/custom + names sync/rename/prune)")
