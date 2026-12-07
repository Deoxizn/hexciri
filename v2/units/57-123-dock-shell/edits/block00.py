import sys

fork = sys.argv[1]


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _read(rel):
    try:
        with open(fork + "/" + rel, encoding="utf-8") as f:
            return f.read()
    except FileNotFoundError:
        print("WARN: %s not in fork output, skipping" % rel)
        return None


def _write(rel, s):
    with open(fork + "/" + rel, "w", encoding="utf-8") as f:
        f.write(s)


def _replace_once(s, rel, old, new, what):
    """If new is already there, skip; elif old occurs exactly once, replace;
    else die. Returns (new_s, changed_bool)."""
    if new in s:
        print("%s: already present, skipping" % what)
        return s, False
    if s.count(old) != 1:
        _die("anchor for %s occurs %d times, want exactly 1 in %s"
             % (what, s.count(old), rel))
    return s.replace(old, new, 1), True


# --- 1. bin/hexciri-launch-shell: new MALLOC_CONF value + comment ---
rel = "bin/hexciri-launch-shell"
s = _read(rel)
if s is not None:
    if "thp:never" in s:
        print("launch-shell jemalloc tune: already present, skipping")
    else:
        # Patch 16's in-function comment + MALLOC_CONF line, replaced by
        # upstream's new value. The comment is dropped with the value: it
        # describes tcache_max/background_thread, which the new value drops.
        old16 = (
            "  # Quickshell links jemalloc, which creates 4 * ncpus arenas by default and\n"
            "  # keeps dirty/muzzy pages from startup bursts (QML compilation, icon scanning,\n"
            "  # image decoding, Mesa shaders) resident. Two arenas, a 4 KiB thread cache,\n"
            "  # and a background purge thread return those pages quickly without stalling\n"
            "  # the GUI or render threads.\n"
            '  MALLOC_CONF="${MALLOC_CONF:-narenas:2,tcache_max:4096,background_thread:true,dirty_decay_ms:1000,muzzy_decay_ms:0}" \\\n'
        )
        new57 = '  MALLOC_CONF="narenas:2,dirty_decay_ms:1000,muzzy_decay_ms:0,thp:never" \\\n'
        changed = False
        if old16 in s:
            # Transitional: patch 16 ran before this patch (pre-consolidation
            # tree). Replace its value, as before.
            s, changed = _replace_once(s, rel, old16, new57, "launch-shell MALLOC_CONF value")
        else:
            # No patch 16: insert the new value before the plain
            # startup-background env line, re-indenting that line to four
            # spaces exactly as 16 did. Fork spelling first, upstream as
            # a fallback for a tree the rename has not reached yet.
            for var in ("HEXCIRI_STARTUP_BACKGROUND", "OMARCHY_STARTUP_BACKGROUND"):
                old_env = '  %s="$startup_background" \\\n' % var
                if s.count(old_env) == 1:
                    s = s.replace(old_env, new57 + '    %s="$startup_background" \\\n' % var, 1)
                    changed = True
                    break
            if not changed:
                _die("launch-shell MALLOC_CONF anchor not found in %s (no patch-16 block, no plain startup-background line)" % rel)
        if changed:
            # Upstream's comment, above run_shell() exactly as upstream has
            # it. Fork spelling of the crash-watch line first, upstream as
            # a fallback for a tree the rename has not reached yet.
            comment = (
                "#\n"
                "# Quickshell links libjemalloc.so.2, whose default 4*ncpu arenas, 10s decay,\n"
                "# and THP-backed 4 MiB extents hold ~110 MiB of fragmented/idle heap on a\n"
                "# 16 GiB laptop. Constraining arenas, decay, and THP keeps idle RSS tight;\n"
                "# Util.execDetached/execArgv scrub MALLOC_CONF so launched apps don't inherit it.\n"
            )
            done = False
            for watch in ("hexciri-crash-watch", "omarchy-crash-watch"):
                old = ("# handler did, and systemd-coredump with %s reports the crash.\n"
                       "run_shell() {" % watch)
                if s.count(old) == 1:
                    s = s.replace(old, old.replace("run_shell() {", comment + "run_shell() {"), 1)
                    done = True
                    break
            if not done:
                _die("run_shell() comment anchor not found in %s" % rel)
            _write(rel, s)
            print("patched: launch-shell jemalloc tune in %s (PR #20409)" % rel)
        else:
            # New value already there but the old comment block was also
            # replaced already; nothing to write.
            pass

# --- 2. shell/Commons/Util.qml: scrub MALLOC_CONF from launched apps ---
rel = "shell/Commons/Util.qml"
s = _read(rel)
if s is not None:
    changed_any = False
    s, c = _replace_once(
        s, rel,
        '    Quickshell.execDetached(["bash", "-lc", command])',
        '    Quickshell.execDetached(["env", "-u", "MALLOC_CONF", "bash", "-lc", command])',
        "Util.execDetached MALLOC_CONF scrub")
    changed_any = changed_any or c
    s, c = _replace_once(
        s, rel,
        "  // xdg-open) need. Prefer this over execDetached for anything built from input.",
        "  // xdg-open) need. Scrub MALLOC_CONF so Quickshell's jemalloc arena/THP cap\n"
        "  // does not propagate into launched apps. Prefer this over execDetached for\n"
        "  // anything built from input.",
        "Util.execArgv MALLOC_CONF comment")
    changed_any = changed_any or c
    s, c = _replace_once(
        s, rel,
        '    Quickshell.execDetached(["bash", "-lc", \'exec "$@"\', "bash"].concat(argv))',
        '    Quickshell.execDetached(["env", "-u", "MALLOC_CONF", "bash", "-lc", \'exec "$@"\', "bash"].concat(argv))',
        "Util.execArgv MALLOC_CONF scrub")
    changed_any = changed_any or c
    if changed_any:
        if s.count('"env", "-u", "MALLOC_CONF"') != 2:
            _die("MALLOC_CONF scrub occurs %d times in %s, want exactly 2"
                 % (s.count('"env", "-u", "MALLOC_CONF"'), rel))
        _write(rel, s)
        print("patched: Util.execDetached/execArgv MALLOC_CONF scrub in %s (PR #20409)" % rel)

# --- 3. shell/plugins/dock/DockWindow.qml: unmap the dock when hidden ---
rel = "shell/plugins/dock/DockWindow.qml"
s = _read(rel)
if s is not None:
    if "visible: window.present" in s or "visible: window.shown" in s:
        print("dock unmap: already present, skipping")
    else:
        old_head = (
            "// One screen's dock. It stays mapped and only hides its contents, so switching\n"
            "// to a floating workspace does not wait on a fresh layer surface. While hidden the\n"
            "// mask is empty and clicks fall through to the windows below.\n"
            "PanelWindow {\n"
            "  id: window\n"
        )
        new_head = (
            "// One screen's dock. Mapped only while this screen is on a floating workspace\n"
            "// so tiled workspaces do not hold a live layer surface and dmabuf swapchain.\n"
            "PanelWindow {\n"
            "  id: window\n"
            "  visible: window.shown\n"
        )
        s, _ = _replace_once(s, rel, old_head, new_head, "dock header comment + visible")
        old_opacity = (
            "    // Switching between tiled and floating workspaces shows and hides the dock\n"
            "    // at once, with nothing to watch in between. Hidden by opacity rather than\n"
            "    // visibility, so the icons keep their textures and are drawn on the first\n"
            "    // frame back instead of being uploaded again.\n"
            "    opacity: window.shown ? 1 : 0\n"
        )
        if s.count(old_opacity) != 1:
            _die("opacity-hide anchor occurs %d times, want exactly 1 in %s"
                 % (s.count(old_opacity), rel))
        s = s.replace(old_opacity, "", 1)
        if "opacity: window.shown ? 1 : 0" in s:
            _die("opacity-hide line still present after edit in %s" % rel)
        _write(rel, s)
        print("patched: dock unmapped when hidden in %s (PR #20409)" % rel)
