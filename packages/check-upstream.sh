#!/usr/bin/env bash
# Check pinned upstream commits (and release tags for release-tracked packages)
# and update each PKGBUILD when upstream moved. Emits changed=true|false to
# GITHUB_OUTPUT when set.
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
changed=false

for pkg in hyprtoolkit hyprsm hyprcalc hyprshot hwe; do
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

for pkg in maplemono-nf; do
  file="$root/$pkg/PKGBUILD"
  upstream="$(sed -n 's/^_upstream=//p' "$file")"
  tag="$(sed -n 's/^_tag=//p' "$file")"
  variant="$(sed -n 's/^_variant=//p' "$file")"
  [[ -n $upstream && -n $tag && -n $variant ]] || {
    echo "ERROR: missing _upstream, _tag, or _variant in $file" >&2
    exit 1
  }

  release_json="$(mktemp)"
  curl_args=(-fsSL -H "Accept: application/vnd.github+json")
  if [[ -n ${GH_TOKEN:-} ]]; then
    curl_args+=(-H "Authorization: Bearer ${GH_TOKEN}")
  fi
  curl "${curl_args[@]}" "https://api.github.com/repos/${upstream}/releases/latest" -o "$release_json"

  parsed="$(python3 - "$release_json" "$variant" <<'PY'
import json, sys

data = json.load(open(sys.argv[1], encoding="utf-8"))
asset_name = sys.argv[2] + ".zip"
tag = data.get("tag_name", "")
digest = ""
url = ""
for asset in data.get("assets", []):
    if asset.get("name") == asset_name:
        raw_digest = asset.get("digest") or ""
        if raw_digest.startswith("sha256:"):
            digest = raw_digest.split(":", 1)[1]
        url = asset.get("browser_download_url") or ""
        break
if not tag or not url:
    sys.exit(f"missing release tag or asset {asset_name}")
print(f"{tag}\t{digest}\t{url}")
PY
)"
  rm -f "$release_json"

  IFS=$'\t' read -r latest_tag latest_sha asset_url <<< "$parsed"
  if [[ $latest_tag != "$tag" ]]; then
    if [[ ! $latest_sha =~ ^[0-9a-f]{64}$ ]]; then
      asset_tmp="$(mktemp)"
      curl -fsSL "$asset_url" -o "$asset_tmp"
      latest_sha="$(sha256sum "$asset_tmp" | awk '{ print $1 }')"
      rm -f "$asset_tmp"
    fi
    new_pkgver="${latest_tag#v}"
    new_pkgver="${new_pkgver//-/.}"
    sed -i \
      -e "s/^_tag=.*/_tag=$latest_tag/" \
      -e "s/^pkgver=.*/pkgver=$new_pkgver/" \
      -e "s/^pkgrel=.*/pkgrel=1/" \
      -e "s/^sha256sums=.*/sha256sums=('$latest_sha')/" \
      "$file"
    echo "$pkg: $tag -> $latest_tag (pkgver=$new_pkgver, sha256=${latest_sha:0:12}...)"
    changed=true
  else
    echo "$pkg: $tag (up to date)"
  fi
done

if [[ -n ${GITHUB_OUTPUT:-} ]]; then
  printf 'changed=%s\n' "$changed" >>"$GITHUB_OUTPUT"
fi
