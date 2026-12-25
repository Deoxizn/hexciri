#!/usr/bin/env bash
# Check the pinned upstream commits and update _commit in each PKGBUILD when
# upstream main moved. Emits changed=true|false to GITHUB_OUTPUT when set.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
changed=false

for pkg in hyprgraphics8 hyprtoolkit hyprsm hyprcalc hyprshot; do
  file="$root/$pkg/PKGBUILD"
  upstream="$(sed -n 's/^_upstream=//p' "$file")"
  commit="$(sed -n 's/^_commit=//p' "$file")"
  [[ -n $upstream && -n $commit ]] || {
    echo "ERROR: missing _upstream or _commit in $file" >&2
    exit 1
  }
  latest="$(git ls-remote "https://github.com/${upstream}.git" refs/heads/main | awk 'NR == 1 { print $1 }')"
  if [[ ! $latest =~ ^[0-9a-f]{40}$ ]]; then
    echo "ERROR: could not read upstream main for $upstream" >&2
    exit 1
  fi
  if [[ $latest != "$commit" ]]; then
    sed -i "s/^_commit=.*/_commit=$latest/" "$file"
    echo "$pkg: $commit -> $latest"
    changed=true
  else
    echo "$pkg: $commit (up to date)"
  fi
done

if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  printf 'changed=%s\n' "$changed" >>"$GITHUB_OUTPUT"
fi
