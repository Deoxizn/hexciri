import sys

root = sys.argv[1]
fp = root + "/shell/plugins/dock/DockWindow.qml"

# Upstream #23067: going from dock off back to hidden showed the dock fully
# extended for a few frames before it slid off the edge. tuckWorkspace now
# follows `present` too, settled after bindings update, so a dock coming back
# is immediately on the workspace it belongs to (same pattern it already used
# for workspace switches).
EDITS = [
    (
        """    // The workspace the dock has been placed on. It follows a switch only
    // once everything the switch changes has settled, so whatever comes of
    // the switch finds the two apart, in whichever order the bindings update.
    property int tuckWorkspace: -1
""",
        """    // The last settled workspace where the dock was present, or null while off.
    // Settle after bindings update so a remap or workspace switch snaps into place.
    property var tuckWorkspace: null
""",
        "tuckWorkspace follows present",
    ),
    (
        """    function settleWorkspace() {
      tuckWorkspace = window.workspaceId
    }
""",
        """    function settleWorkspace() {
      tuckWorkspace = window.present ? window.workspaceId : null
    }
""",
        "settleWorkspace records presence",
    ),
    (
        """      function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
""",
        """      function onWorkspaceIdChanged() { Qt.callLater(body.settleWorkspace) }
      function onPresentChanged() { Qt.callLater(body.settleWorkspace) }
""",
        "settle again when presence changes",
    ),
]

with open(fp) as f:
    s = f.read()
changed = 0
for old, new, label in EDITS:
    if old not in s and new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        print("ERROR: anchor not found exactly once in %s (count %d): %s" % (fp, s.count(old), label), file=sys.stderr)
        sys.exit(1)
    s = s.replace(old, new, 1)
    changed += 1
    print("patched: %s" % label)
with open(fp, "w") as f:
    f.write(s)
print("dock present-tuck: %d edits applied" % changed)
