import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # Background: refuse non-absolute paths for native-size probes.
    ("shell/plugins/background/Background.qml",
     "    if (!path || isVideo(path) || nativeSizes[path] !== undefined || sizeQueue.indexOf(path) !== -1) return",
     "    if (!path || String(path).charAt(0) !== \"/\" || isVideo(path) || nativeSizes[path] !== undefined || sizeQueue.indexOf(path) !== -1) return",
     "Background requestNativeSize: refuse non-absolute paths"),
    # Background: "--" before the probed path so a leading "-" is not a flag.
    ("shell/plugins/background/Background.qml",
     "    sizeProbe.command = [\"magick\", \"identify\", \"-ping\", \"-format\", \"%w %h\", sizeProbe.path]",
     "    sizeProbe.command = [\"magick\", \"identify\", \"-ping\", \"-format\", \"%w %h\", \"--\", sizeProbe.path]",
     "Background probeNextSize: pass -- before the magick path"),
    # Indicators: only plain ids resolve into ../indicators/.
    ("shell/plugins/bar/widgets/Indicators.qml",
     "      source: indicatorSlot.indicatorId ? Qt.resolvedUrl(\"../indicators/\" + indicatorSlot.indicatorId + \".qml\") : \"\"",
     "      source: /^[A-Za-z0-9_-]+$/.test(indicatorSlot.indicatorId)\n"
     "        ? Qt.resolvedUrl(\"../indicators/\" + indicatorSlot.indicatorId + \".qml\")\n"
     "        : \"\"",
     "Indicators: validate indicator id before resolving its QML"),
    # Dock bringForward: hex-address validation, against the POST-patch-20
    # form (in-process dispatch, workspace arg, guards). The !window guard
    # and the guarded toplevel.activate() fallback from patch 20 survive.
    ("shell/plugins/dock/Dock.qml",
     "  function bringForward(window) {\n"
     "    if (!window) return\n"
     "    var address = String(window.address || \"\")\n"
     "    if (!address) {\n"
     "      if (window.toplevel && typeof window.toplevel.activate === \"function\") window.toplevel.activate()\n"
     "      return\n"
     "    }\n"
     "    if (address.indexOf(\"0x\") !== 0) address = \"0x\" + address\n"
     "    var target = \"window = \\\"address:\" + address + \"\\\"\"",
     "  function bringForward(window) {\n"
     "    if (!window) return\n"
     "    var address = String(window.address || \"\").trim()\n"
     "    if (address && address.indexOf(\"0x\") !== 0) address = \"0x\" + address\n"
     "    if (!/^0x[0-9a-f]+$/i.test(address)) {\n"
     "      if (window.toplevel && typeof window.toplevel.activate === \"function\") window.toplevel.activate()\n"
     "      return\n"
     "    }\n"
     "    var target = \"window = \\\"address:\" + address + \"\\\"\"",
     "Dock bringForward: validate hex window address before dispatch"),
    # Lock: settle each password attempt once, and always scrub
    # pendingPassword even when the lock was already dismissed.
    ("shell/plugins/lock/Service.qml",
     "  function handlePasswordFailure() {\n"
     "    if (!lockRequested) return\n"
     "\n"
     "    authenticatingPassword = false\n"
     "    enteredPassword = \"\"\n"
     "    pendingPassword = \"\"\n"
     "    failedAttempts += 1\n"
     "    failureMessage = I18n.t(\"lock.authenticationFailed\").arg(I18n.formatNumber(failedAttempts))\n"
     "    runWake()\n"
     "  }",
     "  // onError and onCompleted can both fire; settle each password attempt once\n"
     "  // and always clear pendingPassword even if the lock was already dismissed.\n"
     "  function handlePasswordFailure() {\n"
     "    if (!authenticatingPassword) return\n"
     "\n"
     "    authenticatingPassword = false\n"
     "    pendingPassword = \"\"\n"
     "\n"
     "    if (!lockRequested) return\n"
     "\n"
     "    enteredPassword = \"\"\n"
     "    failedAttempts += 1\n"
     "    failureMessage = I18n.t(\"lock.authenticationFailed\").arg(I18n.formatNumber(failedAttempts))\n"
     "    runWake()\n"
     "  }",
     "Lock handlePasswordFailure: settle once, always scrub pendingPassword"),
    # Lock: onCompleted settles through the same once-only gate instead of
    # clearing state unconditionally and then double-counting via onError.
    ("shell/plugins/lock/Service.qml",
     "    onCompleted: function(result) {\n"
     "      root.authenticatingPassword = false\n"
     "      root.pendingPassword = \"\"\n"
     "\n"
     "      if (!root.lockRequested) return\n"
     "      if (result === PamResult.Success) root.finishUnlock()\n"
     "      else root.handlePasswordFailure()\n"
     "    }",
     "    onCompleted: function(result) {\n"
     "      if (!root.authenticatingPassword) return\n"
     "\n"
     "      if (!root.lockRequested) {\n"
     "        root.authenticatingPassword = false\n"
     "        root.pendingPassword = \"\"\n"
     "        return\n"
     "      }\n"
     "\n"
     "      if (result === PamResult.Success) {\n"
     "        root.authenticatingPassword = false\n"
     "        root.pendingPassword = \"\"\n"
     "        root.finishUnlock()\n"
     "      } else {\n"
     "        root.handlePasswordFailure()\n"
     "      }\n"
     "    }",
     "Lock passwordPam onCompleted: settle once via authenticatingPassword gate"),
    # Tailscale panel: "j"/"k" type into the Mullvad search field; only
    # Down/Up move the region cursor.
    ("shell/plugins/panels/tailscale/Panel.qml",
     "                    if (event.key === Qt.Key_Down || event.text === \"j\") {\n"
     "                      root.moveMullvadRegionCursor(1)\n"
     "                      event.accepted = true\n"
     "                      return\n"
     "                    }\n"
     "                    if (event.key === Qt.Key_Up || event.text === \"k\") {\n"
     "                      root.moveMullvadRegionCursor(-1)\n"
     "                      event.accepted = true\n"
     "                      return\n"
     "                    }",
     "                    if (event.key === Qt.Key_Down) {\n"
     "                      root.moveMullvadRegionCursor(1)\n"
     "                      event.accepted = true\n"
     "                      return\n"
     "                    }\n"
     "                    if (event.key === Qt.Key_Up) {\n"
     "                      root.moveMullvadRegionCursor(-1)\n"
     "                      event.accepted = true\n"
     "                      return\n"
     "                    }",
     "Tailscale Mullvad search: j/k type instead of moving the cursor"),
    # Tailscale service: remember whether the panel wants full details
    # once, and reuse it for the status, exit-node, and account decisions.
    ("shell/plugins/panels/tailscale/Service.qml",
     "    var launched = false\n"
     "    if (!statusProcess.running) {\n"
     "      _statusOutput = \"\"\n"
     "      _statusError = \"\"\n"
     "      refreshing = true\n"
     "      _statusFullPeers = fullPeers === true || peersWanted || _pendingFullPeers",
     "    var launched = false\n"
     "    var wantPanelDetails = fullPeers === true || peersWanted\n"
     "    if (!statusProcess.running) {\n"
     "      _statusOutput = \"\"\n"
     "      _statusError = \"\"\n"
     "      refreshing = true\n"
     "      _statusFullPeers = wantPanelDetails || _pendingFullPeers",
     "Tailscale refresh: compute wantPanelDetails once for the poll"),
    ("shell/plugins/panels/tailscale/Service.qml",
     "    } else if ((fullPeers === true || peersWanted) && !_statusFullPeers) {",
     "    } else if (wantPanelDetails && !_statusFullPeers) {",
     "Tailscale refresh: reuse wantPanelDetails for the in-flight case"),
    # Tailscale service: a closed-panel (light) poll skips the Mullvad
    # exit-node list entirely.
    ("shell/plugins/panels/tailscale/Service.qml",
     "    if (!mullvadExitNodesProcess.running) {",
     "    if (wantPanelDetails && !mullvadExitNodesProcess.running) {",
     "Tailscale refresh: skip exit-node list while the panel is closed"),
    # Tailscale service: same gating for the account list.
    ("shell/plugins/panels/tailscale/Service.qml",
     "    var shouldRefreshAccounts = forceAccounts === true || accounts.length === 0 || now - _lastAccountsRefreshMs > 60000",
     "    var shouldRefreshAccounts = forceAccounts === true || (wantPanelDetails && (accounts.length === 0 || now - _lastAccountsRefreshMs > 60000))",
     "Tailscale refresh: skip account list while the panel is closed"),
    # Tailscale service: reject malformed usernames before pkexec.
    ("shell/plugins/panels/tailscale/Service.qml",
     "    if (!installed || operatorProcess.running || userName === \"\") return",
     "    if (!installed || operatorProcess.running || !/^[A-Za-z0-9_][A-Za-z0-9_.-]*$/.test(userName)) return",
     "Tailscale authorizeTailscaleOperator: validate the username"),
    # wifiqr: interface-name validation helper, ahead of close().
    ("shell/plugins/panels/wifiqr/Panel.qml",
     "  function close() {\n"
     "    root.opened = false\n"
     "    root.pendingShow = false\n"
     "    if (qrProc.running) {\n"
     "      root.expectedStop = true\n"
     "      qrProc.running = false\n"
     "    }\n"
     "    if (pwProc.running) pwProc.running = false",
     "  function safeIface(value) {\n"
     "    var name = String(value || \"\").trim()\n"
     "    return /^[A-Za-z0-9][A-Za-z0-9_.:-]*$/.test(name) ? name : \"\"\n"
     "  }\n"
     "\n"
     "  function close() {\n"
     "    root.opened = false\n"
     "    root.pendingShow = false\n"
     "    if (qrProc.running) {\n"
     "      root.expectedStop = true\n"
     "      qrProc.running = false\n"
     "    }\n"
     "    if (pwProc.running) {\n"
     "      root.pwExpectedStop = true\n"
     "      pwProc.running = false\n"
     "    }",
     "wifiqr: add safeIface + mark in-flight password fetch as expected stop on close"),
    # wifiqr generate(): validate the requested interface before it
    # reaches hexciri-network-qr; a bad name fails the card, not the shell.
    ("shell/plugins/panels/wifiqr/Panel.qml",
     "    qrProc.command = requestedIface\n"
     "      ? [\"hexciri-network-qr\", \"--meta\", requestedIface]\n"
     "      : [\"hexciri-network-qr\", \"--meta\"]",
     "    var rawIface = String(requestedIface || \"\").trim()\n"
     "    var validIface = safeIface(rawIface)\n"
     "    if (rawIface !== \"\" && validIface === \"\") {\n"
     "      loading = false\n"
     "      error = I18n.t(\"wifiqr.generateFailed\")\n"
     "      return\n"
     "    }\n"
     "    qrProc.command = validIface\n"
     "      ? [\"hexciri-network-qr\", \"--meta\", validIface]\n"
     "      : [\"hexciri-network-qr\", \"--meta\"]",
     "wifiqr generate: validate the interface before running the generator"),
    # wifiqr: never trust the generator's reported interface name either.
    ("shell/plugins/panels/wifiqr/Panel.qml",
     "    if (parsed.meta.iface !== \"\") iface = parsed.meta.iface",
     "    if (parsed.meta.iface !== \"\") iface = safeIface(parsed.meta.iface)",
     "wifiqr updateQr: validate the reported interface name"),
    # wifiqr togglePassword(): only a valid interface reaches
    # hexciri-network-password.
    ("shell/plugins/panels/wifiqr/Panel.qml",
     "    if (pwProc.running || !iface) return\n"
     "    passwordError = \"\"\n"
     "    // Only a deliberate new lookup lowers the canceled-fetch guard, right as\n"
     "    // it launches -- see the pwProc comment.\n"
     "    pwExpectedStop = false\n"
     "    pwProc.command = [\"hexciri-network-password\", iface]",
     "    var validIface = safeIface(iface)\n"
     "    if (pwProc.running || !validIface) return\n"
     "    passwordError = \"\"\n"
     "    // Only a deliberate new lookup lowers the canceled-fetch guard, right as\n"
     "    // it launches -- see the pwProc comment.\n"
     "    pwExpectedStop = false\n"
     "    pwProc.command = [\"hexciri-network-password\", validIface]",
     "wifiqr togglePassword: validate the interface before the password lookup"),
    # wifiqr: a short QR row no longer throws on charAt.
    ("shell/plugins/panels/wifiqr/Panel.qml",
     "                  color: root.qrRows[matrixRow].charAt(matrixColumn) === \"1\" ? \"#111111\" : \"transparent\"",
     "                  color: (root.qrRows[matrixRow] || \"\").charAt(matrixColumn) === \"1\" ? \"#111111\" : \"transparent\"",
     "wifiqr QR matrix: guard a short row before charAt"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping (%s)" % (rel, label))
        continue
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (rel, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    with open(fp, "w") as f:
        f.write(s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("lock-pam-hardening patch: %d file edits applied" % len(changed))
