import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-network-wifi"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = '''        sel_proc = run_cmd(
            ["nmcli", "-e", "no", "-g", "802-11-wireless.band", "connection", "show", "uuid", con_uuid]
        )
        if sel_proc.returncode == 0:
            selected = band_from_nm(sel_proc.stdout)
'''
new1 = '''        sel_proc = run_cmd(
            ["nmcli", "-e", "no", "-g", "802-11-wireless.band", "connection", "show", "uuid", con_uuid]
        )
        selected = band_from_nm(sel_proc.stdout) if sel_proc.returncode == 0 else None
'''
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if "selected = band_from_nm(sel_proc.stdout) if sel_proc.returncode == 0 else None" not in s:
        sys.exit("ERROR: network-wifi read_band_info_for anchor not found")

old2 = '''    proc = run_cmd([omarchy_bin("hexciri-network-band")])
    info = {"current": "", "selected": "auto", "available": []}
    if proc.returncode != 0:
        return info
    for line in proc.stdout.splitlines():
'''
new2 = '''    proc = run_cmd([omarchy_bin("omarchy-network-band")], check=True)
    info = {"current": "", "selected": "auto", "available": []}
    for line in proc.stdout.splitlines():
'''
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if "run_cmd([omarchy_bin(\"omarchy-network-band\")], check=True)" not in s:
        sys.exit("ERROR: network-wifi read_band_info anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: network-wifi distinguishes failed band lookups (#24833)")
