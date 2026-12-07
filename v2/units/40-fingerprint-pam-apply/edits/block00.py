import os
import sys

root = sys.argv[1]
changed = []
SETUP_REL = "bin/hexciri-setup-security-fingerprint"
try:
    with open(root + "/" + SETUP_REL) as f:
        s = f.read()
except FileNotFoundError:
    print("WARN: %s not in fork output, skipping (setup refactor)" % SETUP_REL)
    s = None
if s is not None:
    # Delete setup_pam_config structurally, not by literal match: the
    # live fork's function carries a Hexciri-only SDDM section after the
    # polkit block that the PR's upstream text does not have, so a
    # literal delete silently skips and the drift guard fires (live
    # failure 2026-11-26). The SDDM section is dead post-greetd (patch
    # 179; Wave 3 dropped 06's SDDM insert, so there is no SDDM section
    # to keep and no marker to anchor on), and sudo/polkit now live in
    # the helper — so the whole function goes. The first "\n}\n" after
    # fn_start is the function's own close: the body has no other
    # standalone closing-brace line (the heredoc holds PAM lines only).
    fn_start = s.find("setup_pam_config() {")
    fn_close = s.find("\n}\n", fn_start) if fn_start != -1 else -1
    if fn_start == -1 and "setup_pam_config" not in s:
        print("setup: setup_pam_config already removed, skipping")
    elif fn_start == -1 or fn_close == -1:
        print("ERROR: setup_pam_config structure not recognised in %s (fn_start=%d fn_close=%d)" % (SETUP_REL, fn_start, fn_close), file=sys.stderr)
        sys.exit(1)
    else:
        s = s[:fn_start] + s[fn_close + 3:]
        changed.append("setup: setup_pam_config removed (sudo/polkit moved to hexciri-apply-fingerprint-pam; SDDM section dead post-greetd)")
    REPLACEMENTS = [
        ("setup: call hexciri-apply-fingerprint-pam after verified enrollment",
         "    setup_pam_config\n",
         "    hexciri-apply-fingerprint-pam\n"),
        ("setup: declare --terminal arg (panel summon not ported: no hexciri.fingerprint panel)",
         "# omarchy:summary=Set up fingerprint authentication for sudo, polkit, and lock screen\n",
         "# omarchy:summary=Set up fingerprint authentication for sudo, polkit, and lock screen\n# omarchy:args=[--terminal]\n"),
    ]
    for label, old, new in REPLACEMENTS:
        if new in s:
            print("%s: already present, skipping" % label)
            continue
        if s.count(old) != 1:
            print("ERROR: anchor not found exactly once in %s (count %d): %s" % (SETUP_REL, s.count(old), label), file=sys.stderr)
            sys.exit(1)
        s = s.replace(old, new, 1)
        changed.append(label)
    # Drift guard for the deletion above: its skip test is "old absent",
    # so a drifted block would skip the delete while the call-site edit
    # still lands, leaving a dead setup_pam_config behind. After this
    # refactor the name must occur nowhere in the file; die loud if it does.
    if "setup_pam_config" in s:
        print("ERROR: setup_pam_config still present in %s after the refactor (block drifted?)" % SETUP_REL, file=sys.stderr)
        sys.exit(1)
    with open(root + "/" + SETUP_REL, "w") as f:
        f.write(s)
with open(os.environ["PY_COUNT_FILE"], "w") as f:
    f.write(str(len(changed)))
for label in changed:
    print("patched: %s" % label)
print("fingerprint-pam-apply python edits: %d" % len(changed))
