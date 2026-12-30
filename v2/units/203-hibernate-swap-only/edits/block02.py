import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hibernation-available"

with open(fp, encoding="utf-8") as f:
    s = f.read()

# Add RESUME_REBUILD_PENDING variable.
old_var = 'RESUME_CONF_PATH="${HEXCIRI_RESUME_CONF_PATH:-/etc/mkinitcpio.conf.d/omarchy_resume.conf}"\n'
new_var = ('RESUME_CONF_PATH="${HEXCIRI_RESUME_CONF_PATH:-/etc/mkinitcpio.conf.d/omarchy_resume.conf}"\n'
           'RESUME_REBUILD_PENDING="${HEXCIRI_RESUME_REBUILD_PENDING:-/var/lib/omarchy/hibernation-resume-rebuild}"\n')
if old_var in s and new_var not in s:
    s = s.replace(old_var, new_var, 1)
    print("patched: hibernation-available adds RESUME_REBUILD_PENDING")
elif new_var in s:
    print("hibernation-available RESUME_REBUILD_PENDING: already present, skipping")
else:
    sys.exit("ERROR: hibernation-available variable anchor not found")

# Update the condition.
old_cond = 'if [[ ! -r $SYS_POWER_PATH/state || ! -r $SYS_POWER_PATH/image_size ]]; then\n  exit 1\nfi\n'
new_cond = 'if [[ -e $RESUME_REBUILD_PENDING || ! -r $SYS_POWER_PATH/state || ! -r $SYS_POWER_PATH/image_size ]]; then\n  exit 1\nfi\n'
if old_cond in s:
    s = s.replace(old_cond, new_cond, 1)
    print("patched: hibernation-available waits for resume image rebuild (#25862)")
elif new_cond in s:
    print("hibernation-available rebuild check: already present, skipping")
else:
    sys.exit("ERROR: hibernation-available condition anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
