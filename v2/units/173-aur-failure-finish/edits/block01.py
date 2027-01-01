import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (path, label))
        return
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


AUR = "bin/hexciri-update-aur-pkgs"

# Upstream #23207: pacman -Qem lists every foreign package, including ones that
# are really repo packages installed locally. Only locally built AUR packages
# should go through yay, and --pending lets the update ask before prompting.
edit(AUR,
     """unset GOROOT GOBIN
""",
     """unset GOROOT GOBIN

mode="run"
for arg in "$@"; do
  case $arg in
    --pending) mode="pending" ;;
    *) echo "Unknown option: $arg" >&2; exit 1 ;;
  esac
done

is_repo_origin() {
  local validated=$1 packager=$2

  # Locally built AUR packages install via pacman -U with no repo validation.
  # Synced repository packages record Signature, SHA-256 Sum, or MD5 Sum.
  if [[ $validated != "None" ]]; then
    return 0
  fi

  # Also exclude distro-built packages installed locally without a signature.
  case "${packager,,}" in
    "hexciri "*|"hexciri<"*|*@hexciri.org\\>|"omarchy "*|"omarchy<"*|*@omarchy.org\\>|"arch linux"*|*@archlinux.org\\>|*@archlinuxarm.org\\>)
      return 0
      ;;
  esac

  return 1
}

err_file=$(mktemp)
trap 'rm -f "$err_file"' EXIT

pacman_rc=0
foreign_info=$(COLUMNS=0 LC_ALL=C pacman -Qmi 2>"$err_file") || pacman_rc=$?
[[ ! -s $err_file ]] || cat "$err_file" >&2
if (( pacman_rc != 0 )); then
  if (( pacman_rc == 1 )) && [[ -z $foreign_info ]] && ! grep -qv '^warning:' "$err_file"; then
    if [[ $mode == "pending" ]]; then exit 1; else exit 0; fi
  fi
  exit "$pacman_rc"
fi

pkg_name=""
pkg_packager=""
pkg_reason=""
pkg_validated=""
eligible_explicit=()
skipped_repo=()

record_foreign_pkg() {
  [[ -n $pkg_name ]] || return 0
  if is_repo_origin "$pkg_validated" "$pkg_packager"; then
    skipped_repo+=("$pkg_name")
  elif [[ $pkg_reason == "Explicitly installed" ]]; then
    eligible_explicit+=("$pkg_name")
  fi
  pkg_name=""
  pkg_packager=""
  pkg_reason=""
  pkg_validated=""
}

while IFS= read -r line; do
  if [[ -z $line ]]; then
    record_foreign_pkg
  elif [[ $line =~ ^(Name|Packager|Install\\ Reason|Validated\\ By)[[:space:]]+:[[:space:]]*(.*)$ ]]; then
    case "${BASH_REMATCH[1]}" in
      Name) record_foreign_pkg; pkg_name=${BASH_REMATCH[2]} ;;
      Packager) pkg_packager=${BASH_REMATCH[2]} ;;
      "Install Reason") pkg_reason=${BASH_REMATCH[2]} ;;
      "Validated By") pkg_validated=${BASH_REMATCH[2]} ;;
    esac
  fi
done <<<"$foreign_info"
record_foreign_pkg

_ignore_pkgs="gcc14,gcc14-libs"
# Also skip any foreign package that a [hexciri] repo package replaces, so
# yay never tries to rebuild a legacy AUR package (e.g. maplemono-nf-unhinted
# or maple-mono-nf) against the [hexciri] replacement.
repo_replaced=()
if hexciri_repo_pkgs=$(pacman -Slq hexciri 2>/dev/null) && [[ -n $hexciri_repo_pkgs ]]; then
  mapfile -t _hexciri_replaces < <(
    LC_ALL=C pacman -Si $hexciri_repo_pkgs 2>/dev/null |
      awk -F: '/^Replaces[[:space:]]*:/ { sub(/^[^:]+:[[:space:]]*/, ""); gsub(/[[:space:]]+/, "\\n"); print }' |
      grep -vxE 'None|' | sort -u || true
  )
  for _r in "${_hexciri_replaces[@]}"; do
    if printf '%s\\n' "${eligible_explicit[@]}" | grep -qxF -- "$_r"; then
      repo_replaced+=("$_r")
    fi
  done
  # Filter replaced packages out of eligible_explicit as well so --pending
  # doesn't advertise them as AUR updates.
  if (( ${#repo_replaced[@]} > 0 )); then
    _filtered_eligible=()
    for _e in "${eligible_explicit[@]}"; do
      if ! printf '%s\\n' "${repo_replaced[@]}" | grep -qxF -- "$_e"; then
        _filtered_eligible+=("$_e")
      fi
    done
    eligible_explicit=("${_filtered_eligible[@]}")
    _ignore_pkgs+=",$(IFS=,; echo "${repo_replaced[*]}")"
    [[ $mode == "pending" ]] || echo "Skipping AUR packages replaced by [hexciri]: ${repo_replaced[*]}"
  fi
fi
if (( ${#skipped_repo[@]} > 0 )); then
  _ignore_pkgs+=",$(IFS=,; echo "${skipped_repo[*]}")"
  echo "Skipping non-AUR foreign packages: ${skipped_repo[*]}"
fi

if [[ $mode == "pending" ]]; then
  if (( ${#eligible_explicit[@]} > 0 )); then
    printf '%s\\n' "${eligible_explicit[@]}"
    exit 0
  fi
  exit 1
fi
""",
     "AUR: only locally built foreign packages count")

edit(AUR,
     "if pacman -Qem >/dev/null; then\n",
     "if (( ${#eligible_explicit[@]} > 0 )); then\n",
     "AUR: use the eligible list")

edit(AUR,
     'yay -Sua --noconfirm --cleanafter --ignore gcc14,gcc14-libs >"$_aur_log" 2>&1',
     'yay -Sua --noconfirm --cleanafter --ignore "$_ignore_pkgs" >"$_aur_log" 2>&1',
     "AUR: ignore repo-origin foreign packages")

print("AUR provenance filtering: %d edits applied" % changed)
