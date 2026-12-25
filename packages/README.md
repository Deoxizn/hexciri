# Hexciri packages

Optional packages built from pinned upstream commits and published as a public
pacman repository by `.github/workflows/packages.yml`.

| Package | Upstream | Role |
| --- | --- | --- |
| `hyprsm` | `hyprwm/hyprsm` | Optional system monitor |
| `hyprcalc` | `hyprwm/hyprcalc` | Optional calculator |
| `hyprtoolkit` | `hyprwm/hyprtoolkit` | Newer toolkit than Arch extra's 0.8.0 |
| `hyprgraphics8` | `hyprwm/hyprgraphics` | Side-by-side soname 8 library for that toolkit |
| `hyprshot` | `Gustash/hyprshot` | Screenshot handler (window select, freeze, clipboard), GPL-3 |

Current commit pins live in `_commit=` in each `PKGBUILD` (the workflow updates
them from upstream `main`).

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
workflow and uploaded to the `packages` release. The workflow checks upstream
`main` commits for all four repos; on a schedule it skips when unchanged, and
otherwise updates `_commit` in the PKGBUILDs, builds, publishes, then commits the
new pins with `[skip ci]`.

## hyprtoolkit dependency

Arch extra ships `hyprtoolkit 0.8.0-1` from before the button and textbox APIs
hyprsm and hyprcalc use, and `hyprgraphics 0.8.0` (soname 7) which Hyprland
links. `hyprgraphics8` installs the newer hyprgraphics soname 8 side by side
under `/usr/lib/libhyprgraphics.so.8`, with private headers/pkg-config paths so
Arch's hyprgraphics package is untouched. `hyprtoolkit` is pinned from upstream
and built against it; `hyprsm` and `hyprcalc` require `hyprtoolkit>=0.8.0.g` so
pacman upgrades the Arch extra package.

`hyprtoolkit`'s `prepare()` also clamps rounded GL boxes with
`CBox::noNegativeSize()`. Upstream's `CBox::round()` turns a zero-width empty
text box on a half pixel at fractional scale into width `-1`, which makes
pixman spam `Invalid rectangle` when hyprsm opens on a 125% monitor.

## Menu rows

The Install > Hexciri Pkgs submenu lists `hyprsm` and `hyprcalc`. `hyprcalc`
opens windowed (floating, centered) by default. Installing `hyprsm` switches
the Activity keybind from btm to hyprsm; installing `hyprcalc` switches the
calculator keybinds from gnome-calculator to hyprcalc. An alpm hook reloads
Hyprland on install/upgrade/remove, so removing either package reverts its
keybinds to the default. `bottom` (btm) and `gnome-calculator` stay the
defaults until the live test swaps them.
