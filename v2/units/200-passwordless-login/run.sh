#!/usr/bin/env bash
# Unit 200-passwordless-login: dracut-based passwordless boot (LUKS keyfile).
#
# Files-only unit (unit 182 precedent): the command ships as a files/bin/
# payload (the mirror subsumes the staging); there are no anchor edits and
# no installer steps, since the command is invoked by the user via Settings,
# not by the installer. The chmod + the bash -n below are the 93 precedent:
# push-files cannot set the exec bit, so a 644-mirrored bin would fail the
# installer's [ -x ] guard; deployment chmods bin/* +x anyway, this only
# matters for the fork tree.
set -euo pipefail
# shellcheck disable=SC1091
. "${UNIT_LIB:?UNIT_LIB not set}"
UNIT_DIR="${UNIT_DIR:?UNIT_DIR not set}"
UNIT_ID="${UNIT_ID:-200}"
FORK_OUT="${FORK_OUT:?FORK_OUT not set}"
bash -n "$FORK_OUT/bin/hexciri-setup-security-passwordless-login" || die "bash -n failed on hexciri-setup-security-passwordless-login"
chmod +x "$FORK_OUT/bin/hexciri-setup-security-passwordless-login"
info "  passwordless login: dracut LUKS keyfile command installed (Setup > Security > Passwordless Login; --check to test eligibility)"
