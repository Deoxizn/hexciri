# Hexciri packages

Optional packages built from pinned upstream commits and published as a public
pacman repository by `.github/workflows/packages.yml`.

| Package | Upstream | Role |
| --- | --- | --- |
| `hyprsm` | `hyprwm/hyprsm` | Optional system monitor |
| `hyprcalc` | `hyprwm/hyprcalc` | Optional calculator |
| `hyprtoolkit` | `hyprwm/hyprtoolkit` | Newer toolkit than Arch extra's 0.8.0 |
| `hyprshot` | `Gustash/hyprshot` | Screenshot handler (window select, freeze, clipboard), GPL-3 |
| `maplemono-nf` | `subframe7536/maple-font` | Maple Mono NF unhinted font (latest stable release) |
| `hwe` | `Deoxizn/hwe` | Hexciri wallpaper engine daemon, renderer, and lock feed |

Current commit pins live in `_commit=` in each git-sourced `PKGBUILD` (updated
from upstream `main`); their `pkgver()` derives `<tag>.r<count>.g<hash>` (or
`<base>.r<count>.g<hash>` for untagged upstreams) from the checked-out commit,
so pacman sees a monotonic upgrade when upstream moves even if the abbreviated
hash sorts lower. `maplemono-nf` tracks `_tag=` from GitHub `releases/latest`.

## Repository

Unit `206-hexciri-packages-repo` adds this to `/etc/pacman.conf` before
`[extra]`:

```ini
[hexciri]
SigLevel = Optional
Server = https://github.com/Deoxizn/hexciri/releases/download/packages
```

Pacman picks a package from the first repository listing its name, regardless
of version, so `[hexciri]` must come before `[extra]` for its `hyprtoolkit` to
replace the older Arch extra package. Re-runs relocate an existing appended
`[hexciri]` stanza ahead of `[extra]`.

Packages and the repo database (`hexciri.db`, `hexciri.files`) are rebuilt by the
workflow and uploaded to the `packages` release. The workflow checks upstream `main` commits for the git-pinned repos
(including `Deoxizn/hwe`) and the latest stable GitHub release for
`subframe7536/maple-font`; on a schedule it skips when unchanged, and otherwise
updates `_commit` or `_tag`/`pkgver`/`sha256sums` in the PKGBUILDs, builds,
publishes, then commits the new pins with `[skip ci]`.

## hyprtoolkit dependency

Arch extra's `hyprtoolkit 0.8.0-1` predates the button and textbox APIs
hyprsm and hyprcalc use. Its newer build is now published here, built against
Arch extra's `hyprgraphics 0.9` (soname 8), which Hyprland also links, so the
old `hyprgraphics8` side package is no longer needed. `hyprsm` and `hyprcalc`
require `hyprtoolkit>=0.8.0.g` so pacman upgrades the Arch extra package.

`hyprtoolkit`'s `prepare()` also clamps rounded GL boxes with
`CBox::noNegativeSize()`. Upstream's `CBox::round()` turns a zero-width empty
text box on a half pixel at fractional scale into width `-1`, which makes
pixman spam `Invalid rectangle` when hyprsm opens on a 125% monitor.

## Menu rows

The Install > Hexciri Pkgs submenu is populated dynamically from `[hexciri]`
by `hexciri-repo-pkgs`, so every package published here appears as a row with
its installed state; `hwe` is one of them. `hyprcalc` opens windowed (floating,
centered) by default. Installing `hyprsm` switches the Activity keybind from
btm to hyprsm; installing `hyprcalc` switches the calculator keybinds from
gnome-calculator to hyprcalc. An alpm hook reloads Hyprland on
install/upgrade/remove, so removing either package reverts its keybinds to the
default. `bottom` (btm) and `gnome-calculator` stay the defaults until the live
test swaps them.

`hwe` is built from `Deoxizn/hwe` main with Meson (and CMake for the
`Hwe.LockFeed` QML plugin). Installing it on a machine that still has the old
manual source install (`~/.local/bin/hwe`, `hwed`, `hwe-render`) runs the
package install hook, which removes those shadows, the old user unit and the
local QML plugin, keeps `~/.config/hwe/config.toml`, and restarts
`hwed.service` from `/usr/bin/hwed`. Existing installs migrate on the next
Hexciri update; afterwards HWE updates ride normal `pacman -Syu` /
`hexciri update` through `[hexciri]`.

Install > Style > Font > Maple Mono NF installs `maplemono-nf` directly from
`[hexciri]` via `hexciri-install-font` (no AUR build). Existing AUR installs of
`maplemono-nf` (e.g. `7.9-1`) upgrade straight to `[hexciri]` on `pacman -Syu`
because `[hexciri]` precedes `[extra]` and uses the same package name with a
newer version; `maplemono-nf-unhinted`, `maple-mono-nf`, and
`maple-mono-nf-unhinted` are covered by `provides`/`conflicts`/`replaces`.
