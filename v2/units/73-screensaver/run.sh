#!/usr/bin/env bash
# Unit 73-screensaver: screensaver 1.3.1 + ttfx 0.5.1 built from source (cargo, omarchy->hexciri renames) + System > Screensaver menu row restored (legacy patch 73).
#
# Phase 4 shape: the legacy patch body below is verbatim from the
# patch (minus its env-default header, which the runner + unit-lib
# replace); run.sh runs as a subprocess of the runner, so the patch's
# `exit 0` fallback paths only exit the unit, never the run. The unit
# never touches install.sh itself.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-73}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
CHANGED=0
SS_VER="1.3.1"
TTFX_VER="0.5.1"
SS_SHA="7bd9b75abc4fea072f63dec3a8fc339eee282bd1aca148a27a979766b657ff61"
TTFX_SHA="3f10b987b7690aa3caa2fa4f1749d8c7904e177380eff3e000d3422da8eb0134"
SS_TARBALL="${HEXCIRI_SCREENSAVER_TARBALL:-https://codeload.github.com/omacom/omarchy-screensaver/tar.gz/refs/tags/v${SS_VER}}"
TTFX_TARBALL="${HEXCIRI_TTFX_TARBALL:-https://codeload.github.com/omacom/ttfx/tar.gz/refs/tags/v${TTFX_VER}}"
# Pre-built ttfx: Omarchy rc repo package, built from the exact same
# v0.5.1 source (same codeload SHA as TTFX_SHA) with the same cargo
# build command. Pinned filename + SHA-256; the rc channel is
# deliberate (stable still ships ttfx 0.5.0-3). No GitHub release
# assets exist for ttfx, and ttfx-bin does not exist in the AUR.
TTFX_PKG_VER="0.5.1-2"
TTFX_PKG_FILE="ttfx-${TTFX_PKG_VER}-x86_64.pkg.tar.zst"
TTFX_PKG_URL="${HEXCIRI_TTFX_PKG_URL:-https://pkgs.omarchy.org/rc/x86_64/${TTFX_PKG_FILE}}"
TTFX_PKG_SHA="${HEXCIRI_TTFX_PKG_SHA:-b4371245cbd4f99f409f2c12273720ab7f54ec051ec64d043fa4cfd71eb609c6}"
SRC_DIR="${HEXCIRI_SCREENSAVER_SRC_DIR:-${HOME:?HOME is not set, cannot build the screensaver}/.cache/hexciri/screensaver-src}"
LIB_DIR="${HEXCIRI_SCREENSAVER_LIB_DIR:-/usr/lib/hexciri-screensaver}"
TTFX_BIN="${HEXCIRI_SCREENSAVER_TTFX_BIN:-/usr/local/bin/ttfx}"
SS_BIN="$LIB_DIR/hexciri-screensaver"
STAMP="$SRC_DIR/.hexciri-built"

# Extract a .pkg.tar.zst (zstd-compressed tar) into $2. Tries, in
# order: bsdtar (libarchive ships with pacman, so it is present on
# every Arch install), GNU tar --zstd, zstd piped to tar, and python3
# with the zstandard module. Returns nonzero when nothing worked; the
# caller falls back to the source build. A failed attempt wipes the
# dest dir so the next attempt starts clean.
extract_pkg_zst() {
  local pkg="$1" dest="$2"
  mkdir -p "$dest" || return 1
  if command -v bsdtar >/dev/null 2>&1; then
    if bsdtar -xf "$pkg" -C "$dest" 2>/dev/null; then return 0; fi
    rm -rf "$dest"; mkdir -p "$dest" || return 1
  fi
  if tar --zstd -xf "$pkg" -C "$dest" 2>/dev/null; then return 0; fi
  rm -rf "$dest"; mkdir -p "$dest" || return 1
  if command -v zstd >/dev/null 2>&1; then
    if zstd -dc "$pkg" 2>/dev/null | tar -xf - -C "$dest" 2>/dev/null; then return 0; fi
    rm -rf "$dest"; mkdir -p "$dest" || return 1
  fi
  if python3 -c 'import zstandard' 2>/dev/null; then
    if python3 - "$pkg" "$dest" <<'PY' 2>/dev/null; then return 0; fi
import sys, tarfile, zstandard
pkg, dest = sys.argv[1], sys.argv[2]
dctx = zstandard.ZstdDecompressor()
with open(pkg, "rb") as f:
    with dctx.stream_reader(f) as reader:
        with tarfile.open(fileobj=reader, mode="r|") as tar:
            tar.extractall(dest)
PY
  fi
  return 1
}

# Try the pre-built ttfx package from Omarchy's rc pacman repo.
# Returns 0 with ttfx installed at $TTFX_BIN on success, 1 on ANY
# failure -- the caller then falls back to the cargo source build and
# never fails the install over the download. Called in an `if`
# condition, so set -e is off inside here: every step guards itself
# with an explicit `|| { warn ...; return 1; }`.
try_install_ttfx_prebuilt() {
  local pkg="$SRC_DIR/dl/$TTFX_PKG_FILE" dir="$SRC_DIR/dl/ttfx-prebuilt" start now
  start="$(date +%s)"
  # Already installed at the pinned version (e.g. patch 110 installed
  # it from the Hexciri release, or a previous source build): do not
  # re-download it. The post-install check below still verifies it.
  if [ -x "$TTFX_BIN" ] && "$TTFX_BIN" --version 2>&1 | grep -q "$TTFX_VER"; then
    info "  patch 73: ttfx $TTFX_VER already installed, skipping the pre-built download"
    return 0
  fi
  mkdir -p "$SRC_DIR/dl" || return 1
  rm -rf "$dir"
  curl -fsSL "$TTFX_PKG_URL" -o "$pkg" 2>/tmp/hexciri-ttfx-pkg-curl.log \
    || { warn "ttfx pre-built download failed (see /tmp/hexciri-ttfx-pkg-curl.log), falling back to the source build"; return 1; }
  echo "$TTFX_PKG_SHA  $pkg" | sha256sum -c - >/dev/null 2>&1 \
    || { warn "ttfx pre-built package SHA-256 mismatch (expected $TTFX_PKG_SHA), falling back to the source build"; return 1; }
  extract_pkg_zst "$pkg" "$dir" \
    || { warn "ttfx pre-built package extraction failed (no zstd-capable tool found or corrupt package), falling back to the source build"; rm -rf "$dir"; return 1; }
  [ -x "$dir/usr/bin/ttfx" ] \
    || { warn "ttfx pre-built package has no usr/bin/ttfx, falling back to the source build"; rm -rf "$dir"; return 1; }
  "$dir/usr/bin/ttfx" --version 2>&1 | grep -q "$TTFX_VER" \
    || { warn "ttfx pre-built binary --version is not $TTFX_VER, falling back to the source build"; rm -rf "$dir"; return 1; }
  sudo install -Dm755 "$dir/usr/bin/ttfx" "$TTFX_BIN" \
    || { warn "could not install the pre-built ttfx binary, falling back to the source build"; rm -rf "$dir"; return 1; }
  # Packaged completions first; generate them from the installed
  # binary if the package ever stops shipping one.
  if [ -f "$dir/usr/share/bash-completion/completions/ttfx" ]; then
    sudo install -Dm644 "$dir/usr/share/bash-completion/completions/ttfx" /usr/share/bash-completion/completions/ttfx \
      || { warn "could not install the packaged ttfx bash completion, falling back to the source build"; rm -rf "$dir"; return 1; }
  else
    "$TTFX_BIN" --print-completion bash | sudo install -Dm644 /dev/stdin /usr/share/bash-completion/completions/ttfx \
      || { warn "could not install the ttfx bash completion, falling back to the source build"; rm -rf "$dir"; return 1; }
  fi
  if [ -f "$dir/usr/share/zsh/site-functions/_ttfx" ]; then
    sudo install -Dm644 "$dir/usr/share/zsh/site-functions/_ttfx" /usr/share/zsh/site-functions/_ttfx \
      || { warn "could not install the packaged ttfx zsh completion, falling back to the source build"; rm -rf "$dir"; return 1; }
  else
    "$TTFX_BIN" --print-completion zsh | sudo install -Dm644 /dev/stdin /usr/share/zsh/site-functions/_ttfx \
      || { warn "could not install the ttfx zsh completion, falling back to the source build"; rm -rf "$dir"; return 1; }
  fi
  sudo install -Dm644 "$dir/usr/share/licenses/ttfx/LICENSE" /usr/share/licenses/ttfx/LICENSE 2>/dev/null || true
  sudo install -Dm644 "$dir/usr/share/licenses/ttfx/NOTICE" /usr/share/licenses/ttfx/NOTICE 2>/dev/null || true
  sudo install -Dm644 "$dir/usr/share/doc/ttfx/README.md" /usr/share/doc/ttfx/README.md 2>/dev/null || true
  "$TTFX_BIN" --version 2>&1 | grep -q "$TTFX_VER" \
    || { warn "installed pre-built ttfx --version is not $TTFX_VER, falling back to the source build"; rm -rf "$dir"; return 1; }
  now="$(date +%s)"
  info "  patch 73: ttfx $TTFX_VER installed from the pre-built rc package in $((now - start))s (no cargo build)"
  rm -rf "$dir"
  return 0
}

step "Restoring the Hexciri screensaver (omarchy-screensaver $SS_VER built from source, ttfx $TTFX_VER pre-built or built from source)"

# --- FORK_OUT anchors: the rename map must already have produced the
# hexciri paths. A patch that silently rewrote these would hide a
# rename-map regression; die instead. ---
LAUNCHER="$FORK_OUT/bin/hexciri-launch-screensaver"
LOCK_BIN="$FORK_OUT/bin/hexciri-system-lock"
[ -f "$LAUNCHER" ] || die "missing FORK_OUT file: bin/hexciri-launch-screensaver (launch-* not allowlisted?)"
grep -qF 'exec /usr/lib/hexciri-screensaver/hexciri-screensaver "$@"' "$LAUNCHER" \
  || die "bin/hexciri-launch-screensaver does not exec /usr/lib/hexciri-screensaver/hexciri-screensaver (rename map did not rewrite the /usr/lib path)"
[ -f "$LOCK_BIN" ] || die "missing FORK_OUT file: bin/hexciri-system-lock (system-* not allowlisted?)"
grep -qF "[/]usr/lib/hexciri-screensaver/hexciri-screensaver" "$LOCK_BIN" \
  || die "bin/hexciri-system-lock does not pkill /usr/lib/hexciri-screensaver/hexciri-screensaver (rename map did not rewrite the /usr/lib path)"

# --- Build decision: stamp + both binaries present at the pinned
# versions means nothing to do. ---
NEED_BUILD=1
if [ "${HEXCIRI_SCREENSAVER_REBUILD:-0}" != "1" ] \
  && [ -f "$STAMP" ] && [ "$(cat "$STAMP" 2>/dev/null)" = "$SS_VER $TTFX_VER" ] \
  && [ -x "$SS_BIN" ] && [ -x "$TTFX_BIN" ]; then
  NEED_BUILD=0
  printf 'screensaver: already current (screensaver %s, ttfx %s), skipping build\n' "$SS_VER" "$TTFX_VER" >>"$_patch_log"
  info "  patch 73: screensaver already current (screensaver $SS_VER, ttfx $TTFX_VER), build skipped"
fi

if [ "$NEED_BUILD" = "1" ]; then
  BUILD_OK=0
  # Toolchain first. A failed pacman run means offline (or not Arch):
  # warn and fall through to the "binaries exist?" check below, which
  # decides whether the menu row may be restored. A pacman run that
  # claims success but leaves cargo missing is genuinely broken: die.
  if ! command -v cargo >/dev/null 2>&1 || ! command -v pkg-config >/dev/null 2>&1; then
    info "  patch 73: cargo or pkg-config missing, installing build deps (rust pkgconf libxkbcommon fontconfig)"
    if sudo pacman -S --needed --noconfirm rust pkgconf libxkbcommon fontconfig >/tmp/hexciri-screensaver-pacman.log 2>&1; then
      command -v cargo >/dev/null 2>&1 || die "pacman installed the build deps but cargo is still missing"
      command -v pkg-config >/dev/null 2>&1 || die "pacman installed the build deps but pkg-config is still missing"
    else
      warn "could not install the screensaver build deps (no network or no pacman; see /tmp/hexciri-screensaver-pacman.log), skipping the screensaver build this run"
    fi
  fi

  if command -v cargo >/dev/null 2>&1 && command -v pkg-config >/dev/null 2>&1; then
    mkdir -p "$SRC_DIR/dl"
    # ttfx second: the Hexciri release (patch 110, runs before this
    # patch) is the first fallback; here the pre-built rc package is
    # tried, cargo source build on any failure
    # (try_install_ttfx_prebuilt never dies -- it warns and
    # returns 1, and the source build below takes over).
    TTFX_PREBUILT_OK=0
    if try_install_ttfx_prebuilt; then
      TTFX_PREBUILT_OK=1
    fi
    SS_DL="$SRC_DIR/dl/omarchy-screensaver-$SS_VER.tar.gz"
    DOWNLOAD_OK=1
    curl -fsSL "$SS_TARBALL" -o "$SS_DL" 2>/tmp/hexciri-screensaver-curl.log || DOWNLOAD_OK=0
    if [ "$DOWNLOAD_OK" = "0" ]; then
      warn "could not download the screensaver sources (no network; see /tmp/hexciri-screensaver-curl.log), skipping the screensaver build this run"
    else
      # SHA-256 before extraction: a mismatch is a trust failure, die.
      echo "$SS_SHA  $SS_DL" | sha256sum -c - >/dev/null 2>&1 \
        || die "screensaver tarball SHA-256 mismatch (expected $SS_SHA)"
      SS_SRC="$SRC_DIR/omarchy-screensaver-$SS_VER"
      rm -rf "$SS_SRC"
      tar xzf "$SS_DL" -C "$SRC_DIR" || die "could not extract the screensaver tarball"
      # Codeload tarballs extract to omarchy-screensaver-<ver>.
      [ -d "$SS_SRC" ] || die "screensaver tarball did not extract to $SS_SRC"

      # Fork rename of the Rust source (see header). Every replacement
      # must match or the build dies -- a silent no-op ships a binary
      # that reads omarchy paths and calls omarchy commands.
      [ -s "$FORK_OUT/logo.txt" ] || die "FORK_OUT/logo.txt is missing or empty, cannot set the bundled fallback art"
      python3 - "$SS_SRC" "$FORK_OUT/logo.txt" <<'PY' || die "screensaver source rename failed (anchor missing -- upstream moved the string)"
import sys

src, logo = sys.argv[1], sys.argv[2]
replacements = [
    ("src/wayland.rs", "org.omarchy.screensaver", "org.hexciri.screensaver"),
    ("src/launch.rs", "org.omarchy.screensaver", "org.hexciri.screensaver"),
    ("src/launch.rs", "omarchy-toggle-enabled", "hexciri-toggle-enabled"),
    ("src/launch.rs", ".local/state/omarchy/toggles/screensaver-off",
     ".local/state/hexciri/toggles/screensaver-off"),
    ("src/launch.rs", "omarchy-shell", "hexciri-shell"),
    ("src/launch.rs", "omarchy-screensaver.lock", "hexciri-screensaver.lock"),
    ("src/options.rs", ".config/omarchy/branding/screensaver.txt",
     ".config/hexciri/branding/screensaver.txt"),
    ("src/options.rs", "omarchy-launch-screensaver", "hexciri-launch-screensaver"),
    ("src/options.rs", "Omarchy screensaver", "Hexciri screensaver"),
    ("src/main.rs", "omarchy-launch-screensaver", "hexciri-launch-screensaver"),
]
for rel, old, new in replacements:
    path = "%s/%s" % (src, rel)
    with open(path, encoding="utf-8") as f:
        data = f.read()
    count = data.count(old)
    if count == 0:
        sys.exit("anchor not found: %s in %s" % (old, rel))
    with open(path, "w", encoding="utf-8") as f:
        f.write(data.replace(old, new))
    print("  screensaver source: %s: %d x %r" % (rel, count, old))
with open(logo, encoding="utf-8") as f:
    art = f.read()
assert art.strip(), "fork logo.txt is empty"
with open("%s/assets/screensaver.txt" % src, "w", encoding="utf-8") as f:
    f.write(art)
print("  screensaver source: assets/screensaver.txt: fork logo art")
PY

      # PKGBUILD parity: fetch locked, build frozen. The screensaver's
      # Cargo.toml pins ttfx as a git dependency (tag v0.5.1), so fetch
      # needs git + network; the build itself is offline (--frozen).
      TARGET="$(uname -m)-unknown-linux-gnu"
      TTFX_SRC_OK=0
      if [ "$TTFX_PREBUILT_OK" = "1" ]; then
        info "  patch 73: ttfx $TTFX_VER already installed, skipping the source build"
      else
        # Source fallback (unchanged from the original patch): the
        # pre-built download failed somewhere above, so build ttfx
        # from its codeload tarball exactly as before.
        TTFX_DL="$SRC_DIR/dl/ttfx-$TTFX_VER.tar.gz"
        if curl -fsSL "$TTFX_TARBALL" -o "$TTFX_DL" 2>>/tmp/hexciri-screensaver-curl.log; then
          echo "$TTFX_SHA  $TTFX_DL" | sha256sum -c - >/dev/null 2>&1 \
            || die "ttfx tarball SHA-256 mismatch (expected $TTFX_SHA)"
          TTFX_SRC="$SRC_DIR/ttfx-$TTFX_VER"
          rm -rf "$TTFX_SRC"
          tar xzf "$TTFX_DL" -C "$SRC_DIR" || die "could not extract the ttfx tarball"
          # Codeload tarballs extract to ttfx-<ver>.
          [ -d "$TTFX_SRC" ] || die "ttfx tarball did not extract to $TTFX_SRC"
          info "  patch 73: building ttfx $TTFX_VER (cargo fetch + build)"
          (cd "$TTFX_SRC" && cargo fetch --locked --target "$TARGET" \
            && CARGO_TARGET_DIR="$SRC_DIR/target-ttfx" cargo build --frozen --release) \
            > /tmp/hexciri-ttfx-build.log 2>&1 \
            || { tail -20 /tmp/hexciri-ttfx-build.log >&2; die "ttfx build failed (see /tmp/hexciri-ttfx-build.log)"; }
          TTFX_BUILD="$SRC_DIR/target-ttfx/release/ttfx"
          [ -x "$TTFX_BUILD" ] || die "ttfx build produced no binary at $TTFX_BUILD"
          sudo install -Dm755 "$TTFX_BUILD" "$TTFX_BIN" || die "could not install $TTFX_BIN"
          "$TTFX_BUILD" --print-completion bash | sudo install -Dm644 /dev/stdin /usr/share/bash-completion/completions/ttfx \
            || die "could not install the ttfx bash completion"
          "$TTFX_BUILD" --print-completion zsh | sudo install -Dm644 /dev/stdin /usr/share/zsh/site-functions/_ttfx \
            || die "could not install the ttfx zsh completion"
          sudo install -Dm644 "$TTFX_SRC/LICENSE" /usr/share/licenses/ttfx/LICENSE 2>/dev/null || true
          sudo install -Dm644 "$TTFX_SRC/NOTICE" /usr/share/licenses/ttfx/NOTICE 2>/dev/null || true
          sudo install -Dm644 "$TTFX_SRC/README.md" /usr/share/doc/ttfx/README.md 2>/dev/null || true
          TTFX_SRC_OK=1
        else
          warn "could not download the ttfx sources (no network; see /tmp/hexciri-screensaver-curl.log), skipping the screensaver build this run"
        fi
      fi
      if [ "$TTFX_PREBUILT_OK" = "1" ] || [ "$TTFX_SRC_OK" = "1" ]; then
      info "  patch 73: building screensaver $SS_VER (cargo fetch + build + test)"
      (cd "$SS_SRC" && cargo fetch --locked --target "$TARGET" \
        && CARGO_TARGET_DIR="$SRC_DIR/target-ss" cargo build --frozen --release) \
        > /tmp/hexciri-screensaver-build.log 2>&1 \
        || { tail -20 /tmp/hexciri-screensaver-build.log >&2; die "screensaver build failed (see /tmp/hexciri-screensaver-build.log)"; }
      (cd "$SS_SRC" && CARGO_TARGET_DIR="$SRC_DIR/target-ss" cargo test --frozen) \
        > /tmp/hexciri-screensaver-test.log 2>&1 \
        || { tail -20 /tmp/hexciri-screensaver-test.log >&2; die "screensaver test suite failed (see /tmp/hexciri-screensaver-test.log)"; }

      SS_BUILD="$SRC_DIR/target-ss/release/omarchy-launch-screensaver"
      [ -x "$SS_BUILD" ] || die "screensaver build produced no binary at $SS_BUILD"

      # Install (sudo: /usr/lib is root-owned). ttfx was already
      # installed above, pre-built or source-built.
      sudo install -Dm755 "$SS_BUILD" "$SS_BIN" || die "could not install $SS_BIN"
      sudo install -Dm644 "$SS_SRC/LICENSE" /usr/share/licenses/hexciri-screensaver/LICENSE 2>/dev/null || true
      sudo install -Dm644 "$SS_SRC/README.md" /usr/share/doc/hexciri-screensaver/README.md 2>/dev/null || true

      # Post-install verification: the installed binaries must prove
      # they are the renamed fork builds, not upstream bytes. --help
      # names Hexciri, the headless render produces frames through the
      # in-process ttfx engine (no compositor needed), ttfx reports
      # the pinned version.
      "$SS_BIN" --help 2>&1 | grep -q "Hexciri screensaver" \
        || die "installed screensaver --help does not name Hexciri (source rename did not reach the installed binary)"
      "$SS_BIN" --headless --frames 5 --effect print --cols 40 --rows 12 --seed 1 2>/dev/null \
        | grep -q "frames=5" \
        || die "installed screensaver headless render produced no frames"
      "$TTFX_BIN" --version 2>&1 | grep -q "$TTFX_VER" \
        || die "installed ttfx --version is not $TTFX_VER"
      printf '%s %s\n' "$SS_VER" "$TTFX_VER" > "$STAMP"
      BUILD_OK=1
      printf 'screensaver: installed screensaver %s, ttfx %s\n' "$SS_VER" "$TTFX_VER" >>"$_patch_log"
      info "  patch 73: screensaver $SS_VER + ttfx $TTFX_VER installed ($SS_BIN, $TTFX_BIN)"
      fi
    fi
  fi

  # No binary, no menu row: without the binary behind it the row is
  # dead. (Offline first run lands here; the next update retries.)
  if [ "$BUILD_OK" != "1" ] && { [ ! -x "$SS_BIN" ] || [ ! -x "$TTFX_BIN" ]; }; then
    warn "screensaver binary not installed (build skipped offline), leaving System > Screensaver out of the menu this run"
    printf 'screensaver patch: %d menu edits applied (build skipped, no binary)\n' "$CHANGED" >>"$_patch_log"
    info "  patch 73: screensaver build skipped (offline), menu row not restored"
    exit 0
  fi
fi

# --- Restore the System > Screensaver menu row (patch 02 deleted it) ---
# Anchored on system.about / system.lock; the icon glyph is copied from
# the trigger.toggle.screensaver-on row already in the fork menu, never
# retyped. Validates the edited file still parses as JSONC.
MENU="$FORK_OUT/default/hexciri/hexciri-menu.jsonc"
if grep -q '"system.screensaver"' "$MENU"; then
  printf 'menu: system.screensaver already present, skipping\n' >>"$_patch_log"
else
python3 "$UNIT_DIR/edits/block00.py" "$FORK_OUT" >>"$_patch_log" || die "menu row restore failed"
CHANGED=1
fi

printf 'screensaver patch: %d menu edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 73: System > Screensaver restored (hexciri-launch-screensaver force; screensaver $SS_VER + ttfx $TTFX_VER)"
