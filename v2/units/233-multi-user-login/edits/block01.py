"""Stage 1 (#24764): core multi-user login edits against fork-out.

Preserves:
- unit 179/180 PAM stacks (greetd-greeter + hexciri-login)
- unit 180/207 fingerprint hint and pending:null sentinel in default/splash/ui/greeter.qml
- unit 181 non-TPM2 default/splash/answer wrapper
- unit 199 #19052 and #26104 lock fixes in shell/plugins/lock/Service.qml
"""
import json
import sys
from pathlib import Path

fork_out = Path(sys.argv[1])
patched = []


def replace_once(rel: str, old: str, new: str, marker: str) -> None:
    p = fork_out / rel
    if not p.exists():
        sys.exit(f"233/block01: missing {rel}")
    s = p.read_text()
    if marker in s:
        return
    count = s.count(old)
    if count != 1:
        sys.exit(f"233/block01: {rel} anchor count={count} (want 1) for marker={marker!r}")
    p.write_text(s.replace(old, new, 1))
    patched.append(f"{rel}: {marker}")


def update_json(rel: str, additions: dict) -> None:
    p = fork_out / rel
    data = json.loads(p.read_text())
    changed = False
    for k, v in additions.items():
        if k not in data:
            data[k] = v
            changed = True
    if changed:
        # Keep sorted keys? Preserve existing order and append cleanly.
        p.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
        patched.append(f"{rel}: +{len(additions)} keys")


# 1. bin/hexciri: add user group description
replace_once(
    "bin/hexciri",
    'GROUP_DESCRIPTIONS[update]="Hexciri and system updates"\n',
    'GROUP_DESCRIPTIONS[update]="Hexciri and system updates"\n'
    'GROUP_DESCRIPTIONS[user]="People who use this computer"\n',
    'GROUP_DESCRIPTIONS[user]=',
)

# 2. bin/hexciri-menu-input: add --password + XDG_RUNTIME_DIR temp dir
replace_once(
    "bin/hexciri-menu-input",
    '# omarchy:args=prompt [menu args...]\n',
    '# omarchy:args=prompt [--password] [--width <pixels>]\n',
    '--password',
)
replace_once(
    "bin/hexciri-menu-input",
    'menu_width=""\n',
    'menu_width=""\nsecret=false\n',
    'secret=false',
)
replace_once(
    "bin/hexciri-menu-input",
    '      menu_width="$1"\n      ;;\n  esac\n',
    '      menu_width="$1"\n      ;;\n'
    '    --password)\n'
    '      secret=true\n'
    '      ;;\n'
    '    *)\n'
    '      echo "hexciri-menu-input: unknown option: $1" >&2\n'
    '      exit 1\n'
    '      ;;\n'
    '  esac\n',
    'unknown option',
)
replace_once(
    "bin/hexciri-menu-input",
    'selection_file=$(mktemp)\n'
    'done_file=$(mktemp)\n'
    'rm -f "$done_file"\n'
    'trap \'rm -f "$selection_file" "$done_file"\' EXIT\n',
    'work_dir=$(mktemp -d -p "${XDG_RUNTIME_DIR:-/tmp}")\n'
    'selection_file="$work_dir/selection"\n'
    'done_file="$work_dir/done"\n'
    ': >"$selection_file"\n'
    'trap \'rm -rf "$work_dir"\' EXIT\n',
    'work_dir=$(mktemp -d',
)
replace_once(
    "bin/hexciri-menu-input",
    '  --arg width "$menu_width" \\\n'
    '  \'\n'
    '    {\n'
    '      mode: "input",\n'
    '      prompt: $prompt,\n'
    '      selectionFile: $selectionFile,\n'
    '      doneFile: $doneFile\n'
    '    }\n',
    '  --arg width "$menu_width" \\\n'
    '  --argjson secret "$secret" \\\n'
    '  \'\n'
    '    {\n'
    '      mode: "input",\n'
    '      prompt: $prompt,\n'
    '      selectionFile: $selectionFile,\n'
    '      doneFile: $doneFile,\n'
    '      secret: $secret\n'
    '    }\n',
    'secret: $secret',
)

# 3. bin/hexciri-migrate: non-admin sudo stand-in for per-user migrations
replace_once(
    "bin/hexciri-migrate",
    '# They change the user\'s own bar and dock, not those of the theme in use.\n'
    'if [[ -n $(pending_migrations) ]]; then\n'
    '  hexciri-shell -q shell setThemeAside true >/dev/null 2>&1 || true\n'
    '  trap \'hexciri-shell -q shell setThemeAside false >/dev/null 2>&1 || true\' EXIT\n'
    'fi\n',
    '# The machine-wide steps of a migration are an administrator\'s, done by their own\n'
    '# run of it. For anyone else sudo would refuse them, and the migration would ask\n'
    '# again at every login, so leave them out and run the account\'s own part.\n'
    'left_out=""\n'
    'if (( EUID != 0 )) && [[ " $(id -nG) " != *" wheel "* && -n $(getent group wheel | cut -d: -f4) ]]; then\n'
    '  left_out=$(mktemp)\n'
    '  trap \'rm -f "$left_out"\' EXIT\n'
    '  export HEXCIRI_SUDO_LEFT_OUT=$left_out\n'
    '  export PATH="$HEXCIRI_PATH/default/migrate:$PATH"\n'
    'fi\n\n'
    '# They change the user\'s own bar and dock, not those of the theme in use.\n'
    'if [[ -n $(pending_migrations) ]]; then\n'
    '  hexciri-shell -q shell setThemeAside true >/dev/null 2>&1 || true\n'
    '  trap \'hexciri-shell -q shell setThemeAside false >/dev/null 2>&1 || true; [[ -z $left_out ]] || rm -f "$left_out"\' EXIT\n'
    'fi\n',
    'HEXCIRI_SUDO_LEFT_OUT',
)
replace_once(
    "bin/hexciri-migrate",
    '    status=0\n'
    '    HEXCIRI_PATH="$HEXCIRI_PATH" bash -euo pipefail "$file" 3<&- {migration_lock_fd}>&- || status=$?\n'
    '\n'
    '    # 75 (EX_TEMPFAIL) means the migration is waiting on a package that has not\n'
    '    # landed yet, such as a dev checkout ahead of its settings package. It stays\n'
    '    # pending and holds back the rest of the queue, but the update goes on.\n'
    '    if (( status == 75 )); then\n'
    '      echo "$(hexciri-i18n update.migrationDeferred "${name%.sh}")"\n'
    '      deferred=1\n'
    '      break\n'
    '    elif (( status != 0 )); then\n'
    '      exit $status\n'
    '    fi\n',
    '    status=0\n'
    '    [[ -z $left_out ]] || : >"$left_out"\n'
    '    HEXCIRI_PATH="$HEXCIRI_PATH" bash -euo pipefail "$file" 3<&- {migration_lock_fd}>&- || status=$?\n'
    '\n'
    '    # 75 (EX_TEMPFAIL) means the migration is waiting on a package that has not\n'
    '    # landed yet, such as a dev checkout ahead of its settings package. It stays\n'
    '    # pending and holds back the rest of the queue, but the update goes on.\n'
    '    if (( status == 75 )) && [[ ! -s $left_out ]]; then\n'
    '      echo "$(hexciri-i18n update.migrationDeferred "${name%.sh}")"\n'
    '      deferred=1\n'
    '      break\n'
    '    elif (( status != 0 )) && [[ ! -s $left_out ]]; then\n'
    '      exit $status\n'
    '    fi\n',
    '[[ -z $left_out ]] || : >"$left_out"',
)

# 4. bin/hexciri-system: warn before reboot/shutdown while others are signed in
replace_once(
    "bin/hexciri-system",
    'exit_session() {\n',
    '# Whoever else has a desktop open would lose what they haven\'t saved.\n'
    'confirm_others() {\n'
    '  [[ $action != "logout" && -e /etc/hexciri/people ]] || return 0\n'
    '  local others anyway\n'
    '  others=$(loginctl list-sessions --json=short | jq -r --argjson uid "$UID" \\\n'
    '    \'[.[] | select(.seat == "seat0" and .class == "user" and .uid != $uid) | .user] | unique | join(", ")\')\n'
    '  [[ -n $others ]] || return 0\n'
    '\n'
    '  source "${HEXCIRI_PATH:-/usr/share/hexciri}/install/helpers/user-prompts.sh"\n'
    '  if [[ $action == "shutdown" ]]; then\n'
    '    anyway=$(hexciri-i18n system.shutdownAnyway)\n'
    '  else\n'
    '    anyway=$(hexciri-i18n system.rebootAnyway)\n'
    '  fi\n'
    '  [[ $(user_choose "$(hexciri-i18n system.othersSignedIn "$others")" "$(hexciri-i18n users.cancel)" "$anyway") == "$anyway" ]] \n'
    '}\n\n'
    'exit_session() {\n',
    'confirm_others()',
)
replace_once(
    "bin/hexciri-system",
    'elif [[ -z ${2:-} ]]; {\n'.replace("{", "").replace("}", "") + "",
    "",
    "confirm_others || exit 1",
) if False else replace_once(
    "bin/hexciri-system",
    'elif [[ -z ${2:-} ]]; then\n'
    '  # Survive closing the terminal that requested the session exit.\n',
    'elif [[ -z ${2:-} ]]; then\n'
    '  confirm_others || exit 1\n'
    '  # Survive closing the terminal that requested the session exit.\n',
    'confirm_others || exit 1',
)

# 5. bin/hexciri-system-login: switch=false with /etc/hexciri/people + umount bind
replace_once(
    "bin/hexciri-system-login",
    '  echo "text_mode = false"\n',
    '  echo "text_mode = false"\n'
    '  # With several people, a desktop can end behind someone else\'s, and greetd\n'
    '  # would switch to its console for the login screen (hexciri-login-screen).\n'
    '  [[ ! -e $root/etc/hexciri/people ]] || echo "switch = false"\n',
    'switch = false',
)
replace_once(
    "bin/hexciri-system-login",
    'chmod 0644 "$config.new"\nmv -f "$config.new" "$config"\n',
    'chmod 0644 "$config.new"\n'
    '# hexciri-login-select covers it for the boot.\n'
    '! mountpoint -q "$config" || umount "$config"\n'
    'mv -f "$config.new" "$config"\n',
    'mountpoint -q "$config"',
)

# 6. config/shell.json: add hexciri.people widget next to hexciri.power
replace_once(
    "config/shell.json",
    '        {\n'
    '          "id": "hexciri.power"\n'
    '        }\n',
    '        {\n'
    '          "id": "hexciri.power"\n'
    '        },\n'
    '        {\n'
    '          "id": "hexciri.people"\n'
    '        }\n',
    '"id": "hexciri.people"',
)

# 7. default/i18n/en/{cli,menu,shell}.json
update_json("default/i18n/en/cli.json", {
    "system.othersSignedIn": "Still signed in: %1",
    "system.rebootAnyway": "Reboot anyway",
    "system.shutdownAnyway": "Shut down anyway",
    "users.added": "%1 can sign in now",
    "users.addedBody": "Their password opens their desktop, at startup and on the lock screen.",
    "users.addFailed": "Could not add %1",
    "users.adding": "Adding %1",
    "users.administrator": "Administrator",
    "users.cancel": "Cancel",
    "users.changePassword": "Change Password",
    "users.confirmDelete": "Delete %1?",
    "users.confirmPassword": "Confirm password",
    "users.delete": "Delete",
    "users.deleted": "Deleted %1",
    "users.deletedBody": "Their account and files are gone.",
    "users.deleteFailed": "Could not delete %1",
    "users.deleteFiles": "Delete with files",
    "users.deleting": "Deleting %1",
    "users.diskLock": "Disk Lock is for one user",
    "users.keepFiles": "Delete, keep files",
    "users.keptBody": "Their files are yours now, in %1.",
    "users.mismatch": "Passwords don't match",
    "users.mismatchBody": "Type the same password both times.",
    "users.name": "Username",
    "users.passwordAdmin": "Ask an administrator",
    "users.passwordAdminBody": "Your password opens the disk too, so they change it under Setup > Users.",
    "users.passwordChanged": "Password changed",
    "users.passwordChangedBody": "%1 signs in with the new one from now on.",
    "users.passwordChanging": "Changing the password for %1",
    "users.passwordFailed": "Could not change the password",
    "users.passwordFor": "New password for %1",
    "users.passwordUnfinished": "Finish changing your password",
    "users.passwordUnfinishedBody": "A change stopped part way. Complete it under Update > Password first.",
    "users.role": "Account type for %1",
    "users.standard": "Standard",
    "users.turnOffDiskLock": "Turn off Disk Lock",
    "users.working": "This takes a few seconds.",
    "users.wrongPassword": "That isn't your password.",
    "users.yourPassword": "Your password",
})
update_json("default/i18n/en/menu.json", {
    "setup.users": {"label": "Users"},
    "setup.users.add": {"label": "Add"},
})
update_json("default/i18n/en/shell.json", {
    "people.add": "Add user",
    "people.here": "On screen",
    "people.notSignedIn": "Not signed in",
    "people.signedInCount": "%1 of %2 signed in",
    "people.signedInSince": "Signed in since %1",
    "people.title": "SWITCH USER",
    "people.users": "Users",
})

# 8. default/hexciri/hexciri-menu.jsonc: setup.users, setup.users.add, update.password
replace_once(
    "default/hexciri/hexciri-menu.jsonc",
    '  "setup.plugin.remove": {"icon":"󰭌","label":"Remove Plugin","when":"compgen -G \\"$HOME/.config/hexciri/plugins/*/manifest.json\\"","action":"hexciri-menu-plugin remove"},\n',
    '  "setup.plugin.remove": {"icon":"󰭌","label":"Remove Plugin","when":"compgen -G \\"$HOME/.config/hexciri/plugins/*/manifest.json\\"","action":"hexciri-menu-plugin remove"},\n'
    '  "setup.users": {"icon":"","label":"Users","searchTerms":["accounts","people","family"],"when":"[[ \\" $(id -nG) \\" == *\' wheel \'* ]]","provider":"users"},\n'
    '  "setup.users.add": {"icon":"","label":"Add","when":"[[ \\" $(id -nG) \\" == *\' wheel \'* ]]","action":"hexciri-user-add"},\n',
    '"setup.users"',
)
replace_once(
    "default/hexciri/hexciri-menu.jsonc",
    '  "update.firmware": {"icon":"","label":"Firmware","action":"hexciri-launch-floating-terminal-with-presentation hexciri-update-firmware"},\n',
    '  "update.firmware": {"icon":"","label":"Firmware","action":"hexciri-launch-floating-terminal-with-presentation hexciri-update-firmware"},\n'
    '  "update.password": {"icon":"","label":"Password","searchTerms":["change"],"action":"hexciri-user-password"},\n',
    '"update.password"',
)

# 9. default/splash/greeter: wait for active tty when /etc/hexciri/people exists
replace_once(
    "default/splash/greeter",
    '# Hyprland itself, not start-hyprland: after a crash that restarts it in safe\n',
    '# When a desktop ends behind someone else\'s, its console gets this login screen\n'
    '# while theirs is showing. Hyprland would bring its console up, so it waits.\n'
    'if [[ -e /etc/hexciri/people && -n ${XDG_VTNR:-} ]]; then\n'
    '  until [[ $(</sys/class/tty/tty0/active) == "tty$XDG_VTNR" ]]; do\n'
    '    sleep 1\n'
    '  done\n'
    'fi\n\n'
    '# Hyprland itself, not start-hyprland: after a crash that restarts it in safe\n',
    'tty$XDG_VTNR',
)

# 10. default/splash/greeter.lua: wake displays on input
replace_once(
    "default/splash/greeter.lua",
    '    disable_watchdog_warning = true,\n  },\n',
    '    disable_watchdog_warning = true,\n'
    '    -- ui/greeter.qml turns the displays off when nobody is typing.\n'
    '    key_press_enables_dpms = true,\n'
    '    mouse_move_enables_dpms = true,\n'
    '  },\n',
    'key_press_enables_dpms',
)

# 11. default/splash/ui/greeter.qml: match + resume + DPMS idle blanking
# Preserves unit 180/207 fingerprint hint, pending:null sentinel, authNote, fingerprintFlag!
replace_once(
    "default/splash/ui/greeter.qml",
    'import Quickshell.Services.Greetd\n',
    'import Quickshell.Services.Greetd\nimport Quickshell.Wayland\n',
    'import Quickshell.Wayland',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  property var pending: null\n',
    '  property var pending: null\n  property string accepted: ""\n',
    'property string accepted:',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  function submit() {\n'
    '    if (phase !== "password") return\n'
    '    pending = password.take()\n'
    '    phase = "progress"\n'
    '    fakeProgress.restart()\n'
    '    Greetd.createSession(user)\n'
    '  }\n',
    '  function submit() {\n'
    '    if (phase !== "password") return\n'
    '    pending = password.take()\n'
    '    phase = "progress"\n'
    '    fakeProgress.restart()\n'
    '    // Empty password is the fingerprint attempt (unit 180); go straight to\n'
    '    // the configured user without invoking hexciri-login-match.\n'
    '    if (pending === "") {\n'
    '      Greetd.createSession(user)\n'
    '      return\n'
    '    }\n'
    '    match.running = true\n'
    '  }\n\n'
    '  Process {\n'
    '    id: match\n'
    '    command: ["sudo", "-n", "/usr/share/hexciri/bin/hexciri-login-match"]\n'
    '    stdinEnabled: true\n'
    '    onStarted: write((root.pending ?? "") + "\\n")\n'
    '    stdout: StdioCollector {\n'
    '      onStreamFinished: {\n'
    '        const people = text.trim().split("\\n")\n'
    '        Greetd.createSession(people.includes(root.user) ? root.user : people[0] || root.user)\n'
    '      }\n'
    '    }\n'
    '  }\n\n'
    '  // Their desktop may be running already, locked. Then this shows it and ends\n'
    '  // the login screen; otherwise it fails, and they get a new one here.\n'
    '  Process {\n'
    '    id: resume\n'
    '    command: ["sudo", "-n", "/usr/share/hexciri/bin/hexciri-login-resume"]\n'
    '    onStarted: {\n'
    '      write(root.accepted + "\\n")\n'
    '      root.accepted = ""\n'
    '    }\n'
    '    onExited: function(exitCode, exitStatus) {\n'
    '      if (exitCode === 3) {\n'
    '        Greetd.cancelSession()\n'
    '        root.refuse()\n'
    '      } else if (exitCode !== 0) {\n'
    '        Greetd.launch(root.session, [], true)\n'
    '      }\n'
    '    }\n'
    '  }\n',
    'id: match',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '  function refuse() {\n'
    '    pending = null\n',
    '  function setDisplays(action) {\n'
    '    displays.command = ["hyprctl", "dispatch", `hl.dsp.dpms({ action = "${action}" })`]\n'
    '    displays.running = true\n'
    '  }\n\n'
    '  Process {\n'
    '    id: displays\n'
    '  }\n\n'
    '  // Input turns them back on (greeter.lua).\n'
    '  IdleMonitor {\n'
    '    id: idle\n'
    '    timeout: 30\n'
    '    respectInhibitors: false\n'
    '    onIsIdleChanged: if (isIdle && root.phase === "password") root.setDisplays("off")\n'
    '  }\n\n'
    '  // Waking from sleep brings no input, but the clock has jumped past the timer.\n'
    '  Timer {\n'
    '    property double last: 0\n'
    '    interval: 1000\n'
    '    repeat: true\n'
    '    running: idle.isIdle\n'
    '    onRunningChanged: last = Date.now()\n'
    '    onTriggered: {\n'
    '      const slept = Date.now() - last > 3000\n'
    '      last = Date.now()\n'
    '      if (!slept) return\n'
    '      root.setDisplays("on")\n'
    '      blankAgain.restart()\n'
    '    }\n'
    '  }\n\n'
    '  Timer {\n'
    '    id: blankAgain\n'
    '    interval: 30000\n'
    '    onTriggered: if (idle.isIdle && root.phase === "password") root.setDisplays("off")\n'
    '  }\n\n'
    '  function refuse() {\n'
    '    pending = null\n'
    '    accepted = ""\n',
    'id: displays',
)
replace_once(
    "default/splash/ui/greeter.qml",
    '      Greetd.respond(root.pending)\n'
    '      root.pending = null\n'
    '    }\n'
    '\n'
    '    function onReadyToLaunch() {\n'
    '      Greetd.launch(root.session, [], true)\n'
    '    }\n',
    '      Greetd.respond(root.pending)\n'
    '      root.accepted = root.pending\n'
    '      root.pending = null\n'
    '    }\n'
    '\n'
    '    function onReadyToLaunch() {\n'
    '      resume.stdinEnabled = true\n'
    '      resume.running = true\n'
    '    }\n',
    'root.accepted = root.pending',
)

# 12. shell/plugins/lock/Service.qml: multi-user login screen handoff
# Preserves unit 199 #19052 + #26104 + fingerprintChoiceChecked + fingerprintLidHidden
replace_once(
    "shell/plugins/lock/Service.qml",
    '    idleBlankTimer.stop()\n'
    '    sessionLock.locked = false\n',
    '    idleBlankTimer.stop()\n'
    '    sessionLock.locked = false\n'
    '    loginScreen.stdinEnabled = false\n',
    'loginScreen.stdinEnabled = false',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '  function runBlank() {\n',
    '  function runBlank() {\n'
    '    if (loginScreen.running) return\n',
    'if (loginScreen.running) return',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused || fingerprintLidHidden) return\n'
    '    if (fingerprintPam.active || fingerprintAuthenticating) return\n',
    '    if (!lockRequested || !sessionLock.secure || !fingerprintChoiceChecked || !fingerprintConfigured || fingerprintPaused || fingerprintLidHidden) return\n'
    '    if (fingerprintPam.active || fingerprintAuthenticating || loginScreen.running) return\n',
    'fingerprintAuthenticating || loginScreen.running',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '  WlSessionLock {\n'
    '    id: sessionLock\n',
    '  // With several people on the computer the login screen covers a locked\n'
    '  // desktop, for anyone\'s password. It ends well only once ours was given there,\n'
    '  // which root says; closing its stdin tells it we unlocked here instead. While\n'
    '  // it runs, the display and the fingerprint reader are its to look after.\n'
    '  Process {\n'
    '    id: loginScreen\n'
    '    command: ["bash", "-c", "[[ -e /etc/hexciri/people ]] && exec sudo -n /usr/share/hexciri/bin/hexciri-login-screen"]\n'
    '    onExited: function(exitCode, exitStatus) {\n'
    '      if (exitCode === 0 && exitStatus === 0) {\n'
    '        root.finishUnlock()\n'
    '      } else if (root.lockRequested) {\n'
    '        root.startFingerprint()\n'
    '        root.armBlankTimer()\n'
    '      }\n'
    '    }\n'
    '  }\n\n'
    '  WlSessionLock {\n'
    '    id: sessionLock\n',
    'id: loginScreen',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '        pendingSessionLockTimer.stop()\n'
    '        root.startFingerprint()\n'
    '      }\n'
    '    }\n'
    '\n'
    '    onLockStateChanged:',
    '        pendingSessionLockTimer.stop()\n'
    '        loginScreen.stdinEnabled = true\n'
    '        loginScreen.running = true\n'
    '      }\n'
    '    }\n'
    '\n'
    '    onLockStateChanged:',
    'loginScreen.running = true',
)
replace_once(
    "shell/plugins/lock/Service.qml",
    '      if (!locked && root.lockRequested) {\n'
    '        root.lockRequested = false\n'
    '        root.pendingSessionLock = false\n',
    '      if (!locked && root.lockRequested) {\n'
    '        root.lockRequested = false\n'
    '        loginScreen.stdinEnabled = false\n'
    '        root.pendingSessionLock = false\n',
    'root.lockRequested = false\n        loginScreen.stdinEnabled = false',
)

# 13. shell/plugins/menu/Menu.qml: dmenuSecret + stdin answer + users provider
replace_once(
    "shell/plugins/menu/Menu.qml",
    '  property int dmenuMaxHeight: 0\n',
    '  property int dmenuMaxHeight: 0\n'
    '  // An input for a password: shown as bullets, which don\'t say what they are, so\n'
    '  // the prompt stays above them. Never handed to an input method.\n'
    '  readonly property bool dmenuSecret: mode === "input" && dmenuSecretRequested\n'
    '  property bool dmenuSecretRequested: false\n',
    'dmenuSecretRequested',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '  property int cardHeight: root.dmenuActive\n'
    '    ? Math.min(cardChrome + (mode === "input" ? 0 : contentSpacing + visibleRowsHeight), panel.height - Style.gapsOut * 2)\n',
    '  property int cardHeight: root.dmenuActive\n'
    '    ? Math.min(cardChrome + (dmenuSecret ? secretLabel.height + contentSpacing : 0) + (mode === "input" ? 0 : contentSpacing + visibleRowsHeight), panel.height - Style.gapsOut * 2)\n',
    'secretLabel.height',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '    if (selection === null || selection === undefined) {\n'
    '      resultProc.command = ["bash", "-c", ": > " + Util.shellQuote(activeDoneFile)]\n'
    '    } else {\n'
    '      resultProc.command = ["bash", "-c", "printf \'%s\\\\n\' " + Util.shellQuote(selection) + " > " + Util.shellQuote(activeSelectionFile) + "; : > " + Util.shellQuote(activeDoneFile)]\n'
    '    }\n'
    '    resultProc.running = true\n',
    '    if (selection === null || selection === undefined) {\n'
    '      resultProc.answer = ""\n'
    '      resultProc.command = ["bash", "-c", ": > " + Util.shellQuote(activeDoneFile)]\n'
    '    } else {\n'
    '      // Over stdin, since any process can read another\'s arguments.\n'
    '      resultProc.answer = String(selection) + "\\n"\n'
    '      resultProc.command = ["bash", "-c", "cat > " + Util.shellQuote(activeSelectionFile) + "; : > " + Util.shellQuote(activeDoneFile)]\n'
    '    }\n'
    '    resultProc.stdinEnabled = true\n'
    '    resultProc.running = true\n',
    'resultProc.answer',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '      actionFor: function(value) { return "hexciri-language " + Util.shellQuote(value) }\n'
    '    }\n'
    '  })\n',
    '      actionFor: function(value) { return "hexciri-language " + Util.shellQuote(value) }\n'
    '    },\n'
    '    "users": {\n'
    '      script: "me=$(id -un); hexciri-user-list | while read -r u; do printf \'%s\\\\t%s\\\\t%s\\\\n\' \\"$u\\" \\"$u\\" \\"$me\\"; done",\n'
    '      icon: "\\uf007",\n'
    '      volatile: true,\n'
    '      actionFor: function(value) { return "hexciri-user-manage " + Util.shellQuote(value) }\n'
    '    }\n'
    '  })\n',
    '"users": {',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '    dmenuMaxHeight = Math.max(0, Number(payload.maxHeight || 0))\n',
    '    dmenuMaxHeight = Math.max(0, Number(payload.maxHeight || 0))\n'
    '    dmenuSecretRequested = payload.secret === true\n',
    'dmenuSecretRequested = payload.secret === true',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '  Process {\n'
    '    id: resultProc\n'
    '    onExited: {\n',
    '  Process {\n'
    '    id: resultProc\n'
    '    property string answer: ""\n'
    '    stdinEnabled: true\n'
    '    onStarted: {\n'
    '      write(answer)\n'
    '      answer = ""\n'
    '      stdinEnabled = false\n'
    '    }\n'
    '    onExited: {\n',
    'property string answer: ""',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '          mipmap: true\n'
    '        }\n'
    '\n'
    '        Rectangle {\n'
    '          width: parent.width\n'
    '          height: root.headerHeight\n',
    '          mipmap: true\n'
    '        }\n'
    '\n'
    '        Text {\n'
    '          id: secretLabel\n'
    '          textFormat: Text.PlainText\n'
    '          visible: root.dmenuSecret\n'
    '          width: parent.width\n'
    '          text: root.dmenuPrompt\n'
    '          color: root.foreground\n'
    '          opacity: 0.58\n'
    '          font.family: root.fontFamily\n'
    '          font.pixelSize: Style.font.heading\n'
    '          elide: Text.ElideRight\n'
    '        }\n'
    '\n'
    '        Rectangle {\n'
    '          width: parent.width\n'
    '          height: root.headerHeight\n',
    'id: secretLabel',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '            readOnly: root.deleteConfirmOpen\n'
    '            color: root.foreground\n',
    '            readOnly: root.deleteConfirmOpen\n'
    '            echoMode: root.dmenuSecret ? TextInput.Password : TextInput.Normal\n'
    '            inputMethodHints: root.dmenuSecret ? Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone\n'
    '            color: root.foreground\n',
    'echoMode: root.dmenuSecret',
)
replace_once(
    "shell/plugins/menu/Menu.qml",
    '            visible: !root.filterText && !filterInput.preeditText\n',
    '            visible: !root.filterText && !filterInput.preeditText && !root.dmenuSecret\n',
    '!root.dmenuSecret',
)

if patched:
    print("patched:", ", ".join(patched))
else:
    print("233/block01: already present, skipping")
