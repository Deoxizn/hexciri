import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-launch-shell"
changed = 0


def edit(old, new, label):
    global changed
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


# Upstream #22913: Quickshell keeps every exited instance's runtime dir, logs
# and all, so a crash loop fills the runtime tmpfs until nothing can start.
edit("""  shell_pid=""
  return $status
}

# A compositor busy reconfiguring outputs can miss a query without being gone,
""",
     """  shell_pid=""
  return $status
}

# Quickshell never removes an instance's runtime dir when the instance exits, so
# every restart leaves its logs behind and a crash loop fills the runtime tmpfs
# until nothing in the session can start. The shell's output is in the journal:
# remove the dir, and the by-shell link to it, of each dead instance of this
# shell. Quickshell tells the dead from the live by the instance lock, which
# names an instance only once that instance holds it, so one that is still
# starting is never listed. Instances of other configs are not listed either.
# A by-pid link is left: a new instance may own the pid by then.
prune_dead_instances() {
  local runtime=$XDG_RUNTIME_DIR/quickshell instances line id
  local dead_header='^Instance ([[:alnum:]]+) \\(dead\\):$'

  [[ -d $runtime/by-id ]] || return 0

  # Only the text listing marks dead instances. A second query can miss a live
  # instance while a launch replaces the config's registry link.
  instances=$(NO_COLOR=1 quickshell list -p "$HEXCIRI_PATH/shell" --any-display --show-dead 2>/dev/null) || return 0

  while IFS= read -r line; do
    if [[ $line =~ $dead_header ]]; then
      id=${BASH_REMATCH[1]}
      rm -rf -- "$runtime/by-id/$id" "$runtime/by-shell/"*"/$id"
    fi
  done <<<"$instances"
}

# A compositor busy reconfiguring outputs can miss a query without being gone,
""",
     "prune dead Quickshell instances")

edit("""trap stop HUP INT TERM
""",
     """trap stop HUP INT TERM

# The last shell's runtime dir goes once the launcher is done with it: nothing
# launches after it to prune it.
trap prune_dead_instances EXIT
""",
     "prune on launcher exit")

edit("""while true; do
  # A signal during the backoff only reaches the trap once the sleep is over.
""",
     """while true; do
  # Ahead of the check below, so a signal that arrives during the prune is seen
  # before a shell is started.
  prune_dead_instances

  # A signal during the backoff only reaches the trap once the sleep is over.
""",
     "prune before each launch")

print("dead Quickshell prune: %d edits applied" % changed)
