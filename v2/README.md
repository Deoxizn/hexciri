![Hexciri](../branding/hexciri-nb.png)

# Hexciri 2.0, `v2/`

Branch `nyx`, `Deoxizn/hexciri`. No merge to main. Root `README.md` is the overview, this file is the `v2/` notes.

Pinned Omarchy source: `omacom/omarchy`, branch `quattro`, commit `94a8c3c3321129fae87a329947711355897e69fd`.
Base: EndeavourOS, Calamares online install, No Desktop.
Shell: Omarchy shell, forked and renamed to Hexciri. Hyprland + Quickshell only, no Niri, no Noctalia. greetd with the Hexciri greeter (fingerprint capable). systemd-boot + ext4, no snapshots. Boot splash is dracut's `50hexciri-splash`; Plymouth draws only the shutdown screen.

## Files

- `bootstrap.sh`, thin wrapper, not a second installer. Download it first, then run it. It downloads the `nyx` branch as a public tarball, no git, no auth, verifies it contains `v2/install.sh`, then runs it. It extracts to a temp dir, not `~/.local/opt/hexciri`, which holds the v1 checkout.
- `install.sh`, the installer. Run as a normal user, not root, on a fresh EndeavourOS no-DE install. It does packages, GPU drivers, Quickshell, Hyprland, greetd + uwsm, then forks Omarchy at the pinned commit, renames it inline, places the tree to `/usr/share/hexciri`, `~/.config/hexciri`, `~/.local/state/hexciri`, and `~/.config/hypr`, and verifies placement. Sudo only for `/usr/share` and `/etc` steps.
- `hexciri-base.packages`, minimal package list. No apps, no GUI preinstalls.
- `hexciri-update-hexciri`, Hexciri self-update. Git sync of `nyx` to `~/.local/opt/hexciri-nyx`, tarball fallback only.
- `hexciri-theme-ansi`, theme-matched green/red for update output, from the active theme, fallback dirty.pizza `#33ff99` / `#ff3333`.
- `hexciri-theme-hook-gtk.sh`, `hexciri-theme-hook-adapta.sh`, `hexciri-theme-hook-thpm.sh`, `hexciri-theme-hook.toml`, `hexciri-theme-env.sh`, theme-set.d hooks. GTK/signals, Adapta opt-in, THPM.
- `hexciri-theme-link`, trusted theme symlinks, restores theme Lua. `hexciri theme link <git-url>`.
- `hexciri-theme-sync`, bulk themes. `hexciri theme sync`, reads `~/.config/hexciri/themes.list`.
- `hexciri-web-search`, web search, terminal use only, QS prompt, Brave Origin. Instant answers show in both the menu and the dock search; bang searches run in the dock search only (the menu dropped them in 8c240eb), replacing the `Mod+Shift+S` keybind:
  - Built-ins: `!g` Google, `!b` Brave, `!ddg` DuckDuckGo, `!yt` YouTube, `!arch` Arch Wiki, `!wiki` Wikipedia, `!gh` GitHub, `!aur` AUR, `!man` Arch man pages, `!searxng` SearXNG, `!wh <id>` a Wallhaven wallpaper (ids are `[A-Za-z0-9]+` only; anything else falls through to normal search), `!wallhaven <query>` Wallhaven search.
  - Your own bangs in `~/.config/hexciri/search-bangs.json` override a built-in of the same name; the file is watched.
  - Ctrl+V pastes into the dock search. Super+V does not: Hyprland binds it to the universal clipboard paste, so it never reaches the widget.
- `hexciri-custom-binds.lua`, Hexciri-only binds. `hexciri-custom-apps.lua`, Hexciri-only window rules.
- `hexciri-font-maple-cn-present`, Maple Mono NF CN installed check (optional, the Install > Style > Font row only), both AUR names.
- `hexciri-speedtest-client`, curl-based speed test, used by System > Network.
- `hexciri-settings-tabs`, `hexciri-launch-settings`, Settings plugin wiring.
- `agents/skills/`, the hexciri, hexciri-plugin and hexciri-theme SKILL.md copies devi's agents read, refreshed on every update.
- `install-2.0.sh`, `fork-shell.sh`, Phase 1 reference only. Do not run, their steps are in `install.sh`.

## Install

```bash
curl -LO https://hexciri.dirty.pizza/v2/bootstrap.sh
bash bootstrap.sh
```

Fallback, raw GitHub:

```bash
curl -LO https://raw.githubusercontent.com/Deoxizn/hexciri/nyx/v2/bootstrap.sh
bash bootstrap.sh
```

Then reboot, pick Hexciri at the greetd login screen. Run from tty3 if you can, the installer replaces `/usr/share/hexciri` under the running shell.

## Update

```bash
hexciri update
```

System packages first (pacman, yay for AUR), then Hexciri self-update. The installer re-runs only when its sha changed. Fingerprints decide how much: all match, light-sync; patch only, re-apply; provision only, re-apply-provision; anything else, full installer. First update after a system-range change is full by design, then it goes quiet again. User files (`shell.json`, Hyprland Lua, `kitty.conf`, current theme) are preserved on re-runs, upstream changes land as `.hexciri.new`.

## What is in the fork

- EndeavourOS no-DE base: Hyprland, uwsm, greetd, portals, polkit, Qt6, fonts, CLI helpers.
- GPU branching: AMD Mesa/Vulkan, Nvidia Turing+ `nvidia-open`, Nvidia Pascal GTX 1080 Ti `nvidia-580xx-dkms` from AUR, never `nvidia-open` on Pascal.
- Intel VAAPI by PCI ID, not marketing name: Broadwell and newer (except CherryView/Braswell) get `intel-media-driver` + `libvpl` + `vpl-gpu-rt`; GM45 through Haswell, Bay Trail, and CherryView/Braswell get `libva-intel-driver`; pre-GM45 gets neither. A hybrid machine that needs both drivers gets both, and neither is ever uninstalled automatically.
- Dracut, not mkinitcpio. No Limine, no snap/btrfs, no LUKS scripts. The boot splash is dracut's `50hexciri-splash` (sway + Quickshell in the initramfs); Plymouth draws only the shutdown screen.
- Forked Omarchy shell, verbatim then renamed: `shell/`, `default/hypr/` Lua, `config/` templates, `default/hexciri/hexciri-menu.jsonc`, `themes/` (23 themes), `default/bash/env-bootstrap`, and only the `bin/` scripts the shell actually calls.
- No file named `omarchy` in the repo. Files, paths, and CLI are `hexciri`. Theme format (`colors.toml` + `shell.toml`) and plugin format stay Omarchy compatible. Runtime alias in code, not a file: a plugin asking for `omarchy.bar` gets `hexciri.bar`.
- Defaults: Kitty, Strata, Brave Origin, Zed, imv, zathura, bottom (`btm`), JetBrainsMono Nerd Font (fontconfig rule). Maple Mono NF is not installed by default; Maple Mono NF CN is optional from Install > Style > Font.
- Menu: full Install/Remove restored, no Omarchy specifics (no preinstalls, no Windows), AI agent options in, Herdr out, Foot as a terminal option, Kitty default.
- Learn: Keybindings, Hexciri, Hyprland, Arch, Zed, Bash, Fish, Kitty, Quickshell, Tmux. No Neovim, no Community.
- Settings plugin, `pizza.dirty.settings`, `Mod+Ctrl+S`. Nyxiri and wallcraft optional, `nyx` branches only.

## Plugin menu rows and declared providers

A plugin can ship menu rows by declaring a `menuEntries` entry point, a JSONC file in the extension format:

```json
{"schemaVersion":1,"id":"acme.yubikey","name":"YubiKey","version":"1.0.0","kinds":["menu-entries"],"entryPoints":{"menuEntries":"menu.jsonc"}}
```

```jsonc
{
  "system.yubikey": {"icon":"","label":"YubiKey"},
  "system.yubikey.codes": {
    "label":"2FA Code",
    "provider":{"command":"\"$HEXCIRI_PLUGIN_DIR/bin/codes\"","action":"\"$HEXCIRI_PLUGIN_DIR/bin/copy\"","volatile":true}
  }
}
```

Merge order is the shipped menu, then enabled plugin rows in plugin-id order, then the user's file at `~/.config/hexciri/extensions/hexciri-menu.jsonc`. The user can retitle or replace a plugin row by reusing its id. A plugin cannot replace a shipped row or one an earlier plugin added; collisions are skipped and logged once. Plugin rows claim no aliases, but stay searchable and routable by id (`hexciri menu summon system.yubikey`).

A menu file can declare a provider in place. `command` prints `label<TAB>value<TAB>current` rows, and picking one runs `action` with the value appended as one quoted argument. `icon` and `volatile` are optional, and a malformed spec is ignored without breaking the menu.

Actions, guards and providers that name `$HEXCIRI_PLUGIN_DIR` or `$OMARCHY_PLUGIN_DIR` run with both exported to that plugin's directory, safely quoted. One plugin's directory is never exported into another plugin's command.

## What is NOT here

- No Noctalia, no Niri. Hyprland + Quickshell only.
- No apps beyond the defaults above, no Docker, no Herdr.
- No vendored copy of every Omarchy QML file in this repo. The installer is the vendoring mechanism: it downloads the pinned upstream commit as a tarball at install time, extracts the subsets, and renames them. Pinned SHA, subset list, and rename map are in `install.sh`.
- No `/patches` dir yet. Fork patches are still inline in `install.sh`, which is why it is 7,000+ lines. Moving them out is the next cleanup, see below.

## Test after install

1. Reboot, greetd login, pick Hexciri, log in (fingerprint or password).
2. Hyprland starts, no black screen, no immediate logout.
3. `Mod+Space` apps, `Mod+Alt+Space` menu, `Mod+Ctrl+S` Settings.
4. `hexciri-theme-set` a stock theme, check bar and menu recolor.
5. `hexciri update`, check it completes, then run it again, check the second run is short (re-apply or light-sync, not full).

If Hyprland fails: check version, 0.57 is Lua only, a stray `hyprland.conf` is ignored. Check GPU driver matches the card. Check `journalctl --user -u hyprland` and `uwsm check`.

## Next cleanup

Move the inline fork patches out of `install.sh` into a `/patches` dir, one file per patch, applied in order by the installer. That shrinks `install.sh`, makes a patch change just that file, and lets fingerprints hash the patches dir instead of a giant script range. Do it as a clean refactor on its own commit, not mixed with a bug fix.
