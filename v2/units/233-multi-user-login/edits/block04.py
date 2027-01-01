"""Stage 4 (#26187): Add User panel i18n keys and TextField binding-loop fix."""
import json
import sys
from pathlib import Path

fork_out = Path(sys.argv[1])
patched = []

# 1. default/i18n/en/shell.json: adduser.* keys
i18n_path = fork_out / "default/i18n/en/shell.json"
data = json.loads(i18n_path.read_text())
additions = {
    "adduser.addAction": "Add",
    "adduser.againPlaceholder": "Same password again",
    "adduser.againTitle": "Once more",
    "adduser.cancelAction": "Cancel",
    "adduser.closeAction": "Close",
    "adduser.continueAction": "Continue",
    "adduser.diskLockAction": "Turn off Disk Lock",
    "adduser.diskLockBody": "Disk Lock keeps a single password on the disk. Adding someone turns it off, and the disk password alone opens the disk again.",
    "adduser.diskLockTitle": "Disk Lock is for one person",
    "adduser.doneBody": "Their password opens their desktop, at startup and on the lock screen.",
    "adduser.doneTitle": "%1 can sign in now",
    "adduser.failAuthExpired": "Your password changed before the account was added. Start again.",
    "adduser.failBootCheck": "Could not check how this computer verifies disk passwords at boot.",
    "adduser.failDiskLock": "Could not finish turning off Disk Lock. Check Disk Lock before trying again.",
    "adduser.failDiskLockOn": "Disk Lock was turned on before the account was added. Start again to turn it off.",
    "adduser.failDiskMismatch": "Your login password doesn't open the disk. Make them the same first.",
    "adduser.failDiskUnknown": "Could not check whether this computer's disk is encrypted.",
    "adduser.failGeneric": "Nothing was changed.",
    "adduser.failLuks1": "This disk's encryption can't tell people apart.",
    "adduser.failNoRoom": "The disk has no room for another password.",
    "adduser.failNotAdmin": "Only an administrator can add people.",
    "adduser.failPartial": "Setup stopped and some changes may remain. Check People and Disk Lock before trying again.",
    "adduser.failSingleSlot": "This computer's encrypted disk opens for one person only.",
    "adduser.failTimeout": "Timed out waiting for input. Open this again to start over.",
    "adduser.failTitle": "Could not add %1",
    "adduser.failTooMany": "Too many tries. Open this again to start over.",
    "adduser.keysBack": "Enter Next · Shift+Tab Back · Esc Cancel",
    "adduser.keysClose": "Esc Close",
    "adduser.keysNext": "Enter Next · Esc Cancel",
    "adduser.keysRole": "← → Choose · Enter Next · Shift+Tab Back · Esc Cancel",
    "adduser.mismatch": "Those didn't match. Start over.",
    "adduser.nameBody": "A short username: lowercase letters, numbers, - and _.",
    "adduser.nameHome": "/home/%1 already exists. Move it away first.",
    "adduser.nameInvalid": "A username starts with a letter and uses only lowercase letters, numbers, - and _.",
    "adduser.namePlaceholder": "Username",
    "adduser.nameTaken": "%1 is already taken",
    "adduser.nameTitle": "Who's joining this computer?",
    "adduser.passwordBody": "The password alone tells this computer it's them, so it has to be theirs and nobody else's.",
    "adduser.passwordBodyEncrypted": "The password alone opens the disk and tells this computer it's them, so it has to be theirs and nobody else's.",
    "adduser.passwordOpensDisk": "That password already opens the disk. Choose another.",
    "adduser.passwordPlaceholder": "Password",
    "adduser.passwordShort": "A password needs at least 6 characters",
    "adduser.passwordTitle": "A password for %1",
    "adduser.passwordUsed": "That password is already used on this computer. Choose another.",
    "adduser.progressPercent": "%1%",
    "adduser.roleAdmin": "Administrator",
    "adduser.roleAdminBody": "Can also install software, change settings and add people.",
    "adduser.roleStandard": "Standard",
    "adduser.roleStandardBody": "Uses apps and keeps their own files.",
    "adduser.roleTitle": "What can %1 do?",
    "adduser.securityKey": "If your security key is flashing, touch it.",
    "adduser.stepAccount": "Creating the account…",
    "adduser.stepDiskLock": "Turning off Disk Lock…",
    "adduser.stepKey": "Adding their key to the disk…",
    "adduser.stepLogin": "Setting up sign-in…",
    "adduser.them": "them",
    "adduser.unfinishedBody": "A change stopped part way. Complete it under Update > Password first.",
    "adduser.unfinishedTitle": "Finish changing your password",
    "adduser.working": "This takes a few seconds.",
    "adduser.workingEncrypted": "Cutting a key for the disk. Keep your computer on.",
    "adduser.workingTitle": "Adding %1",
    "adduser.wrong": "That isn't your password",
    "adduser.yoursBody": "It says you're the one adding someone.",
    "adduser.yoursPlaceholder": "Your password",
    "adduser.yoursTitle": "First, your password",
}
added = 0
for k, v in additions.items():
    if k not in data:
        data[k] = v
        added += 1
if added:
    i18n_path.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    patched.append(f"default/i18n/en/shell.json: +{added} adduser keys")

# 2. shell/Ui/TextField.qml: avoid Qt6 fontChanged binding loop
tf_path = fork_out / "shell/Ui/TextField.qml"
tf = tf_path.read_text()
old = "  font.letterSpacing: _masked && text.length > 0 ? Math.round(font.pixelSize * 0.25) : 0\n"
new = "  font.letterSpacing: _masked && text.length > 0 ? Math.round(Style.font.body * 0.25) : 0\n"
if new not in tf:
    if tf.count(old) != 1:
        sys.exit(f"233/block04: TextField.qml anchor count={tf.count(old)}")
    tf_path.write_text(tf.replace(old, new, 1))
    patched.append("shell/Ui/TextField.qml: Style.font.body letterSpacing")

if patched:
    print("patched:", ", ".join(patched))
else:
    print("233/block04: already present, skipping")
