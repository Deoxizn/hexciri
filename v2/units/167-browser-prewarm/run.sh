#!/usr/bin/env bash
# Unit 167-browser-prewarm: hidden browser prewarm (>=5G, ExecStop quit) (legacy patch 167).
#
# Phase 2 shape: the extracted python block(s) below are verbatim from
# the legacy patch (edits/*.py); run.sh only wires argv and the
# validations. The install.sh half of the patch is folded into the
# committed base install.sh, so run.sh never touches install.sh
# itself; the install.sh half (prewarm unit place step) is folded into the base..
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-167}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$UNIT_DIR/.." && pwd)}"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$UNIT_DIR/../.." && pwd)}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
step "Applying browser prewarm (unit 167)"
python3 "$UNIT_DIR/edits/edit.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/edit.py failed"
python3 "$UNIT_DIR/edits/block02.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block02.py failed"
python3 "$UNIT_DIR/edits/block03.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block03.py failed"
python3 "$UNIT_DIR/edits/block04.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block04.py failed"
python3 "$UNIT_DIR/edits/block05.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block05.py failed"
python3 "$UNIT_DIR/edits/block06.py" "$FORK_OUT" || unit_die "$UNIT_ID" "edits/block06.py failed"
bash -n "$FORK_OUT/bin/hexciri-provision-first-run" || die "hexciri-provision-first-run fails bash -n"
bash -n "$INSTALLER_DIR/install.sh" || die "install.sh fails bash -n after the patch 167 edit"
grep -q 'hexciri-cmd-default-browser' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" || die "prewarm launcher lost the default-browser lookup"
grep -q '/usr/bin/brave-origin' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" || die "prewarm launcher lost the brave-origin case"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the prewarm unit"
grep -q 'browser.restartCloseWindows' "$FORK_OUT/bin/hexciri-restart-browser" || die "restart-browser lost the close-windows string"
grep -q 'HEXCIRI_CGROUP_ROOT' "$FORK_OUT/bin/hexciri-cmd-browser-prewarm-stop" || die "prewarm-stop lost the HEXCIRI_CGROUP_ROOT override"
grep -q 'ExecStart=/usr/share/hexciri/bin/hexciri-launch-browser-prewarm' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit ExecStart is not the fork bin path"
grep -q 'ExecStop=/usr/share/hexciri/bin/hexciri-cmd-browser-prewarm-stop' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit lost the ExecStop helper"
grep -q 'ConditionMemory=>=5G' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit is not the 8 GB (>=5G) threshold"
grep -q 'ConditionPathExists=%h/.config/hexciri/browser-prewarm' "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service" || die "prewarm unit lost opt-in ConditionPathExists"
grep -q 'run_first_run_script()' "$FORK_OUT/bin/hexciri-provision-first-run" || die "hexciri-provision-first-run lost missing-script guard"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/bin/hexciri-system" || die "system lost the prewarm stop on logout"
grep -q 'hexciri-restart-browser --quiet' "$FORK_OUT/bin/hexciri-update" || die "update lost the hidden-browser restart"
grep -q 'hexciri-browser-prewarm.service' "$FORK_OUT/default/hypr/autostart.lua" || die "autostart lost the prewarm start"
grep -q 'browser.restartCloseWindows' "$FORK_OUT/default/i18n/en/cli.json" || die "cli.json lost browser.restartCloseWindows"
grep -q 'update.process.browser' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost update.process.browser"
grep -q '"trigger.power-profile"' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost trigger.power-profile"
grep -q '"install.hexciri-pkgs"' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost install.hexciri-pkgs"
grep -q '"install.hexciri-pkgs.hyprsm"' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost install.hexciri-pkgs.hyprsm"
grep -q '"install.hexciri-pkgs.hyprcalc"' "$FORK_OUT/default/i18n/en/menu.json" || die "menu.json lost install.hexciri-pkgs.hyprcalc"
grep -q 'update.process.browser' "$FORK_OUT/default/hexciri/hexciri-menu.jsonc" || die "menu.jsonc lost update.process.browser"
grep -q 'hexciri-browser-prewarm.service' "$INSTALLER_DIR/install.sh" || die "install.sh lost the prewarm unit place step"
if grep -q 'omarchy' "$FORK_OUT/bin/hexciri-launch-browser-prewarm" "$FORK_OUT/bin/hexciri-restart-browser" "$FORK_OUT/bin/hexciri-cmd-browser-prewarm-stop" "$FORK_OUT/etc/systemd/user/hexciri-browser-prewarm.service"; then
  die "upstream 'omarchy' reference survived in a prewarm file"
fi
