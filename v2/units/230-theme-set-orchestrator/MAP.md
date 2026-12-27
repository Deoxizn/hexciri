# bin/hexciri-theme-set orchestrator map (unit 230, #8720 full flow)

Source: fork `bin/hexciri-theme-set` after unit 230 (717 lines, stage 2 merged).
Upstream #8720's theme.toml flow is merged into the extracted orchestrator;
legacy colors.toml themes stay on the unchanged path.

| Lines | Section | Hexciri notes |
| --- | --- | --- |
| 1-16 | Header, arg check, functions source | sources `bin/hexciri-theme-set-functions` beside the script |
| 18-39 | Paths / state vars | patch 109: `HEXCIRI_PATH` default + export (`/usr/share/hexciri`), packaged themes path |
| 41-54 | Installed-theme deny list + state | `INSTALLED_THEME_DENIED`, `IGNORED_THEME_FILES`, `FAILED_THEME_COMMANDS` |
| 56-101 | Parallel runner + helpers | `run_parallel`, `report_failed_theme_commands`, `shell_ipc`, `wait_for_theme_intro` |
| 103-293 | Background helpers | snapshot, remember, choose (KEEP_BACKGROUND mode switch), `set_theme_background*` |
| 295-403 | Installed-theme staging | link trust (`theme_came_from_a_repo` -> `hexciri_theme_set_is_repo_clone`), denied-file filter, alacritty fallback, ignored message points at theme.toml |
| 405-424 | Theme name resolve + validate | case-insensitive folder fallback, path traversal guard |
| 426-439 | Lock + pre-switch | `flock`, intro wait, remember background |
| 441-478 | Stage next theme | shipped copy, packaged intros/loops, user overlay, **theme.toml unpack** (`hexciri-theme-unpack`, `--untrusted` when repo clone), colors fallback, patch 84 bg-generate |
| 480-525 | Background prep | choose staged background, intro/cover snapshots |
| 527-538 | Generate templates | `hexciri-theme-set-templates` (consumes `unpacked/settings/*` via `hexciri-theme-color`; `theme-mode`/`theme-color` follow the mode) |
| 540-568 | Swap + state | current dir swap, generation token, theme.name, patch 184 applied-state (`hexciri_theme_set_record_applied_state`) |
| 570-592 | Shell palette apply | colors/shell base64, headless icons + patch 48 icon sync (`hexciri_theme_set_icons_sync`) |
| 594-626 | Command lists | `visible_theme_commands`, `other_theme_commands` (includes `hexciri-theme-set-cursors`, `hexciri-theme-set-layout`) |
| 628-681 | Other commands + hook | retint lock, `hexciri_theme_set_hooks_run` (runs `hexciri-hook theme-set` -> `~/.config/hexciri/hooks/theme-set.d/*`, including `92-hexciri-splash`) |
| 683-717 | Non-headless tail | visible run, patch 48 icon sync, detached/sync other commands, herdr mirror, patch 140 restart (`hexciri_theme_set_restart_shell`) |

## #8720 theme.toml flow (stage 2)

- **unpack**: `bin/hexciri-theme-set` removes the theme's own `unpacked/`,
  then when `theme.toml` is staged runs `hexciri-theme-unpack` (passing
  `--untrusted` when `theme_came_from_a_repo` says the source is a git clone).
  The unpacker writes `colors.toml`, `unpacked/settings/*`, `unpacked/layout`,
  `unpacked/cursors`, and branding via `hexciri-theme-color`.
- **templates**: `hexciri-theme-set-templates` renders the generated configs
  from `colors.toml` (through `hexciri-theme-color`) and applies
  `unpacked/settings/*` last (TOML merge for `.toml`, append otherwise).
- **layout**: `hexciri-theme-set-layout` is in `other_theme_commands`; it reads
  `theme/unpacked/layout`, applies the default via
  `hexciri-hyprland-workspace-layout-default`, and restores the user's own
  layout when a theme asks for none.
- **mode**: `hexciri-theme-mode` switches light/dark, writes the chosen mode,
  and re-applies with `HEXCIRI_THEME_KEEP_BACKGROUND=1`; theme-set honours that
  env var before cycling wallpapers (the old upstream-unrenamed
  `OMARCHY_THEME_KEEP_BACKGROUND` block is replaced).
- **color**: `hexciri-theme-color` resolves `colors.toml`/theme.toml etc for
  templates, unpack and the splash/login/shutdown hooks.

## Hexciri integration points extracted in unit 230

`bin/hexciri-theme-set-functions` (sourced by theme-set and by the splash hook):

- **link**: `hexciri_theme_set_is_repo_clone`, `hexciri_theme_set_link_trusted`.
  A theme dir cloned from git is filtered (no Lua/terminal configs); a symlink
  from `hexciri-theme-link` or a hand-made dir is staged whole.
- **hooks**: `hexciri_theme_set_hooks_run` calls `hexciri-hook theme-set`.
- **splash**: `hexciri_theme_set_boot_splash_sync` runs
  `hexciri-boot-sync-dracut` in the background (hash-gated). Hook
  `92-hexciri-splash` (`v2/hexciri-theme-hook-splash.sh`) calls
  `hexciri_theme_set_splash_apply`.
- **login**: `hexciri_theme_set_login_shutdown_sync` calls
  `hexciri-theme-set-splash` -> privileged
  `hexciri-theme-set-splash-colors` writes `/var/lib/hexciri/login/colors`.
- **shutdown**: the same writer publishes `/var/lib/hexciri/login/shutdown.png`
  via `hexciri-theme-set-splash-icon` (Plymouth shutdown screen).
- Also kept out of the orchestrator: applied-state, icons-sync, shell restart.

## Tests

- `v2/tests/theme-set-legacy-apply-test.sh`: legacy colors.toml stock theme
  apply, link trust (symlink vs git clone), extracted hooks and splash hook,
  plus `hexciri-theme-set-layout` called.
- `v2/tests/theme-set-toml-test.sh`: theme.toml end-to-end apply
  (unpack/templates/color/layout), theme-mode light/dark + KEEP_BACKGROUND,
  extracted Hexciri hooks, and `--untrusted` git-clone theme.toml.
