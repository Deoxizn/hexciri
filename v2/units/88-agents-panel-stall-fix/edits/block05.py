import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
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


# mise is gone: an agent CLI comes from pacman/AUR or is already on PATH.
edit("bin/hexciri-agent-account-exec",
     """if ! agent_binary=$(type -P "$provider"); then
  # A mise dispatcher can exist before its CLI or first-run installer does.
  # Hexciri declares these agents, so installing one leaves the user's config
  # alone. A user who removed the preinstalls selects it in their own config.
  export MISE_MINIMUM_RELEASE_AGE=0
  if hexciri-mise-default-tools declares "$provider"; then
    mise install --quiet "$provider"
  else
    mise use -g --quiet "$provider"
  fi
  agent_binary=$(mise which "$provider")
fi
""",
     """if ! agent_binary=$(type -P "$provider"); then
  echo "Agent '$provider' is not installed. Install it with pacman or the AUR." >&2
  exit 1
fi
""",
     "account exec resolves the agent from PATH")

edit("bin/hexciri-agent-account-add",
     """  if hexciri-mise-default-tools declares "$package"; then
    install_cli env MISE_MINIMUM_RELEASE_AGE=0 mise install "$package"
  else
    install_cli env MISE_MINIMUM_RELEASE_AGE=0 mise use -g "$package"
  fi || fail "$(hexciri-i18n agents.installCliFailed "$name")"
""",
     """  hexciri-pkg-add "$package" 2>/dev/null || hexciri-pkg-aur-add "$package" 2>/dev/null ||
    fail "$(hexciri-i18n agents.installCliFailed "$name")"
""",
     "account add installs the CLI from pacman/AUR")

print("agent CLI resolution: %d edits applied" % changed)
