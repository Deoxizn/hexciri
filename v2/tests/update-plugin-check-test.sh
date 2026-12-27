#!/bin/bash
# Focused test for hexciri-update-hexciri's plugin report section.
#
# Runs the real wrapper with --sync-only against a throwaway local git
# checkout and a stub hexciri-plugin-update, covering:
#   - --check rc 1 ("Plugins are up to date.") does not report updates
#   - --check rc 0 with plugin lines reports them as available, not applied
#   - --check rc 2 (failure) stays silent
#
# Run: bash v2/tests/update-plugin-check-test.sh [WRAPPER]
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
wrapper="${1:-/usr/share/hexciri/bin/hexciri-update-hexciri}"
[ -f "$wrapper" ] || { echo "ERROR: $wrapper not found" >&2; exit 1; }

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
export GIT_AUTHOR_NAME=Test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=Test GIT_COMMITTER_EMAIL=test@example.com

remote="$tmp/remote.git"
seed="$tmp/seed"
checkout="$tmp/checkout"
git init -q --bare "$remote"
git init -q "$seed"
git -C "$seed" checkout -q -b nyx
mkdir -p "$seed/v2/units" "$seed/v2/lib" "$seed/v2/repacks"
printf '#!/bin/bash\n' > "$seed/v2/install.sh"
printf '# apply\n' > "$seed/v2/units/apply.sh"
printf '# lib\n' > "$seed/v2/lib/unit-lib.sh"
printf '# wrapper\n' > "$seed/v2/hexciri-update-hexciri"
git -C "$seed" add v2
git -C "$seed" commit -q -m fixture
git -C "$seed" push -q "$remote" nyx
git clone -q --branch nyx "$remote" "$checkout"

mkdir -p "$tmp/stub"
cat > "$tmp/stub/hexciri-plugin-update" <<'EOF'
#!/bin/bash
case "${PLUGIN_CHECK_CASE:-uptodate}" in
  uptodate)
    echo "Plugins are up to date."
    exit 1
    ;;
  available)
    printf '%s\n' "acme.weather: 1 new commit" "other.plugin: 2 commits"
    exit 0
    ;;
  fail)
    echo "hexciri-plugin-update: fetch failed for 'bad.plugin'" >&2
    exit 2
    ;;
esac
exit 2
EOF
chmod +x "$tmp/stub/hexciri-plugin-update"

run_case() {
  local case_name="$1"
  set +e
  out="$(env HEXCIRI_NYX_CHECKOUT="$checkout" HEXCIRI_UPDATE_DETAIL_LOG="$tmp/detail.log" \
    PATH="$tmp/stub:/usr/bin:/bin" PLUGIN_CHECK_CASE="$case_name" \
    bash "$wrapper" --sync-only 2>"$tmp/stderr")"
  rc=$?
  set -e
}

fail=0
check() { if eval "$2"; then echo "ok: $1"; else echo "FAIL: $1"; fail=1; fi; }

run_case uptodate
check "up-to-date check keeps wrapper exit 0" '[[ $rc -eq 0 ]]'
check "up-to-date check does not say updates are available" '[[ $out != *"Plugin updates are available"* ]]'
check "up-to-date message is not echoed as a plugin update" '[[ $out != *"Plugins are up to date."* ]]'
check "up-to-date check still reports repo sync" '[[ $out == *"Hexciri repo synced"* || $out == *"Hexciri repo is up to date"* ]]'

run_case available
check "update-available check keeps wrapper exit 0" '[[ $rc -eq 0 ]]'
check "update-available prints the heading" '[[ $out == *"Plugin updates are available and were not applied:"* ]]'
check "update-available lists each plugin indented" '[[ $out == *"  acme.weather: 1 new commit"* && $out == *"  other.plugin: 2 commits"* ]]'
check "update-available prints review and reload hints" '[[ $out == *"Plugins are third-party code running in the shell. Review with: hexciri plugin update"* && $out == *"Then reload with: hexciri restart shell"* ]]'

run_case fail
check "failed check keeps wrapper exit 0" '[[ $rc -eq 0 ]]'
check "failed check stays silent about plugin updates" '[[ $out != *"Plugin updates are available"* && $out != *"Plugins are up to date."* ]]'

if [ "$fail" -ne 0 ]; then
  echo "--- last output ---"
  printf '%s\n' "$out"
  exit 1
fi
echo "update plugin check test passed"
