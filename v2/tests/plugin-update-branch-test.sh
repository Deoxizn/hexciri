#!/bin/bash
# Focused test for hexciri-plugin-update fetching the checked-out branch.
#
# Builds a local bare remote with HEAD on main while the plugin checkout
# tracks a diverged nyx branch, then verifies --check and update use nyx.
#
# Run: bash v2/tests/plugin-update-branch-test.sh [HEXCIRI_TREE]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
tree="${1:-/usr/share/hexciri}"
script="$tree/bin/hexciri-plugin-update"
[ -f "$script" ] || { echo "ERROR: $script not found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export HOME="$tmp/home"
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com
mkdir -p "$HOME/.config/hexciri/plugins" "$tmp/stub"
cat > "$tmp/stub/hexciri-shell" <<'EOF'
#!/bin/bash
exit 0
EOF
cat > "$tmp/stub/hexciri-plugin-validate" <<'EOF'
#!/bin/bash
exit 0
EOF
chmod +x "$tmp/stub/hexciri-shell" "$tmp/stub/hexciri-plugin-validate"
export PATH="$tmp/stub:/usr/bin:/bin"

remote="$tmp/remote.git"
seed="$tmp/seed"
plugin="$HOME/.config/hexciri/plugins/acme.weather"

git init -q --bare "$remote"
git init -q "$seed"
git -C "$seed" checkout -q -b main
printf 'base\n' > "$seed/plugin.txt"
git -C "$seed" add plugin.txt
git -C "$seed" commit -q -m base
git -C "$seed" push -q "$remote" main

# The plugin's fork branch diverges from main.
git -C "$seed" checkout -q -b nyx
printf 'nyx\n' > "$seed/plugin.txt"
git -C "$seed" commit -q -am nyx
git -C "$seed" push -q "$remote" nyx

# The remote default branch moves on without nyx.
git -C "$seed" checkout -q main
printf 'main-only\n' > "$seed/main-only.txt"
git -C "$seed" add main-only.txt
git -C "$seed" commit -q -m main-update
git -C "$seed" push -q "$remote" main
git --git-dir="$remote" symbolic-ref HEAD refs/heads/main

git clone -q --branch nyx "$remote" "$plugin"

fail=0
check() { if eval "$2"; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }
run() {
  set +e
  out="$("$@" 2>&1)"
  rc=$?
  set -e
}

run "$script" --check acme.weather
check "--check reports current nyx checkout up to date" '[[ $rc -eq 1 && $out == *"Plugins are up to date."* ]]'
check "--check does not report main's commit as behind" '[[ $out != *"acme.weather:"* ]]'

run "$script" acme.weather --yes
check "update reports nyx checkout up to date" '[[ $rc -eq 0 && $out == *"acme.weather is up to date."* ]]'

# New nyx commit after the clone must be seen and fast-forwarded.
git -C "$seed" checkout -q nyx
printf 'nyx2\n' > "$seed/plugin.txt"
git -C "$seed" commit -q -am nyx2
git -C "$seed" push -q "$remote" nyx
new_nyx="$(git -C "$seed" rev-parse nyx)"

run "$script" --check acme.weather
check "--check reports the new nyx commit" '[[ $rc -eq 0 && $out == *"acme.weather: 1 new commit"* && $out != *"local commits in the way"* ]]'

run "$script" acme.weather --yes
check "update fast-forwards the nyx checkout" '[[ $rc -eq 0 && $out == *"Updated acme.weather."* ]]'
check "checkout stays on nyx at the new commit" '[[ $(git -C "$plugin" branch --show-current) == nyx && $(git -C "$plugin" rev-parse HEAD) == "$new_nyx" && $(cat "$plugin/plugin.txt") == nyx2 ]]'

if [ "$fail" -ne 0 ]; then
  echo "--- last script output ---"
  echo "${out:-}"
  exit 1
fi
echo "plugin update branch test passed"
