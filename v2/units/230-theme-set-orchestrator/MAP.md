# bin/hexciri-theme-set section map (stage 1 of #8720 orchestrator merge)

Source: fork `bin/hexciri-theme-set` after all earlier units (703 lines,
pre-merge). Upstream #8720 theme.toml/layout consumption is NOT merged here.

| Lines | Section | Hexciri notes |
| --- | --- | --- |
| 1-10 | Header, arg check | metadata + usage |
| 12-33 | Paths / state vars | patch 109: `HEXCIRI_PATH` default + export (`/usr/share/hexciri`), packaged themes path |
| 35-48 | Installed-theme deny list + state | `INSTALLED_THEME_DENIED`, `IGNORED_THEME_FILES`, `FAILED_THEME_COMMANDS` |
| 50-95 | Parallel runner + helpers | `run_parallel`, `report_failed_theme_commands`, `shell_ipc`, `wait_for_theme_intro` |
| 97-287 | Background helpers | snapshot, remember, choose, `set_theme_background*` |
| 289-391 | Installed-theme staging | symlink/link trust (`theme_came_from_a_repo` -> `hexciri_theme_set_is_repo_clone`), denied-file filter, alacritty fallback |
| 393-412 | Theme name resolve + validate | case-insensitive folder fallback, path traversal guard |
| 414-427 | Lock + pre-switch | `flock`, intro wait, remember background |
| 429-463 | Stage next theme | shipped copy, packaged intros/loops, user overlay, staging, colors fallback, patch 84 bg-generate |
| 465-513 | Background prep | choose staged background, intro/cover snapshots |
| 515-516 | Generate templates | `hexciri-theme-set-templates` |
| 518-546 | Swap + state | current dir swap, generation token, theme.name, patch 184 applied-state (`hexciri_theme_set_record_applied_state`) |
| 548-570 | Shell palette apply | colors/shell base64, headless icons + patch 48 icon sync (`hexciri_theme_set_icons_sync`) |
| 572-604 | Command lists | `visible_theme_commands`, `other_theme_commands` |
| 606-659 | Other commands + hook | retint lock, `hexciri_theme_set_hooks_run` (runs `hexciri-hook theme-set` -> `~/.config/hexciri/hooks/theme-set.d/*`, including `92-hexciri-splash`) |
| 661-703 | Non-headless tail | visible run, patch 48 icon sync, detached/sync other commands, herdr mirror, patch 140 restart (`hexciri_theme_set_restart_shell`) |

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

Behavior is byte-for-byte unchanged from the pre-230 script: same commands,
same ordering, same warnings, same background/detach semantics. Verified by
`v2/tests/theme-set-legacy-apply-test.sh`.

Stage 2 (not this unit): replace the upstream theme-set/templates/layout
pipeline with the #8720 theme.toml-aware versions and re-wire these same
function calls at the mapped sections.
