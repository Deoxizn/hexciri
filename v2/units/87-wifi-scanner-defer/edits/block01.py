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


# --- hexciri-dns: a real flush, only when systemd-resolved is the resolver ---
edit("bin/hexciri-dns",
     "# omarchy:args=[Cloudflare|Google|AliDNS|DHCP|Custom]\n# omarchy:examples=hexciri dns | hexciri dns Cloudflare | hexciri dns Custom\n",
     "# omarchy:args=[Cloudflare|Google|AliDNS|DHCP|Custom|flush]\n# omarchy:examples=hexciri dns | hexciri dns Cloudflare | hexciri dns Custom | hexciri dns flush\n",
     "dns: usage metadata lists flush")

edit("bin/hexciri-dns",
     '  echo "Usage: hexciri-dns [Cloudflare|Google|AliDNS|DHCP|Custom]" >&2\n',
     '  echo "Usage: hexciri-dns [Cloudflare|Google|AliDNS|DHCP|Custom|flush]" >&2\n',
     "dns: usage error lists flush")

edit("bin/hexciri-dns",
     """if ! provider=$(provider_from_arg "$1"); then
""",
     """# The resolver cache belongs to systemd-resolved. A NetworkManager
# restart is NOT a cache flush, so when resolved is not the active
# resolver say so and stop; the network panel hides the button then.
if [[ $1 == "flush" ]]; then
  if ! systemctl is-active --quiet systemd-resolved.service 2>/dev/null || ! resolvectl status >/dev/null 2>&1; then
    echo "Error: systemd-resolved is not active; there is no resolver cache to flush (DNS is provided by NetworkManager or another resolver)." >&2
    exit 1
  fi
  require_root flush
  resolvectl flush-caches
  echo "DNS cache flushed (systemd-resolved)."
  exit 0
fi

if ! provider=$(provider_from_arg "$1"); then
""",
     "dns: flush subcommand guarded on resolved")

# --- network panel: conditional Flush button ---
edit("shell/plugins/panels/network/Panel.qml",
     """  readonly property var dnsProviders: region === "cn" ? ["DHCP", "AliDNS", "Custom"] : ["DHCP", "Cloudflare", "Google", "Custom"]
  property int dnsIndex: 0
""",
     """  readonly property var dnsProviders: region === "cn" ? ["DHCP", "AliDNS", "Custom"] : ["DHCP", "Cloudflare", "Google", "Custom"]
  // dnsProviders.length is the flush button, when resolved is active.
  readonly property int dnsChoiceCount: dnsProviders.length + (resolvedActive ? 1 : 0)
  property int dnsIndex: 0
  // "" | "flushing" | "done" | "failed": drives the flush button.
  property string dnsFlushState: ""
  // systemd-resolved is the only resolver whose cache resolvectl flushes.
  // NetworkManager or another resolver means there is nothing to flush.
  property bool resolvedActive: false
""",
     "panel: flush state and resolver capability")

edit("shell/plugins/panels/network/Panel.qml",
     """    dnsIndex = Math.max(0, Math.min(dnsProviders.length - 1, dnsIndex + delta))
""",
     """    dnsIndex = Math.max(0, Math.min(dnsChoiceCount - 1, dnsIndex + delta))
""",
     "panel: keyboard reaches the flush button")

edit("shell/plugins/panels/network/Panel.qml",
     """  function activateDns() {
    if (dnsIndex < 0 || dnsIndex >= dnsProviders.length) return
""",
     """  function activateDns() {
    if (dnsIndex === dnsProviders.length) { flushDns(); return }
    if (dnsIndex < 0 || dnsIndex >= dnsProviders.length) return
""",
     "panel: Enter on the flush slot flushes")

edit("shell/plugins/panels/network/Panel.qml",
     """  function setDns(provider) {
""",
     """  function flushDns() {
    if (!resolvedActive || flushProc.running || actionProc.running) return
    flushedReset.stop()
    root.dnsFlushState = "flushing"
    flushProc.command = ["bash", "-c", root.dnsCommand("flush")]
    flushProc.running = true
  }

  function setDns(provider) {
""",
     "panel: flush action")

edit("shell/plugins/panels/network/Panel.qml",
     """  Process {
    id: bandProc
""",
     """  // Resolver cache flush, kept apart from actionProc so it never touches
  // the pending provider or band state.
  Process {
    id: flushProc
    onExited: function(exitCode) {
      root.dnsFlushState = exitCode === 0 ? "done" : "failed"
      flushedReset.restart()
    }
  }
  Timer {
    id: flushedReset
    interval: 2000
    onTriggered: root.dnsFlushState = ""
  }
  // The Flush button exists only when resolvectl can actually reach a
  // running systemd-resolved.
  Process {
    id: resolvedProc
    command: ["bash", "-c", "systemctl is-active --quiet systemd-resolved.service && resolvectl status >/dev/null 2>&1"]
    onExited: function(exitCode) {
      root.resolvedActive = exitCode === 0
      if (!root.resolvedActive && root.dnsIndex >= root.dnsProviders.length) root.dnsIndex = root.dnsProviders.length - 1
    }
  }

  Process {
    id: bandProc
""",
     "panel: flush process, reset timer and resolver probe")

edit("shell/plugins/panels/network/Panel.qml",
     """    if (!dnsProc.running) {
      dnsProc.command = ["bash", "-c", root.dnsCommand("") + "; hexciri-region"]
      dnsProc.running = true
    }
""",
     """    if (!dnsProc.running) {
      dnsProc.command = ["bash", "-c", root.dnsCommand("") + "; hexciri-region"]
      dnsProc.running = true
    }
    if (!resolvedProc.running) resolvedProc.running = true
""",
     "panel: probe the resolver with the DNS reading")

edit("shell/plugins/panels/network/Panel.qml",
     """        PanelSectionHeader {
          text: Commons.I18n.t("network.dnsProvider")
          foreground: root.bar.foreground
          fontFamily: root.bar.fontFamily
        }
""",
     """        RowLayout {
          width: parent.width
          PanelSectionHeader {
            text: Commons.I18n.t("network.dnsProvider")
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
          }
          // No resolved, no cache to flush: the button is absent, not dead.
          Button {
            visible: root.resolvedActive
            enabled: !flushProc.running && !actionProc.running
            text: root.dnsFlushState === "flushing" ? "Flushing…"
              : root.dnsFlushState === "done" ? "Flushed"
              : root.dnsFlushState === "failed" ? "Failed"
              : "Flush"
            iconText: root.dnsFlushState === "done" ? "󰄬"
              : root.dnsFlushState === "failed" ? "󰀦"
              : "󰑐"
            iconSpinning: root.dnsFlushState === "flushing"
            iconSize: Style.font.bodySmall
            tooltipText: "Flush DNS cache"
            fontSize: Style.font.bodySmall
            foreground: root.bar.foreground
            fontFamily: root.bar.fontFamily
            bordered: true
            hasCursor: root.cursorActive && root.focusSection === "dns" && root.dnsIndex === root.dnsProviders.length
            Layout.alignment: Qt.AlignVCenter
            onHovered: function(on) {
              if (!on) return
              root.cursorActive = true
              root.focusSection = "dns"
              root.dnsIndex = root.dnsProviders.length
            }
            onClicked: root.flushDns()
          }
        }
""",
     "panel: Flush button beside the DNS header")

print("dns flush: %d edits applied" % changed)
