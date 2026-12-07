#!/usr/bin/env bash
# Hexciri v2 theme hook 23: Heroic Games Launcher.
# 2026-12-04, Devi: Heroic was not theme-treated (blue by default).
# THPM has a Heroic target (thpm-heroic.css.tpl renders to
# thpm-heroic.css), but Hexciri only enables THPM's steam integration,
# so THPM never renders the Heroic stylesheet on a theme switch. This
# hook is the Hexciri-side bridge (like Dorion 21): it symlinks the
# rendered thpm-heroic.css from the staged theme into Heroic's custom
# themes folder (~/.config/heroic/themes/thpm.css), so Heroic follows
# the theme. A symlink, not a copy, so it always follows the current
# theme without re-copying on every switch. The installer enables
# THPM's heroic integration when Heroic is installed (thpm enable
# heroic, next to thpm enable steam), so the template is rendered
# into the staged theme; without that the source is missing and this
# hook skips quietly.
# Runs after 20-hexciri-thpm, so the staged theme is fresh on every
# switch. Skips quietly when the source is missing or Heroic has never
# run (no ~/.config/heroic); never dies, never fails the theme switch.
# Heroic only loads the file once the custom theme folder is set to
# ~/.config/heroic/themes/ and "thpm" is selected in Heroic Settings >
# Accessibility > Custom Themes (one-time setup); after that, switches
# apply (restart Heroic if it does not hot-reload the file).
SRC_HEXCIRI="$HOME/.local/state/hexciri/current/theme/thpm-heroic.css"
SRC_OMARCHY="$HOME/.local/state/omarchy/current/theme/thpm-heroic.css"
DST_DIR="$HOME/.config/heroic/themes"
DST="$DST_DIR/thpm.css"
[ -d "$HOME/.config/heroic" ] || exit 0
SRC=""
[ -f "$SRC_HEXCIRI" ] && SRC="$SRC_HEXCIRI"
[ -z "$SRC" ] && [ -f "$SRC_OMARCHY" ] && SRC="$SRC_OMARCHY"
[ -n "$SRC" ] || exit 0
mkdir -p "$DST_DIR" 2>/dev/null || exit 0
ln -sfn "$SRC" "$DST" 2>/dev/null || exit 0
exit 0
