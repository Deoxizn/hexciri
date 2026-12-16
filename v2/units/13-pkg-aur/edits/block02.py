import sys

root = sys.argv[1]
fp = root + "/bin/hexciri-pkg-add"

# Upstream #23311: pacman's "exists in filesystem" refusal is common after an
# interrupted install. Keep pacman's error and add capped, non-destructive
# guidance instead of leaving the user with a wall of paths.
OLD = """if hexciri-pkg-missing "${packages[@]}"; then
  if (( EUID == 0 )); then
    pacman -S --noconfirm --needed -- "${packages[@]}" || exit 1
  else
    sudo pacman -S --noconfirm --needed -- "${packages[@]}" || exit 1
  fi
fi
"""
NEW = """report_file_conflicts() {
  local errors=$1
  local conflict_pattern='^[^:]+: .+ exists in filesystem( \\(owned by .+\\))?$'
  local -a conflict_lines=()
  local line max_shown=10 shown=0 total

  mapfile -t conflict_lines < <(grep -E "$conflict_pattern" "$errors" || true)
  total=${#conflict_lines[@]}
  (( total > 0 )) || return 0

  echo -e "\\e[33m\\nExisting files blocked installing packages (nothing was overwritten or deleted):\\e[0m" >&2
  for line in "${conflict_lines[@]}"; do
    if (( shown < max_shown )); then
      printf '  %s\\n' "$line" >&2
      shown=$((shown + 1))
    else
      break
    fi
  done
  if (( total > max_shown )); then
    printf '  ... and %d more (see the pacman output above)\\n' "$((total - max_shown))" >&2
  fi

  cat >&2 <<'EOF'

Pacman stopped because files already exist at these paths. This often happens
after an interrupted install left files behind without updating the package
database.

To investigate without overwriting anything:
  pacman -Qo <path>               # check whether a package owns the file
  tail -n 50 /var/log/pacman.log  # check for an earlier interrupted install

If a file is owned by another package, resolve that package conflict instead of
deleting files. If no package owns it and you confirm it is leftover from an
interrupted install (not your own data), move it aside and retry.
EOF
}

if hexciri-pkg-missing "${packages[@]}"; then
  errors=$(mktemp) || exit 1
  status=0

  finish_pacman() {
    cat "$errors" >&2
    if (( status != 0 )); then
      report_file_conflicts "$errors"
    fi
    rm -f "$errors"
  }
  trap finish_pacman EXIT

  if (( EUID == 0 )); then
    LC_ALL=C pacman -S --noconfirm --needed -- "${packages[@]}" 2>"$errors" || status=$?
  else
    sudo env LC_ALL=C pacman -S --noconfirm --needed -- "${packages[@]}" 2>"$errors" || status=$?
  fi
  finish_pacman
  trap - EXIT

  if (( status != 0 )); then
    exit 1
  fi
fi
"""

with open(fp) as f:
    s = f.read()
if OLD not in s and NEW in s:
    print("pkg-add file conflict report: already present, skipping")
else:
    if s.count(OLD) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): pkg-add pacman block" % (fp, s.count(OLD)), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(OLD, NEW, 1))
    print("patched: pkg-add explains file conflicts without overwriting")
print("pkg-add conflicts: done")
