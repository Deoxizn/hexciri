import sys

root = sys.argv[1]
changed = []

# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run). Anchors use the
# fork-renamed CLI name hexciri-display-text-size, which the installer's
# rename map has already produced by the time patches run.
REPLACEMENTS = [
    # #20026: 5120x2160 is "5K2K", between the 5K and 4K checks.
    ("shell/plugins/panels/monitor/Model.js",
     "  if (w >= 5120 && h >= 2880) return \"5K\"\n"
     "  if (w >= 3840 && h >= 2160) return \"4K\"",
     "  if (w >= 5120 && h >= 2880) return \"5K\"\n"
     "  if (w >= 5120 && h >= 2160) return \"5K2K\"\n"
     "  if (w >= 3840 && h >= 2160) return \"4K\"",
     "Model.js resolutionLabel(): 5120x2160 is 5K2K"),
    # #20143: pendingTextSize property + setTextSize queues while the
    # CLI process is running.
    ("shell/plugins/panels/monitor/Panel.qml",
     "  function setTextSize(px) {\n"
     "    textScaleProc.command = [\"hexciri-display-text-size\", String(px)]\n"
     "    if (!textScaleProc.running) textScaleProc.running = true\n"
     "  }",
     "  property int pendingTextSize: -1\n"
     "\n"
     "  function setTextSize(px) {\n"
     "    if (textScaleProc.running) {\n"
     "      pendingTextSize = px\n"
     "      return\n"
     "    }\n"
     "\n"
     "    pendingTextSize = -1\n"
     "    textScaleProc.command = [\"hexciri-display-text-size\", String(px)]\n"
     "    textScaleProc.running = true\n"
     "  }",
     "Panel.qml: pendingTextSize + setTextSize queues while busy"),
    # #20143: step input goes through applyTextSizeStop().
    ("shell/plugins/panels/monitor/Panel.qml",
     "  function adjustTextSize(deltaSteps) {\n"
     "    var idx = currentTextIndex() + deltaSteps\n"
     "    if (idx < 0) idx = 0\n"
     "    if (idx > textSizeStops.length - 1) idx = textSizeStops.length - 1\n"
     "    markReflowing()\n"
     "    textSizePreviewIndex = idx\n"
     "    setTextSize(textSizeStops[idx])\n"
     "  }",
     "  function applyTextSizeStop(idx) {\n"
     "    idx = Math.max(0, Math.min(textSizeStops.length - 1, Math.round(idx)))\n"
     "    markReflowing()\n"
     "    textSizePreviewIndex = idx\n"
     "    setTextSize(textSizeStops[idx])\n"
     "  }\n"
     "\n"
     "  function adjustTextSize(deltaSteps) {\n"
     "    applyTextSizeStop(currentTextIndex() + deltaSteps)\n"
     "  }",
     "Panel.qml: applyTextSizeStop() + adjustTextSize via it"),
    # #20143: closing the panel while no text-size change is in flight
    # clears a stale preview. Anchor starts below the line patch 17
    # adds inside the opened branch, so the two patches do not collide.
    ("shell/plugins/panels/monitor/Panel.qml",
     "      cursorActive = false\n"
     "    }\n"
     "  }",
     "      cursorActive = false\n"
     "    } else if (!textScaleProc.running) {\n"
     "      textSizePreviewIndex = -1\n"
     "    }\n"
     "  }",
     "Panel.qml onOpenedChanged: clear preview on close when idle"),
    # #20143: textScaleProc drains the queue on completion and clears
    # the preview on failure / once Style catches up.
    ("shell/plugins/panels/monitor/Panel.qml",
     "  Process {\n"
     "    id: textScaleProc\n"
     "    stdout: StdioCollector { waitForEnd: true }\n"
     "  }",
     "  Process {\n"
     "    id: textScaleProc\n"
     "    stdout: StdioCollector { waitForEnd: true }\n"
     "    onExited: function(exitCode) {\n"
     "      if (exitCode !== 0 && root.pendingTextSize < 0) root.textSizePreviewIndex = -1\n"
     "    }\n"
     "    onRunningChanged: {\n"
     "      if (running) return\n"
     "      if (root.pendingTextSize >= 0) {\n"
     "        var next = root.pendingTextSize\n"
     "        root.pendingTextSize = -1\n"
     "        root.setTextSize(next)\n"
     "      } else if (root.textSizePreviewIndex >= 0\n"
     "          && root.nearestTextStop(Style.font.baseSize) === root.textSizePreviewIndex) {\n"
     "        root.textSizePreviewIndex = -1\n"
     "      }\n"
     "    }\n"
     "  }",
     "Panel.qml textScaleProc: drain queue / clear preview on completion"),
    # #20143: slider release goes through applyTextSizeStop().
    ("shell/plugins/panels/monitor/Panel.qml",
     "                onReleased: function(v) { root.setTextSize(root.textSizeStops[Math.round(v)]) }",
     "                onReleased: function(v) { root.applyTextSizeStop(v) }",
     "Panel.qml textSizeSlider: release via applyTextSizeStop()"),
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
print("5k2k-monitor-panel patch: %d file edits applied" % len(changed))
