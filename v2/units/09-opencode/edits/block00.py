import sys
path = sys.argv[1]
with open(path) as f:
    s = f.read()
old = """  agent_present() { user_install || mise where "$agent_tool" &>/dev/null; }"""
new = """  # A system install counts too: v1 installed opencode with pacman, and
  # a /usr/bin binary is a real install, not a mise shim. Only mise's own
  # shims and command wrappers are skipped, as in
  # hexciri-agent-account-add's cli_missing().
  system_install() {
    local mise_data=${MISE_DATA_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/mise}
    local dir path=""
    local IFS=:
    for dir in $PATH; do
      if [[ $dir != "$mise_data/command-wrappers/bin" && $dir != "$mise_data/shims" ]]; then
        path+="${path:+:}$dir"
      fi
    done
    PATH=$path type -P "$agent" >/dev/null
  }
  agent_present() { user_install || system_install || mise where "$agent_tool" &>/dev/null; }"""
assert 'agent_present() { user_install || system_install || mise where' in s or s.count(old) == 1, "default-agent agent_present anchor not found exactly once"
s = s.replace(old, new, 1)
# agent_install runs even when agent_present is true (it is the step
# after the present check, for --select and for the menu path), so a
# system install must skip the mise install too, or `mise use -g
# opencode` would download a mise copy over the pacman one.
old_install = """  agent_install() {
    user_install && return"""
new_install = """  agent_install() {
    # A system install is a real install too (pacman opencode, v1): do
    # not mise-install over it just because it is not in ~/.local/bin.
    user_install || system_install && return"""
assert "user_install || system_install && return" in s or s.count(old_install) == 1, "default-agent agent_install anchor not found exactly once"
s = s.replace(old_install, new_install, 1)
with open(path, "w") as f:
    f.write(s)
print("default-agent: system binary counts as present (pacman opencode, v1 behaviour)")
