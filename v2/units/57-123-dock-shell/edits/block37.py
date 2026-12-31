import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-hyprland-workspace-layout-default"

with open(fp, encoding="utf-8") as f:
    s = f.read()

old1 = 'mkdir -p "$MODES_DIR"\n'
new1 = 'mkdir -p "$MODES_DIR" || exit 1\n'
if old1 in s:
    s = s.replace(old1, new1, 1)
else:
    if new1 not in s:
        sys.exit("ERROR: mkdir anchor not found")

old2 = '  current=$(hexciri-hyprland-workspace-layout-current "$workspace")\n'
new2 = '  current=$(hexciri-hyprland-workspace-layout-current "$workspace") || exit 1\n'
if old2 in s:
    s = s.replace(old2, new2, 1)
else:
    if new2 not in s:
        sys.exit("ERROR: current anchor not found")

old3 = '    printf \'o.workspace_mode({ workspace = "%s", mode = "%s" })\\n\' "$workspace" "$current" >"$MODES_DIR/$workspace.lua"\n'
new3 = '    printf \'o.workspace_mode({ workspace = "%s", mode = "%s" })\\n\' "$workspace" "$current" >"$MODES_DIR/$workspace.lua" || exit 1\n'
if old3 in s:
    s = s.replace(old3, new3, 1)
else:
    if new3 not in s:
        sys.exit("ERROR: printf workspace anchor not found")

old4 = '  grep -qx -- "$workspace" <<<"$busy" || rm -f "$mode_file"\n'
new4 = '  grep -qx -- "$workspace" <<<"$busy" || rm -f "$mode_file" || exit 1\n'
if old4 in s:
    s = s.replace(old4, new4, 1)
else:
    if new4 not in s:
        sys.exit("ERROR: rm anchor not found")

# Reorder: save default before dropping empty workspace overrides.
old5 = '''for mode_file in "$MODES_DIR"/[0-9]*.lua; do
  [[ -f $mode_file ]] || continue
  workspace=$(basename "$mode_file" .lua)
  grep -qx -- "$workspace" <<<"$busy" || rm -f "$mode_file" || exit 1
done

# Saved even for dwindle, so the choice also wins over a layout set in the
# user's own looknfeel. Workspaces given a layout with Super + L keep theirs.
printf 'o.workspace_mode({ default = "%s" })\\n' "$1" >"$DEFAULT_FILE"
'''
new5 = '''# Saved even for dwindle, so the choice also wins over a layout set in the
# user's own looknfeel. Only drop empty workspace overrides once the new default is saved.
printf 'o.workspace_mode({ default = "%s" })\\n' "$1" >"$DEFAULT_FILE" || exit 1

for mode_file in "$MODES_DIR"/[0-9]*.lua; do
  [[ -f $mode_file ]] || continue
  workspace=$(basename "$mode_file" .lua)
  grep -qx -- "$workspace" <<<"$busy" || rm -f "$mode_file" || exit 1
done
'''
if old5 in s:
    s = s.replace(old5, new5, 1)
else:
    if 'printf \'o.workspace_mode({ default = "%s" })\\n\' "$1" >"$DEFAULT_FILE" || exit 1' not in s:
        sys.exit("ERROR: reorder anchor not found")

with open(fp, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: workspace-layout-default saves before dropping overrides (#25472)")
