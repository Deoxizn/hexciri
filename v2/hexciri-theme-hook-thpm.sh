#!/usr/bin/env bash
# Hexciri v2 theme hook 20: THPM (Theme Hook Plugin Manager, OldJobobo/thpm)
# plus the two Hexciri-side repairs for enabled integrations THPM cannot
# keep healthy on its own:
#   * Spotify: THPM refuses a Spicetify backup whose recorded version no
#     longer matches the installed Spotify build (every Spotify package
#     update). Refresh the backup before THPM runs so the integration
#     applies the active palette instead of skipping.
#   * Steam: Steam's 2026-12 UI update dropped the old steamui/css/library.css
#     contract THPM 1.0.0 validates, so THPM skips Steam with "no initialized
#     supported Steam installation". Hexciri owns Steam now: generate a color
#     theme for Adwaita-for-Steam v5 and patch Steam's index.html through the
#     v5 installer (staged, then published atomically). THPM's steam
#     integration is disabled by install.sh.
# THPM itself is installed from GitHub source (./install.sh --no-ui, NOT
# yay/pacman) by the installer, and its own hook lands at
# ~/.config/omarchy/hooks/theme-set.d/90-thpm, which Hexciri's hexciri-hook
# never reads (it reads ~/.config/hexciri/hooks/theme-set.d/). The installer
# bridges that file here as 90-thpm; this hook is the fallback that runs
# THPM's theme-set event directly, so enabled THPM integrations (e.g.
# fish/fzf/discord/heroic) apply on every theme switch even if the bridge is
# missing. THPM integrations are all disabled by default; enable one with
# `thpm enable <id>` and it stays synced after that.
# Skips THPM quietly when thpm is not installed; Steam still syncs without
# THPM. Never dies: a THPM/Spotify/Steam failure must not break the rest of
# the theme switch.

heal_stale_spicetify_backup() {
  command -v spicetify >/dev/null 2>&1 || return 0
  local config prefs backup current
  config="${XDG_CONFIG_HOME:-$HOME/.config}/spicetify/config-xpui.ini"
  [[ -f $config ]] || return 0
  prefs="$(awk -F= '
    /^[[:space:]]*\[Setting\][[:space:]]*$/ { section="Setting"; next }
    /^[[:space:]]*\[/ { section="" }
    section == "Setting" && $1 ~ /^[[:space:]]*prefs_path[[:space:]]*$/ {
      sub(/^[^=]*=[[:space:]]*/, "")
      gsub(/^"|"$/, "")
      print
      exit
    }
  ' "$config" 2>/dev/null || true)"
  prefs="${prefs:-$HOME/.config/spotify/prefs}"
  case "$prefs" in
    \~/*) prefs="$HOME/${prefs#\~/}" ;;
  esac
  [[ -r $prefs ]] || return 0
  current="$(sed -n 's/^[[:space:]]*app\.last-launched-version[[:space:]]*=[[:space:]]*"\{0,1\}\([^"[:space:]]*\)"\{0,1\}.*$/\1/p' "$prefs" 2>/dev/null | head -n 1)"
  backup="$(awk -F= '
    /^[[:space:]]*\[Backup\][[:space:]]*$/ { section="Backup"; next }
    /^[[:space:]]*\[/ { section="" }
    section == "Backup" && $1 ~ /^[[:space:]]*version[[:space:]]*$/ { gsub(/[[:space:]"\047]/, "", $2); print $2; exit }
  ' "$config" 2>/dev/null)"
  [[ -n $current && -n $backup && $current != "$backup" ]] || return 0
  if timeout 90s spicetify backup apply >/dev/null 2>&1; then
    echo "spotify: refreshed stale Spicetify backup ($backup -> $current)" >&2
  else
    echo "WARN: spotify: Spicetify backup mismatch ($backup != Spotify $current); 'spicetify backup apply' failed (run: hexciri-setup spotify, or check: thpm doctor spotify)" >&2
  fi
}

sync_steam_theme() {
  command -v python3 >/dev/null 2>&1 || return 0
  python3 - <<'PY' || echo "WARN: steam: theme sync failed (check: steam-adwaita and Steam installation)" >&2
import os
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

class Warn(Exception):
    pass

def log(msg):
    print(msg, file=sys.stderr)

def color_command():
    for candidate in (shutil.which("hexciri-theme-color"), "/usr/share/hexciri/bin/hexciri-theme-color"):
        if candidate and os.access(candidate, os.X_OK):
            return candidate
    return None

def load_palette(colors_file):
    command = color_command()
    if not command:
        raise Warn("hexciri-theme-color is not installed")
    completed = subprocess.run(
        [command, "--file", str(colors_file), "--all"],
        capture_output=True, text=True, timeout=5, check=False,
    )
    if completed.returncode != 0:
        raise Warn("could not read the active theme palette")
    palette = {}
    for line in completed.stdout.splitlines():
        key, sep, value = line.partition("\t")
        if sep:
            palette[key.strip()] = value.strip()
    return palette

def pal(palette, key, fallback):
    value = str(palette.get(key, "") or "").strip().strip('"').strip("'")
    if re.fullmatch(r"#[0-9a-fA-F]{6}", value):
        return value.lower()
    fb = str(fallback or "").strip()
    if re.fullmatch(r"#[0-9a-fA-F]{6}", fb):
        return fb.lower()
    return "#000000"

def build_theme_css(palette):
    mode = str(palette.get("mode", "dark") or "dark").strip().strip('"').lower()
    if mode not in ("light", "dark"):
        mode = "light" if palette.get("theme_type", "").strip().strip('"') == "light" else "dark"
    bg = pal(palette, "background", "#1a1a1e")
    fg = pal(palette, "foreground", "#e0e0e0")
    dark = pal(palette, "dark_background", bg)
    darker = pal(palette, "darker_background", dark)
    lighter = pal(palette, "lighter_background", bg)
    muted = pal(palette, "muted", fg)
    accent = pal(palette, "accent", pal(palette, "blue", "#3584e4"))
    blue = pal(palette, "blue", accent)
    green = pal(palette, "green", "#2ec27e")
    yellow = pal(palette, "yellow", "#e5a50a")
    orange = pal(palette, "orange", yellow)
    red = pal(palette, "red", "#e01b24")
    magenta = pal(palette, "magenta", "#9141ac")
    cyan = pal(palette, "cyan", "#2190a4")
    popover = lighter if lighter.lower() != bg.lower() else dark
    if mode == "light":
        shade = "rgba(255, 255, 255, 0.5)"
        card_bg = "rgba(0, 0, 0, 0.05)"
    else:
        shade = "rgba(0, 0, 0, 0.36)"
        card_bg = "rgba(255, 255, 255, 0.08)"
    lines = [
        "/* Generated by Hexciri from the active theme palette */",
        ":root",
        "{",
        f"    --adw-color-scheme: {mode} !important;",
        f"    --adw-accent-bg-light: {accent} !important;",
        f"    --adw-accent-bg-dark: {accent} !important;",
        f"    --adw-destructive-bg-light: {red} !important;",
        f"    --adw-destructive-bg-dark: {red} !important;",
        f"    --adw-destructive-fg: {bg} !important;",
        f"    --adw-success-bg-light: {green} !important;",
        f"    --adw-success-bg-dark: {green} !important;",
        f"    --adw-success-fg: {bg} !important;",
        f"    --adw-warning-bg-light: {yellow} !important;",
        f"    --adw-warning-bg-dark: {yellow} !important;",
        f"    --adw-warning-fg: {bg} !important;",
        f"    --adw-error-bg-light: {red} !important;",
        f"    --adw-error-bg-dark: {red} !important;",
        f"    --adw-error-fg: {fg} !important;",
        f"    --adw-window-bg: {bg} !important;",
        f"    --adw-window-fg: {fg} !important;",
        f"    --adw-view-bg: {dark} !important;",
        f"    --adw-view-fg: {fg} !important;",
        f"    --adw-headerbar-bg: {darker} !important;",
        f"    --adw-headerbar-fg: {fg} !important;",
        f"    --adw-headerbar-backdrop: {bg} !important;",
        f"    --adw-headerbar-border: {muted} !important;",
        f"    --adw-headerbar-shade: {shade} !important;",
        f"    --adw-headerbar-darker-shade: {shade} !important;",
        f"    --adw-sidebar-bg: {dark} !important;",
        f"    --adw-sidebar-fg: {fg} !important;",
        f"    --adw-sidebar-backdrop: {bg} !important;",
        f"    --adw-sidebar-shade: {shade} !important;",
        f"    --adw-secondary-sidebar-bg: {darker} !important;",
        f"    --adw-secondary-sidebar-fg: {fg} !important;",
        f"    --adw-secondary-sidebar-backdrop: {bg} !important;",
        f"    --adw-secondary-sidebar-border: {shade} !important;",
        f"    --adw-secondary-sidebar-shade: {shade} !important;",
        f"    --adw-card-bg: {card_bg} !important;",
        f"    --adw-card-fg: {fg} !important;",
        f"    --adw-card-shade: {shade} !important;",
        f"    --adw-dialog-bg: {bg} !important;",
        f"    --adw-dialog-fg: {fg} !important;",
        f"    --adw-popover-bg: {popover} !important;",
        f"    --adw-popover-fg: {fg} !important;",
        f"    --adw-popover-shade: {shade} !important;",
        f"    --adw-thumbnail-bg: {popover} !important;",
        f"    --adw-thumbnail-fg: {fg} !important;",
        f"    --adw-shade: {shade} !important;",
        f"    --adw-banner: {muted} !important;",
        f"    --adw-user-offline: {muted} !important;",
        f"    --adw-user-online: {blue} !important;",
        f"    --adw-user-ingame: {green} !important;",
        f"    --adw-accent-blue: {blue} !important;",
        f"    --adw-accent-teal: {cyan} !important;",
        f"    --adw-accent-green: {green} !important;",
        f"    --adw-accent-yellow: {yellow} !important;",
        f"    --adw-accent-orange: {orange} !important;",
        f"    --adw-accent-red: {red} !important;",
        f"    --adw-accent-pink: {magenta} !important;",
        f"    --adw-accent-purple: {magenta} !important;",
        f"    --adw-accent-slate: {muted} !important;",
        "}",
        "",
    ]
    return mode, "\n".join(lines)

def steam_roots(home):
    candidates = (
        home / ".steam/steam",
        home / ".local/share/Steam",
        home / ".var/app/com.valvesoftware.Steam/.steam/steam",
        home / "snap/steam/common/.steam/steam",
    )
    roots = []
    seen = set()
    home_resolved = home.resolve()
    for candidate in candidates:
        if not candidate.exists():
            continue
        try:
            root = candidate.resolve()
        except OSError:
            continue
        if not root.is_relative_to(home_resolved):
            continue
        if root in seen:
            continue
        if (root / "steamui" / "index.html").is_file():
            roots.append(root)
            seen.add(root)
    return roots

def main():
    home = Path.home()
    checkout = home / ".local/share/steam-adwaita"
    roots = steam_roots(home)
    if not roots:
        return
    if not (
        (checkout / "install.py").is_file()
        and (checkout / "adwaita/css/shared.css").is_file()
        and (checkout / "scripts/installer/installer.py").is_file()
    ):
        log("WARN: steam: steam-adwaita is not the v5 installer (run hexciri update to refresh Steam theming)")
        return
    colors_file = home / ".local/state/hexciri/current/theme/colors.toml"
    if not colors_file.is_file():
        return
    palette = load_palette(colors_file)
    mode, css = build_theme_css(palette)
    theme_dir = checkout / "adwaita/colorthemes/omarchy"
    theme_dir.mkdir(parents=True, exist_ok=True)
    theme_file = theme_dir / "omarchy.css"
    if not theme_file.is_file() or theme_file.read_text() != css:
        tmp = theme_file.with_name(f".omarchy.css.{os.getpid()}")
        tmp.write_text(css)
        os.replace(tmp, theme_file)
    version = (checkout / "adwaita/VERSION").read_text().strip() if (checkout / "adwaita/VERSION").is_file() else ""
    patch_marker = "<link rel=stylesheet href=/adwaita/css/shared.css>"
    changed = 0
    for root in roots:
        installed = root / "steamui/adwaita"
        index_path = root / "steamui/index.html"
        current = (
            (installed / "VERSION").is_file()
            and (installed / "VERSION").read_text().strip() == version
            and (installed / "config.css").is_file()
            and (installed / "colorthemes/omarchy/omarchy.css").is_file()
            and (installed / "colorthemes/omarchy/omarchy.css").read_text() == css
            and (installed / "css/shared.css").is_file()
            and patch_marker in index_path.read_text(encoding="utf-8", errors="replace")
        )
        if current:
            continue
        cache_dir = home / ".cache/hexciri"
        cache_dir.mkdir(parents=True, exist_ok=True)
        with tempfile.TemporaryDirectory(prefix="steam-stage-", dir=str(cache_dir)) as temporary:
            stage = Path(temporary)
            (stage / "steamui").mkdir(parents=True, exist_ok=True)
            original_index = index_path.read_bytes()
            already_patched = patch_marker in original_index.decode("utf-8", errors="replace")
            (stage / "steamui/index.html").write_bytes(original_index)
            complete = subprocess.run(
                [
                    sys.executable, str(checkout / "install.py"),
                    "--target", str(stage),
                    "--color-theme", "omarchy",
                    "--color-scheme", mode,
                    "--accent-color", "theme",
                    "--font", "adwaita",
                    "--windowcontrols-theme", "adwaita",
                    "--windowcontrols-layout", "gnome",
                ],
                cwd=str(checkout), capture_output=True, text=True, timeout=60, check=False,
            )
            if complete.returncode != 0:
                detail = (complete.stderr.strip() or complete.stdout.strip() or f"exit {complete.returncode}")[-400:]
                raise Warn(f"steam-adwaita failed: {detail}")
            staged = stage / "steamui"
            if not (staged / "adwaita/config.css").is_file() or not (staged / "adwaita/css/shared.css").is_file():
                raise Warn("steam-adwaita produced no v5 skin output")
            if patch_marker not in (staged / "index.html").read_text(encoding="utf-8", errors="replace"):
                raise Warn("steam-adwaita did not patch index.html")
            if not (staged / "adwaita/colorthemes/omarchy/omarchy.css").is_file():
                raise Warn("steam-adwaita output is missing the Omarchy color theme")
            # Publish directory + index as atomic replacements. A fresh
            # (unpatched) Steam index replaces index.original.html so a later
            # uninstall/restore follows Steam UI updates too.
            if not already_patched and (staged / "index.original.html").is_file():
                shutil.copy2(staged / "index.original.html", root / "steamui/index.original.html")
            new_skin = root / "steamui" / f".adwaita.new.{os.getpid()}"
            old_skin = root / "steamui" / f".adwaita.old.{os.getpid()}"
            if new_skin.exists():
                shutil.rmtree(new_skin)
            shutil.copytree(staged / "adwaita", new_skin)
            if installed.exists():
                if old_skin.exists():
                    shutil.rmtree(old_skin)
                os.replace(installed, old_skin)
                os.replace(new_skin, installed)
                shutil.rmtree(old_skin)
            else:
                os.replace(new_skin, installed)
            index_new = root / "steamui" / f".index.html.new.{os.getpid()}"
            shutil.copyfile(staged / "index.html", index_new)
            try:
                os.chmod(index_new, index_path.stat().st_mode & 0o777)
            except OSError:
                pass
            os.replace(index_new, index_path)
            changed += 1
    if changed:
        log(f"steam: applied Hexciri palette to {changed} Steam installation(s)")

try:
    main()
except Warn as exc:
    log(f"WARN: steam: {exc}")
except Exception as exc:
    log(f"WARN: steam: {type(exc).__name__}: {exc}")
PY
}

heal_stale_spicetify_backup
sync_steam_theme

if ! command -v thpm >/dev/null 2>&1; then
    exit 0
fi
# THPM's own 90-thpm bridge (if present) runs the same event right after
# this file, alphabetically. That is a no-op reapply, not a double theme:
# THPM reports unchanged integrations as unchanged. Run it anyway so a
# missing bridge cannot silently drop the sync.
thpm hook-run theme-set "$@" >&2 || echo "WARN: thpm hook-run theme-set failed, THPM integrations did not re-apply (check: thpm doctor)" >&2
exit 0
