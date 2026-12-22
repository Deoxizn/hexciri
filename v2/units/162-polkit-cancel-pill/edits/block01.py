import sys

root = sys.argv[1]
changed = 0


def edit(path, old, new, label):
    global changed
    fp = root + "/" + path
    with open(fp) as f:
        s = f.read()
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        return
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    with open(fp, "w") as f:
        f.write(s.replace(old, new, 1))
    changed += 1
    print("patched: %s" % label)


edit('shell/plugins/polkit/PolkitModel.js',
     '\n// The program a pkexec prompt asks to run, as its message names it; empty for\n// any other prompt.\nfunction promptProgram(message) {\n  var match = String(message || "").match(/^Authentication is (?:needed|required) to run [`\']([^`\']+)[`\'] as /i)\n  return match ? match[1] : ""\n',
     '\n// The program a pkexec prompt asks to run, as its message names it; empty for\n// any other prompt.\n\n// Show control, bidi and zero-width characters as visible escapes (\\u202e), for\n// display only. pkexec joins the command line without escaping it, so a command\n// could otherwise render differently from what runs. The raw message stays what\n// promptProgram() and requester.py see.\nfunction visibleText(text) {\n  return String(text || "").replace(/[\\u0000-\\u0008\\u000b\\u000c\\u000e-\\u001f\\u007f-\\u009f\\u00ad\\u034f\\u061c\\u115f\\u17b4\\u17b5\\u180e\\u200b-\\u200f\\u2028-\\u202e\\u2060-\\u206f\\u3164\\ufe00-\\ufe0f\\ufeff\\uffa0\\ufff9-\\ufffb]/g, function(c) {\n    return "\\\\u" + ("0000" + c.charCodeAt(0).toString(16)).slice(-4)\n  })\n}\n\nfunction promptProgram(message) {\n  var match = String(message || "").match(/^Authentication is (?:needed|required) to run [`\']([^`\']+)[`\'] as /i)\n  return match ? match[1] : ""\n',
     'shell/plugins/polkit/PolkitModel.js hunk 1')

edit('shell/plugins/polkit/PolkitModel.js',
     '    fingerprintConfiguredFromPamConfig: fingerprintConfiguredFromPamConfig,\n    authorizationLabel: authorizationLabel,\n    promptProgram: promptProgram,\n    matchesProgram: matchesProgram,\n    expectedLabel: expectedLabel\n  }\n',
     '    fingerprintConfiguredFromPamConfig: fingerprintConfiguredFromPamConfig,\n    authorizationLabel: authorizationLabel,\n    promptProgram: promptProgram,\n    visibleText: visibleText,\n    matchesProgram: matchesProgram,\n    expectedLabel: expectedLabel\n  }\n',
     'shell/plugins/polkit/PolkitModel.js hunk 2')

edit('shell/plugins/polkit/PolkitAgent.qml',
     '  // stays at the end, which the line keeps in view however it\'s cut.\n  function authorizationLabel(message) {\n    if (driveDevice !== "") return currentLabel\n    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.promptProgram(message)\n    return message ? PolkitModel.authorizationLabel(message, I18n.t) : I18n.t("polkit.authenticationNeeded")\n  }\n\n',
     '  // stays at the end, which the line keeps in view however it\'s cut.\n  function authorizationLabel(message) {\n    if (driveDevice !== "") return currentLabel\n    if (currentLabel !== "") return currentLabel + " · " + PolkitModel.visibleText(PolkitModel.promptProgram(message))\n    return message ? PolkitModel.authorizationLabel(message, I18n.t) : I18n.t("polkit.authenticationNeeded")\n  }\n\n',
     'shell/plugins/polkit/PolkitAgent.qml hunk 3')

print("polkit bidi: %d edits applied" % changed)
