import os
import sys

INSTALLER_DIR = os.environ.get("INSTALLER_DIR", "")
if not INSTALLER_DIR:
    sys.exit("printer-panel-install-edits: INSTALLER_DIR is required")

path = os.path.join(INSTALLER_DIR, "install.sh")
s = open(path).read()

MARKER = "# Patch 197: printer widget in the tray's drawer"
if MARKER in s:
    print("install.sh printer migration: already present, skipping")
    sys.exit(0)

# Anchor: the end of the fork + placement guard (patch 129's block is
# NOT last in it; patch 183's Plymouth block follows it, so anchor on
# the guard line itself, which is unique).
old = "fi # end fork + placement guard (minimal re-apply: skipped in provision-only mode)\n"
if s.count(old) != 1:
    sys.exit("printer-panel-install-edits: anchor not found exactly once (count %d)" % s.count(old))

new_block = '''# Patch 197: printer widget in the tray's drawer (upstream PR #21769
# migration, ported inline: the fork runs no upstream migrations, so the
# migration file itself is not staged). The widget shows only while a
# printer is set up and starts nothing before that, so adding it to
# every existing bar is free. A bar that carries the community Printer
# plugin this widget grew out of (navjottomer.printer) gets the widget
# in its place, keeping its position and settings, and no bar ends up
# with two, which would announce every print twice. Runs on every
# update, guarded by the layout check so a second run changes nothing.
# Best-effort throughout: without a graphical session the shell calls
# are quiet no-ops and the layout edit still lands, and nothing here
# ever fails the install.
step "Putting the printer widget in the tray's drawer (patch 197, upstream #21769)"
# Runtime deps the panel needs that Hexciri does not otherwise install:
# system-config-printer (the panel's Settings button), cups-filters
# (the test-page PDF), avahi (network-printer discovery) and cups
# itself (ipptool, the scheduler socket). --needed makes this a no-op
# where they are already present; EOS base already ships CUPS.
run_pacman "Printer panel" -S --needed --noconfirm cups cups-filters avahi system-config-printer || warn "printer panel packages failed to install; the widget still appears once a printer is set up, but Settings / test page may not work"
_printer_config="$HOME/.config/hexciri/shell.json"
_printer_on_bar() {
  [[ -s $_printer_config ]] && jq -e --arg id "$1" '[.bar.layout[]?[]? | if type == "object" then .id else . end] | index($id)' "$_printer_config" >/dev/null 2>&1
}
_printer_already=false
_printer_on_bar hexciri.printer && _printer_already=true
if _printer_on_bar navjottomer.printer; then
  _printer_target="$(realpath -e -- "$_printer_config" 2>/dev/null || true)"
  _printer_tmp=""
  if [ -n "$_printer_target" ]; then _printer_tmp="$(mktemp "$(dirname "$_printer_target")/.hexciri-printer.XXXXXX" 2>/dev/null || true)"; fi
  if [ -n "$_printer_tmp" ] && jq --argjson already_placed "$_printer_already" '
    def migrate:
      if . == "navjottomer.printer" or (type == "object" and .id == "navjottomer.printer") then
        if $already_placed then empty
        elif type == "object" then .id = "hexciri.printer"
        else "hexciri.printer"
        end
      else .
      end;

    .bar.layout |= map_values(if type == "array" then map(migrate) else . end)
  ' "$_printer_target" >"$_printer_tmp" && chmod --reference="$_printer_target" "$_printer_tmp" && mv -- "$_printer_tmp" "$_printer_target"; then
    hexciri-shell -q shell reloadConfig
    if $_printer_already; then info "  patch 197: community Printer plugin entry removed (printer widget already on the bar)"; else info "  patch 197: community Printer plugin entry replaced with the printer widget (kept its place)"; fi
  else
    rm -f -- "$_printer_tmp"
    warn "could not update the printer widget in $_printer_config; the printer widget was not added"
  fi
  unset _printer_target _printer_tmp
elif ! $_printer_already; then
  hexciri-shell -q shell rescanPlugins
  hexciri bar put hexciri.printer --section tray >/dev/null 2>&1 && info "  patch 197: printer widget put in the tray's drawer" || warn "could not put the printer widget in the tray's drawer (no graphical session?); add it from the bar menu or with: hexciri bar put hexciri.printer --section tray"
else
  info "  patch 197: printer widget already on the bar (kept)"
fi
unset _printer_config _printer_already

'''
s = s.replace(old, new_block + old, 1)
with open(path, "w", encoding="utf-8") as f:
    f.write(s)
print("patched: install.sh printer migration")
