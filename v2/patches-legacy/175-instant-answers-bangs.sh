#!/usr/bin/env bash
# Hexciri fork patch 175: instant answers + bang searches in the dock's app
# menu, and the shell side the menu needs for the same (upstream Omarchy
# PR #21333, "Show instant answers above the menu, and let plugins add
# their own", branch ninjaman0722:menu-instant-answers @ 2fd9daef, still
# open upstream, not merged). The menu half lives in Deoxizn/nyxiri-menu
# (nyx branch): Answers.js + Bangs.js + Menu.qml wiring there.
#
# What it does:
#   * Typing a question into the dock app menu's search line ("8 + 3",
#     "5 mi in km", "days until christmas", "time in tokyo", "#ff8800")
#     shows the answer in a small card just above the grid. Tab or
#     Ctrl+Enter copies it and closes the grid; Enter still launches the
#     selected app. All answers computed locally, no network.
#   * Bang searches, checked before the answers: "!g query" Google,
#     "!b" Brave, "!ddg" DuckDuckGo, "!yt" YouTube, "!arch" Arch Wiki,
#     plus "!wiki", "!gh", "!aur", "!man", "!searxng". Enter (or Tab)
#     runs the bang in the default browser and closes the grid. User bangs live
#     in ~/.config/hexciri/search-bangs.json and override the built-ins.
#     This replaces the old Super+Shift+S web search (see below).
#   * Plugins can add their own answers through a new "answers" entry
#     point: a QML object with answer(query) and optionally
#     pending(query). Built-in answers first, then enabled providers in
#     plugin-id order, first answer wins. The shell side is here
#     (shell.qml answerProviderEntries + PluginShellApi), so both the
#     menu and the dock see the same providers.
#   * Super+Shift+S is removed: the bind is gone from
#     v2/hexciri-custom-binds.lua (repo file, deployed by install.sh),
#     and the two stale comments patch 01 left in the region files are
#     corrected here. The old web search prompt
#     (hexciri-menu-input via hexciri-web-search) is gone; the search
#     line IS the web search now. hexciri-web-search stays as a terminal
#     utility, and its provider table is what Bangs.js mirrors.
#     Patch 51's Setup > Config search-provider picker rows are removed
#     by patch 51 itself (they picked the default for the removed flow);
#     patch 52's validation list is updated to match.
#
# FORK ADAPTATIONS (decided from the actual diffs + the live fork tree):
#   * PR-only port: the keybindings mode, snapshots provider, alt
#     variants, displayRows refactor, and uninstall-button changes in
#     the PR branch's Menu.qml are later upstream quattro drift, NOT
#     part of PR #21333, and are not ported.
#   * One engine, two copies: Answers.js + Bangs.js ship twice, once in
#     nyxiri-menu and once here (shell/plugins/dock/). The menu is an
#     external plugin and the dock lives in the shell tree, so no single
#     file is importable from both. The repo companions at
#     v2/dock-search/Answers.js + Bangs.js are the dock's copies; keep
#     them byte-identical to the menu's (the sim checks).
#   * omarchy-notification-send -> hexciri-notification-send in
#     copyAnswer (the fork rename). wl-copy is unchanged.
#   * The dock's shell gate: upstream hands answer providers to kind
#     "menu" only. The dock manifest is kind "service", id hexciri.dock,
#     so the gate here is menu kind OR id hexciri.dock.
#   * i18n: the PR's menu.answer.* keys go in default/i18n/en/shell.json
#     (where upstream keeps the flat "menu.*" strings), inserted before
#     "menu.inputPrompt" to keep the file alphabetical, plus a new
#     "menu.answer.bangHint" ("Enter to search") the PR has no
#     equivalent for. JSON edit, not a text anchor (patch 123
#     precedent for config/shell.json).
#   * AppGrid has no TextField: typing flows through keyCatcher, and
#     Tab is free there (the event.text fallback only takes printable
#     chars), so the Tab/Ctrl+Enter branches slot in before Return
#     exactly like the menu's. AppGrid has no dmenu mode and no
#     deleteConfirmOpen; the gates use root.opened and
#     !root.uninstallEntry instead.
#   * The dock's AppGrid is fed its shell object by Dock.qml (new
#     `shell: root.shell` on the instantiation); the shell object itself
#     is injected by shell.qml's plugin loader for every plugin root
#     with a `shell` property, menu and dock alike.
#
# This patch edits FORK_OUT/shell/plugins/dock/AppGrid.qml (answers +
# bangs wiring, answer card), FORK_OUT/shell/plugins/dock/Dock.qml
# (shell passthrough), FORK_OUT/shell/shell.qml
# (answerProviderEntries + the PluginShellApi gate),
# FORK_OUT/shell/services/PluginShellApi.qml (answerProviderEntries),
# FORK_OUT/default/i18n/en/shell.json (menu.answer.* keys),
# FORK_OUT/default/hypr/bindings/regions/global.lua + cn.lua (stale
# Super+Shift+S comments from patch 01), and creates
# FORK_OUT/shell/plugins/dock/Answers.js + Bangs.js from the repo
# companions at v2/dock-search/. No other live patch touches AppGrid.qml,
# Dock.qml's AppGrid block, PluginShellApi.qml, or the menu.* i18n keys;
# patches 58/83/120/123 touch shell.qml in disjoint regions (deferral,
# fallback bar, effectiveBarConfig), none near publicBarWidgetSnapshot
# or createScopedPluginShell's api block. Hunks are applied bottom to
# top per file where order matters, so no replacement disturbs a later
# anchor. Edits are written atomically (temp file in the same directory
# + rename, mode preserved; new files created with their final mode),
# like patch 112 does for install.sh and patch 118 does for its files.
# On a tree that already matches the post-patch lines it is a no-op. A
# present file whose anchors drifted dies loud, so a real upstream drift
# fails instead of shipping half-patched.
#
# Standalone: bash v2/patches/175-instant-answers-bangs.sh [FORK_OUT]
#   FORK_OUT may also come from the environment. HEXCIRI_REPO_ROOT,
#   INSTALLER_DIR, FORK_LOG and _patch_log are honored from the
#   environment when set (the installer and apply.sh export them);
#   defaults below match a checkout layout. Idempotent: re-running on
#   an already-patched tree prints "already present, skipping" and
#   changes nothing.
#
# Sim: instant-answers-work/sim/sim175.py builds a minimal FORK_OUT from
# the pinned upstream files (with the fork rename map applied), runs
# patches 51 and 52 for real (MANIFEST order), pre-seeds patches 01 and
# 123's output where this patch touches it (the two region comment lines
# patch 01 leaves behind; pin Dock.qml and shell.qml, since patch 123's
# edits there are disjoint from this patch's anchors), then runs this
# patch twice (apply + no-op re-run), and checks the changed lines match
# the menu repo's copies and the PR's post-commit lines, the JS files
# pass node --check, the Answers/Bangs node tests pass against the
# installed copies, and a drifted tree dies nonzero. No QML toolchain
# on the VM, so byte-identity with the intended post-patch lines is the
# check (same as patches 115/116/117/118/120).

set -euo pipefail
FORK_OUT="${1:-${FORK_OUT:-}}"
[ -n "$FORK_OUT" ] || { printf 'ERROR: %s\n' "175-instant-answers-bangs.sh: FORK_OUT is required (pass it as \$1 or set FORK_OUT)" >&2; exit 1; }
HEXCIRI_PATH="${HEXCIRI_PATH:-/usr/share/hexciri}"
_PATCHES_DIR="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" && pwd)"
HEXCIRI_REPO_ROOT="${HEXCIRI_REPO_ROOT:-$(cd "$_PATCHES_DIR/../.." && pwd)}"
INSTALLER_DIR="${INSTALLER_DIR:-$(cd "$_PATCHES_DIR/.." && pwd)}"
FORK_LOG="${FORK_LOG:-/tmp/hexciri-install-fork.log}"
_patch_log="${_patch_log:-/dev/stdout}"
INSTALL_DETAIL_LOG="${INSTALL_DETAIL_LOG:-/tmp/hexciri-install.log}"
step() { printf '\n==> %s\n' "$1"; }
info() {
  if [ "${IS_RERUN:-0}" = "1" ]; then
    case "$1" in
      Kept*|*already\ present*|*already\ correct*|*already\ current*|Theme\ already\ applied:*|*already\ enabled*)
        printf '[hexciri] %s\n' "$1" >> "$INSTALL_DETAIL_LOG" 2>/dev/null || true
        return 0
        ;;
    esac
  fi
  printf '[hexciri] %s\n' "$1"
}
warn() { printf 'WARN: %s\n' "$1"; }
die() { printf 'ERROR: %s\n' "175-instant-answers-bangs.sh: $1" >&2; exit 1; }
CHANGED=0

# --- Companion engine files (repo v2/dock-search/ -> FORK_OUT dock dir) ---
# Byte-identical twins of Deoxizn/nyxiri-menu Answers.js + Bangs.js (the
# sim checks); the patch refuses to clobber a differing installed copy.
step "Installing dock Answers.js + Bangs.js (twins of the nyxiri-menu copies)"
for _js in Answers.js Bangs.js; do
  _src="$HEXCIRI_REPO_ROOT/v2/dock-search/$_js"
  _dst="$FORK_OUT/shell/plugins/dock/$_js"
  [ -f "$_src" ] || die "v2/dock-search/$_js not in the installer tree ($HEXCIRI_REPO_ROOT), dock engine cannot be installed"
  if [ -f "$_dst" ]; then
    if cmp -s "$_src" "$_dst"; then
      printf '%s: already present, skipping\n' "shell/plugins/dock/$_js" >>"$_patch_log"
      continue
    fi
    die "shell/plugins/dock/$_js already exists with different content, refusing to clobber it"
  fi
  mkdir -p "$(dirname "$_dst")"
  cp -a "$_src" "$_dst" || die "could not install shell/plugins/dock/$_js"
  chmod 644 "$_dst"
  CHANGED=$((CHANGED + 1))
  printf 'patched: created shell/plugins/dock/%s\n' "$_js" >>"$_patch_log"
done

# --- AppGrid.qml + Dock.qml: answers + bangs in the dock app menu ---
step "Wiring instant answers + bang searches into the dock app menu"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 175 AppGrid/Dock edit failed"; }
import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []

# The answers + bangs block for AppGrid.qml, adapted from the menu's
# (Deoxizn/nyxiri-menu Menu.qml): no dmenu mode, no deleteConfirmOpen
# (the grid has uninstallEntry instead), no manifest property (own id is
# the literal hexciri.dock), copyAnswer/openBang close the grid with
# root.close(), and the card uses the grid's Commons.Color.menu tokens
# and Style.font.menuFamily.
ANSWERS_BLOCK = r"""  // Bang searches ("!g query", "!b", "!ddg", "!yt", "!arch", plus the
  // user's own in ~/.config/hexciri/search-bangs.json). A bang is a
  // command, not a question, so it is checked before the instant answers
  // and Enter runs it instead of the selected app.
  property var userBangs: ({})
  readonly property var bang: root.opened
    ? Bangs.bang(root.filterText, root.userBangs) : null

  function openBang() {
    var b = root.bang
    if (!b) return
    Util.execArgv(["hexciri-launch-browser", b.url])
    root.close()
  }

  // Instant answer for the search line ("8 + 3", "5 mi in km", "#ff8800").
  // Port of upstream Omarchy PR #21333 (branch
  // ninjaman0722:menu-instant-answers). Shown in its own card above the
  // grid; the cells below filter exactly as before. Tab or Ctrl+Enter
  // copies it, Enter still launches the selected app.
  readonly property var answer: (root.opened && !root.uninstallEntry && !root.bang)
    ? (Answers.answer(root.filterText, root.answerNow(root.answerTick), root.zoneOffsets)
       || Answers.fromProviders(root.answerProviders, root.filterText, root.answerProviderFailed))
    : null

  // A question still being typed ("days until chr", "8 + 3 *"). The card
  // shows from here on, so the answer doesn't pop in out of nowhere.
  readonly property var answerPending: (root.opened && !root.uninstallEntry && !root.answer && !root.bang)
    ? (Answers.pending(root.filterText)
       || Answers.pendingFromProviders(root.answerProviders, root.filterText, root.answerProviderFailed))
    : null

  // Answer providers: enabled plugins whose manifest has an "answers" entry
  // point, a QML object with answer(query) and optionally pending(query).
  // Asked in plugin-id order after the built-in answers, on every
  // keystroke, so they must be quick and synchronous. Each is created
  // without a parent and without shell objects: it gets the query and
  // nothing else. A clock answer ("time in tokyo") or a day count keeps
  // up with the clock while it's on screen: one tick on each minute.
  property int answerTick: 0
  function answerNow(_tick) { return new Date() }

  Timer {
    // repeat, so the timer never clears its own running binding
    running: root.opened && !!root.answer && ["time", "date", "days"].indexOf(root.answer.kind) !== -1
    repeat: true
    interval: 60000
    onRunningChanged: if (running) interval = 60000 - Date.now() % 60000
    onTriggered: {
      root.answerTick++
      interval = 60000 - Date.now() % 60000
    }
  }

  property var answerProviders: []
  property var answerProviderWarned: ({})

  function answerProviderFailed(provider, error) {
    if (root.answerProviderWarned[provider.id]) return
    root.answerProviderWarned[provider.id] = true
    console.warn("Dock: answer provider " + provider.id + " failed: " + error)
  }

  property string answerProviderKey: ""

  // Checked on every open, and reloaded only when the list changed: a
  // plugin enabled or disabled since. The shell hands every menu and the
  // dock the same { id, url } list (shell.answerProviderEntries).
  function loadAnswerProviders() {
    var entries = root.shell && typeof root.shell.answerProviderEntries === "function"
      ? root.shell.answerProviderEntries() : []
    entries = entries.filter(function(e) { return e.id !== "hexciri.dock" })
    var key = JSON.stringify(entries)
    if (key === root.answerProviderKey) return
    root.answerProviderKey = key

    for (var i = 0; i < root.answerProviders.length; i++) root.answerProviders[i].object.destroy()
    var loaded = []
    for (var j = 0; j < entries.length; j++) {
      var component = Qt.createComponent(entries[j].url)
      var object = component.status === Component.Ready ? component.createObject(null) : null
      if (!object || typeof object.answer !== "function") {
        console.warn("Dock: answer provider " + entries[j].id + " did not load: " + (component.errorString() || "no answer(query) function"))
        if (object) object.destroy()
        continue
      }
      loaded.push({ id: entries[j].id, object: object })
    }
    root.answerProviderWarned = ({})
    root.answerProviders = loaded
  }

  Component.onDestruction: {
    for (var i = 0; i < root.answerProviders.length; i++) root.answerProviders[i].object.destroy()
  }

  // What the card shows: the live answer, or, while the question is
  // mid-edit, the last one dimmed ("8 + 3" -> "8 + 3 *" keeps 11 in grey
  // instead of blinking away). Cleared once the text stops being a question.
  property var shownAnswer: null
  readonly property bool answerStale: !root.answer && !!root.shownAnswer
  readonly property bool answerCardVisible: !!root.answer || !!root.answerPending || !!root.bang

  // The pending hint each kind of answer belongs to: a dimmed "11" shouldn't
  // linger once the text has turned into a color or a time question.
  function answerHint(a) {
    if (!a) return ""
    if (a.kind === "number") return a.unit ? "unit" : "number"
    if (a.kind === "plugin") return "plugin"
    return ({ days: "date", date: "date", time: "place", color: "color" })[a.kind] || ""
  }

  function syncShownAnswer() {
    if (root.answer) root.shownAnswer = root.answer
    else if (!root.answerPending) root.shownAnswer = null
    else if (root.answerPending.hint !== root.answerHint(root.shownAnswer)) root.shownAnswer = null // a new kind of question, or a fresh "convert …"
  }
  // Deferred: both bindings follow filterText, and in whichever order they
  // update, the check must see the pair settled or it drops the stale answer.
  onAnswerChanged: Qt.callLater(root.syncShownAnswer)
  onAnswerPendingChanged: Qt.callLater(root.syncShownAnswer)

  // Current UTC offsets for the zones Answers.js knows, read from the
  // system's tzdata (so daylight saving is always right) when the grid
  // opens, at most every ten minutes. One bash process, no forks:
  // printf's %(...)T honours a per-command TZ. Prints "<id> <+hhmm> <ABBR>".
  property var zoneOffsets: ({})
  property real zoneOffsetsAt: 0

  function refreshZoneOffsets() {
    if (zoneProc.running || Date.now() - root.zoneOffsetsAt < 600000) return
    zoneProc.collected = ""
    zoneProc.command = ["bash", "-c",
      'printf "local %(%z %Z)T\\n" -1; for z in "$@"; do [[ -f /usr/share/zoneinfo/$z ]] && TZ=$z printf "%s %(%z %Z)T\\n" "$z" -1; done',
      "bash"].concat(Answers.zoneIds())
    zoneProc.running = true
  }

  function parseZoneOffsets(raw) {
    var out = ({})
    var lines = String(raw || "").split("\n")
    for (var i = 0; i < lines.length; i++) {
      var m = /^(\S+) ([+-])(\d\d)(\d\d) (\S{1,8})$/.exec(lines[i])
      if (!m) continue
      out[m[1]] = { offset: (m[2] === "-" ? -1 : 1) * (Number(m[3]) * 60 + Number(m[4])), abbr: m[5] }
    }
    return out
  }

  function answerDays(n) {
    // Plural rules take the count, not its sign: -1 is "-1 day".
    return Commons.I18n.tn("menu.answer.days", Math.abs(n)).arg(Commons.I18n.formatNumber(n))
  }

  function answerTime(a) {
    return new Date(2000, 0, 1, a.wall.h, a.wall.mi).toLocaleTimeString(Qt.locale(Commons.I18n.formatLocale), Locale.ShortFormat)
  }

  // "15 hours", "9 hours 30 min": how far apart two clocks are.
  function answerGap(minutes) {
    var n = Math.abs(minutes), h = Math.floor(n / 60), mi = n % 60
    var hours = Commons.I18n.tn("menu.answer.hours", h).arg(Commons.I18n.formatNumber(h))
    var mins = Commons.I18n.t("menu.answer.minutes").arg(Commons.I18n.formatNumber(mi))
    if (h === 0) return mins
    return mi === 0 ? hours : Commons.I18n.t("menu.answer.hoursAndMinutes").arg(hours).arg(mins)
  }

  // The placeholder while a question is being typed, by what it looks like so far.
  function answerHintText(hint) {
    if (hint === "number") return Commons.I18n.t("menu.answer.hint.number")
    if (hint === "unit") return Commons.I18n.t("menu.answer.hint.unit")
    if (hint === "place") return Commons.I18n.t("menu.answer.hint.place")
    if (hint === "date") return Commons.I18n.t("menu.answer.hint.date")
    if (hint === "color") return Commons.I18n.t("menu.answer.hint.color")
    return Commons.I18n.t("menu.answer.hint.any")
  }

  function answerCopy(a) {
    return a && a.kind === "time" ? root.answerTime(a) : (a ? a.copy : "")
  }

  function answerText(a) {
    if (!a) return ""
    if (a.kind === "bang") return a.text
    if (a.kind === "time") return root.answerTime(a)
    if (a.kind === "days") return a.value === 0 && a.fromToday ? Commons.I18n.t("menu.answer.today") : root.answerDays(a.value)
    if (a.kind === "date") return root.answerDate(a.date)
    if (a.kind === "color" || a.kind === "plugin") return a.text
    return Commons.I18n.formatNumber(a.value) + (a.unit ? (a.unitSpace === "" ? "" : " ") + a.unit : "")
  }

  function answerDetail(a) {
    if (!a) return ""
    if (a.kind === "bang") return a.detail
    if (a.kind === "time" && a.clock) {
      // "what time is it": the full date and the zone.
      return Commons.I18n.t("menu.answer.dateAndSpan")
        .arg(new Date(a.wall.y, a.wall.mo, a.wall.d, 12).toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), Locale.LongFormat))
        .arg(a.abbr)
    }
    if (a.kind === "time") {
      // "Wednesday · Tokyo (JST) · 15 hours ahead"
      var parts = []
      var day = new Date(a.wall.y, a.wall.mo, a.wall.d, 12).toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), "dddd")
      if (a.dayShift === 1) day = Commons.I18n.t("menu.answer.nextDay").arg(day)
      else if (a.dayShift === -1) day = Commons.I18n.t("menu.answer.previousDay").arg(day)
      parts.push(day)
      parts.push(a.local ? Commons.I18n.t("menu.answer.yourTime").arg(a.abbr) : (a.zone === a.abbr ? a.zone : Commons.I18n.t("menu.answer.zoneWithAbbr").arg(a.zone).arg(a.abbr)))
      if (a.ahead === 0) parts.push(Commons.I18n.t("menu.answer.sameTime"))
      else {
        var gap = root.answerGap(a.ahead)
        if (a.fromLocal) parts.push(a.ahead > 0 ? Commons.I18n.t("menu.answer.aheadOfYou").arg(gap) : Commons.I18n.t("menu.answer.behindYou").arg(gap))
        else parts.push((a.ahead > 0 ? Commons.I18n.t("menu.answer.ahead") : Commons.I18n.t("menu.answer.behind")).arg(gap).arg(a.fromZone))
      }
      return parts.join("  ·  ")
    }
    if (a.kind === "days") {
      // The date it lands on, plus weeks and days once the count gets long enough to be hard to picture.
      var n = Math.abs(a.value)
      var weeks = Math.floor(n / 7), rest = n % 7
      if (n < 14) return root.answerDate(a.date)
      var span = Commons.I18n.tn("menu.answer.weeks", weeks).arg(Commons.I18n.formatNumber(weeks))
      if (rest > 0) span = Commons.I18n.t("menu.answer.weeksAndDays").arg(span).arg(root.answerDays(rest))
      return Commons.I18n.t("menu.answer.dateAndSpan").arg(root.answerDate(a.date)).arg(span)
    }
    if (a.kind === "date") {
      if (a.offset === 0) return Commons.I18n.t("menu.answer.today")
      return a.offset > 0
        ? Commons.I18n.t("menu.answer.inDays").arg(root.answerDays(a.offset))
        : Commons.I18n.t("menu.answer.daysAgo").arg(root.answerDays(-a.offset))
    }
    return a.detail || ""
  }

  function answerDate(date) {
    return date.toLocaleDateString(Qt.locale(Commons.I18n.formatLocale), Locale.LongFormat)
  }

  function copyAnswer() {
    var a = root.answer
    if (!a) return
    var text = root.answerCopy(a)
    Util.execArgv(["wl-copy", "--", text])
    Util.execArgv(["hexciri-notification-send", "-g", "\u{F018F}", "-t", "2000", Commons.I18n.t("menu.answer.copied"), text])
    root.close()
  }
"""

# The answer card for AppGrid.qml, a sibling of the grid card like the
# menu's: floats just above the grid (below it when the grid sits too
# close to the top), follows every keystroke, no animation.
ANSWER_CARD = r"""    // The instant answer floats in its own card just above the grid (below
    // it when the grid sits too close to the top), so the search line and
    // cells never move while it comes and goes. It appears without animation:
    // it follows every keystroke. A bang search shows here too, with Enter
    // to run it instead of Tab to copy.
    BorderSurface {
      id: answerCard
      z: 1 // above the grid card if the two ever overlap (no room above or below)
      readonly property int gap: Style.spacing.md
      readonly property bool fitsAbove: card.y - height - gap >= Style.gapsOut
      visible: root.answerCardVisible
      readonly property var shown: root.answer || root.shownAnswer || root.bang
      // As wide as the grid, growing for a long answer (a date, a color) rather than cutting it off.
      readonly property real neededWidth: contentLeftInset + contentRightInset
        + (swatch.visible ? swatch.width + answerRow.spacing : 0)
        + Math.max(answerValue.implicitWidth, answerDetailText.implicitWidth)
        + answerRow.spacing + copyHint.implicitWidth
      width: Math.min(Math.max(card.width, Math.ceil(neededWidth)), panel.width - root.screenMargin * 2)
      height: answerRow.implicitHeight + contentTopInset + contentBottomInset
      anchors.horizontalCenter: card.horizontalCenter
      // Never past the bottom edge either; a grid tall enough to leave no room
      // above or below is rare, and overlapping its last rows beats going off screen.
      y: fitsAbove ? card.y - height - gap : Math.min(card.y + card.height + gap, panel.height - height - Style.gapsOut)
      radius: Style.cornerRadius
      color: Commons.Color.menu.background
      borderSpec: Border.surfaceSpec("menu", "border", Commons.Color.menu.border, root.borderWidth)
      padding: root.contentMargin

      MouseArea {
        anchors.fill: parent
        cursorShape: root.answer || root.bang ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: { if (root.bang) root.openBang(); else root.copyAnswer() }
      }

      Row {
        id: answerRow
        x: answerCard.contentLeftInset
        y: answerCard.contentTopInset
        width: answerCard.width - answerCard.contentLeftInset - answerCard.contentRightInset
        spacing: Style.spacing.md

        Rectangle {
          id: swatch
          visible: !!(answerCard.shown && answerCard.shown.swatch)
          width: visible ? answerColumn.implicitHeight : 0
          height: answerColumn.implicitHeight
          radius: Style.cornerRadius
          color: (answerCard.shown && answerCard.shown.swatch) || "transparent"
          opacity: root.answerStale ? 0.4 : 1
          border.width: Style.spacing.hairline
          border.color: Util.alpha(Commons.Color.menu.text, 0.25)
        }

        Column {
          id: answerColumn
          width: answerRow.width - (swatch.visible ? swatch.width + answerRow.spacing : 0) - copyHint.implicitWidth - answerRow.spacing
          spacing: Style.spacing.xs

          Text {
            id: answerDetailText
            textFormat: Text.PlainText
            width: parent.width
            text: answerCard.shown
              ? root.answerDetail(answerCard.shown)
              : ((root.answerPending && root.answerPending.text) || root.answerHintText(root.answerPending && root.answerPending.hint))
            visible: text !== ""
            color: Commons.Color.menu.text
            opacity: 0.58
            font.family: Style.font.menuFamily
            font.pixelSize: Style.font.body
            elide: Text.ElideRight
          }

          Text {
            id: answerValue
            textFormat: Text.PlainText
            width: parent.width
            text: answerCard.shown ? root.answerText(answerCard.shown) : "…"
            opacity: answerCard.shown && !root.answerStale ? 1 : 0.4
            color: Commons.Color.menu.text
            font.family: Style.font.menuFamily
            font.pixelSize: Math.round(Style.font.heading * 1.25)
            font.bold: true
            elide: Text.ElideRight
          }
        }

        Text {
          id: copyHint
          textFormat: Text.PlainText
          anchors.verticalCenter: answerColumn.verticalCenter
          text: root.bang ? Commons.I18n.t("menu.answer.bangHint") : Commons.I18n.t("menu.answer.copyHint")
          color: Commons.Color.menu.text
          // Only a live answer (or a bang) can be acted on.
          opacity: root.answer || root.bang ? 0.4 : 0
          font.family: Style.font.menuFamily
          font.pixelSize: Style.font.caption
        }
      }
    }

"""

# The zone-offset process + user-bangs file watcher for AppGrid.qml.
PROCESSES = r"""
  Process {
    id: zoneProc
    property string collected: ""
    stdout: SplitParser {
      onRead: function(data) { zoneProc.collected += data + "\n" }
    }
    onExited: {
      var parsed = root.parseZoneOffsets(zoneProc.collected)
      if (parsed.local) {
        root.zoneOffsets = parsed
        root.zoneOffsetsAt = Date.now()
      }
    }
  }

  // User bang searches: ~/.config/hexciri/search-bangs.json, watched so
  // edits apply without restarting the shell. A missing file just means
  // the built-ins only; a broken one is skipped by Bangs.parseUserBangs,
  // never fatal.
  FileView {
    id: bangsFile
    path: Quickshell.env("HOME") + "/.config/hexciri/search-bangs.json"
    watchChanges: true
    printErrors: false
    onLoaded: root.userBangs = Bangs.parseUserBangs(text())
    onLoadFailed: root.userBangs = ({})
    onFileChanged: reload()
  }
"""


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


# (file, old, new, label). old must occur exactly once; new already
# present means this edit is done (idempotent re-run).
REPLACEMENTS = [
    # AppGrid.qml: Io for FileView/Process, plus the engine imports.
    ("shell/plugins/dock/AppGrid.qml",
     "import QtQuick\n"
     "import Quickshell\n"
     "import Quickshell.Wayland\n"
     "import qs.Commons\n"
     "import qs.Commons as Commons\n"
     "import qs.Ui\n",
     "import QtQuick\n"
     "import Quickshell\n"
     "import Quickshell.Io\n"
     "import Quickshell.Wayland\n"
     "import qs.Commons\n"
     "import qs.Commons as Commons\n"
     "import qs.Ui\n"
     "import \"Answers.js\" as Answers\n"
     "import \"Bangs.js\" as Bangs\n",
     "AppGrid imports (Io + Answers/Bangs)"),
    # AppGrid.qml: the shell object, fed by Dock.qml.
    ("shell/plugins/dock/AppGrid.qml",
     "  property var appLibrary: null\n"
     "  property var dock: null\n",
     "  property var appLibrary: null\n"
     "  property var dock: null\n"
     "  property var shell: null\n",
     "AppGrid shell property"),
    # AppGrid.qml: the answers + bangs block, after the filter state.
    ("shell/plugins/dock/AppGrid.qml",
     "  property string filterText: \"\"\n"
     "  property int selectedIndex: 0\n"
     "  property var apps: []\n",
     "  property string filterText: \"\"\n"
     "  property int selectedIndex: 0\n"
     "  property var apps: []\n"
     "\n"
     + ANSWERS_BLOCK,
     "AppGrid answers + bangs block"),
    # AppGrid.qml: refresh offsets/providers/bangs on open.
    ("shell/plugins/dock/AppGrid.qml",
     "  function open() {\n"
     "    root.selectedIndex = 0\n",
     "  function open() {\n"
     "    root.selectedIndex = 0\n"
     "    root.refreshZoneOffsets()\n"
     "    root.loadAnswerProviders()\n"
     "    bangsFile.reload()\n",
     "AppGrid open() refresh"),
    # AppGrid.qml: zone process + bangs watcher, after the Connections block.
    ("shell/plugins/dock/AppGrid.qml",
     "    function onRemovalNeedsTerminal() {\n"
     "      if (root.opened) root.close()\n"
     "    }\n"
     "  }\n",
     "    function onRemovalNeedsTerminal() {\n"
     "      if (root.opened) root.close()\n"
     "    }\n"
     "  }\n"
     + PROCESSES,
     "AppGrid zoneProc + bangsFile"),
    # AppGrid.qml: Tab / Ctrl+Enter copy, Enter/Tab runs a bang, before Return.
    ("shell/plugins/dock/AppGrid.qml",
     "          } else if (event.key === Qt.Key_Down) {\n"
     "            root.select(root.columns)\n"
     "          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {\n"
     "            root.launch(root.selectedIndex)\n",
     "          } else if (event.key === Qt.Key_Down) {\n"
     "            root.select(root.columns)\n"
     "          } else if (root.bang && (event.key === Qt.Key_Tab || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {\n"
     "            root.openBang()\n"
     "          } else if (root.answer && (event.key === Qt.Key_Tab\n"
     "              || ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ControlModifier)))) {\n"
     "            root.copyAnswer()\n"
     "          } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {\n"
     "            root.launch(root.selectedIndex)\n",
     "AppGrid Tab/Ctrl+Enter + bang keys"),
    # AppGrid.qml: the answer card, above the grid card.
    ("shell/plugins/dock/AppGrid.qml",
     "    MouseArea {\n"
     "      anchors.fill: parent\n"
     "      acceptedButtons: Qt.LeftButton | Qt.RightButton\n"
     "      onClicked: {\n"
     "        if (root.menuEntry) root.menuEntry = null\n"
     "        else root.close()\n"
     "      }\n"
     "    }\n"
     "\n"
     "    BorderSurface {\n"
     "      id: card\n",
     "    MouseArea {\n"
     "      anchors.fill: parent\n"
     "      acceptedButtons: Qt.LeftButton | Qt.RightButton\n"
     "      onClicked: {\n"
     "        if (root.menuEntry) root.menuEntry = null\n"
     "        else root.close()\n"
     "      }\n"
     "    }\n"
     "\n"
     + ANSWER_CARD +
     "    BorderSurface {\n"
     "      id: card\n",
     "AppGrid answer card"),
    # AppGrid.qml: no-apps text hides while the answer card shows.
    ("shell/plugins/dock/AppGrid.qml",
     "            visible: root.apps.length === 0\n",
     "            visible: root.apps.length === 0 && !root.answerCardVisible\n",
     "AppGrid empty state hides under the answer card"),
    # Dock.qml: feed the shell object through to the grid.
    ("shell/plugins/dock/Dock.qml",
     "  AppGrid {\n"
     "    id: appGrid\n"
     "    appLibrary: root.appLibrary\n"
     "    dock: root\n"
     "  }\n",
     "  AppGrid {\n"
     "    id: appGrid\n"
     "    appLibrary: root.appLibrary\n"
     "    dock: root\n"
     "    shell: root.shell\n"
     "  }\n",
     "Dock.qml passes shell to AppGrid"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        if s.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (rel, s.count(new), label))
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("dock AppGrid/Dock patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- shell.qml + PluginShellApi.qml: the answer-provider plumbing ---
step "Adding the answer-provider entry point to the shell"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 175 shell edit failed"; }
import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


# The provider list, verbatim from upstream PR #21333's shell.qml.
ANSWER_PROVIDER_ENTRIES = r"""  // The menu's and dock's answer providers: enabled plugins with an
  // "answers" entry point, as detached { id, url } pairs in id order.
  // Menu plugins, clones included, and the dock read this instead of
  // the registry (nyxiri-menu README, "Instant answers").
  function answerProviderEntries() {
    var plugins = shell.pluginRegistry.installedPlugins || ({})
    var ids = Object.keys(plugins).sort()
    var out = []
    for (var i = 0; i < ids.length; i++) {
      var manifest = plugins[ids[i]]
      if (!manifest || !manifest.entryPoints || !manifest.entryPoints.answers) continue
      if (!shell.pluginRegistry.isEnabled(ids[i])) continue
      var url = shell.pluginRegistry.entryPointUrl(manifest, "answers")
      if (url) out.push({ id: String(ids[i]), url: String(url) })
    }
    return out
  }

"""

REPLACEMENTS = [
    # shell.qml: the provider list, after publicBarWidgetSnapshot.
    ("shell/shell.qml",
     "    return snapshot\n"
     "  }\n"
     "\n"
     "  function manifestHasKind(manifest, kind) {\n",
     "    return snapshot\n"
     "  }\n"
     "\n"
     + ANSWER_PROVIDER_ENTRIES +
     "  function manifestHasKind(manifest, kind) {\n",
     "shell.qml answerProviderEntries()"),
    # shell.qml: hand the list to menu plugins and to the dock. The dock
    # manifest is kind "service", so the gate names its id outright.
    ("shell/shell.qml",
     "      appLibrary: shell.manifestHasKind(manifest, \"menu\")\n"
     "        ? shell.pluginAppLibraryFor(cacheKey, key) : null,\n",
     "      appLibrary: shell.manifestHasKind(manifest, \"menu\")\n"
     "        ? shell.pluginAppLibraryFor(cacheKey, key) : null,\n"
     "      _answerProviderEntries: shell.manifestHasKind(manifest, \"menu\") || key === \"hexciri.dock\"\n"
     "        ? function() { return shell.answerProviderEntries() } : null,\n",
     "shell.qml _answerProviderEntries gate (menu + dock)"),
    # PluginShellApi.qml: the backing property.
    ("shell/services/PluginShellApi.qml",
     "  property var _mutateBarConfig: null\n",
     "  property var _mutateBarConfig: null\n"
     "  property var _answerProviderEntries: null\n",
     "PluginShellApi _answerProviderEntries property"),
    # PluginShellApi.qml: the accessor, before serviceFor.
    ("shell/services/PluginShellApi.qml",
     "  function serviceFor(id) {\n",
     "  // Menu and dock plugins only: the enabled answer providers as { id, url } pairs.\n"
     "  function answerProviderEntries() {\n"
     "    return _answerProviderEntries ? _answerProviderEntries() : []\n"
     "  }\n"
     "\n"
     "  function serviceFor(id) {\n",
     "PluginShellApi answerProviderEntries()"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        if s.count(new) != 1:
            _die("%s: new block occurs %d times, want exactly 1 (%s)" % (rel, s.count(new), label))
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("shell answer-provider patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- default/i18n/en/shell.json: menu.answer.* keys ---
# JSON edit, not a text anchor: the file is alphabetical and later patches
# keep adding keys around it. The PR's keys, plus menu.answer.bangHint
# ("Enter to search") for the bang card, which the PR has no equivalent for.
step "Adding menu.answer.* strings to the English catalog"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 175 shell.json edit failed"; }
import json
import os
import stat
import sys
import tempfile

fork = sys.argv[1]
target = fork + "/default/i18n/en/shell.json"

ANSWER_KEYS = {
    "menu.answer.days": {"one": "%1 day", "other": "%1 days"},
    "menu.answer.weeks": {"one": "%1 week", "other": "%1 weeks"},
    "menu.answer.hours": {"one": "%1 hour", "other": "%1 hours"},
    "menu.answer.minutes": "%1 min",
    "menu.answer.hoursAndMinutes": "%1 %2",
    "menu.answer.weeksAndDays": "%1, %2",
    "menu.answer.dateAndSpan": "%1  ·  %2",
    "menu.answer.inDays": "in %1",
    "menu.answer.daysAgo": "%1 ago",
    "menu.answer.today": "Today",
    "menu.answer.nextDay": "%1 (next day)",
    "menu.answer.previousDay": "%1 (day before)",
    "menu.answer.zoneWithAbbr": "%1 (%2)",
    "menu.answer.yourTime": "Your time (%1)",
    "menu.answer.sameTime": "Same time",
    "menu.answer.ahead": "%1 ahead of %2",
    "menu.answer.behind": "%1 behind %2",
    "menu.answer.aheadOfYou": "%1 ahead of you",
    "menu.answer.behindYou": "%1 behind you",
    "menu.answer.hint.any": "Math, units, dates, time zones…",
    "menu.answer.hint.number": "Keep typing the calculation…",
    "menu.answer.hint.unit": "Convert to… (km, lb, °C, cups)",
    "menu.answer.hint.place": "A city, country or time zone…",
    "menu.answer.hint.date": "A date, weekday or holiday…",
    "menu.answer.hint.color": "A hex color like #ff8800…",
    "menu.answer.copyHint": "Tab to copy",
    "menu.answer.bangHint": "Enter to search",
    "menu.answer.copied": "Copied",
}


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


try:
    with open(target, encoding="utf-8") as f:
        raw = f.read()
    cfg = json.loads(raw)
except FileNotFoundError:
    _die("%s not found in fork output" % target)
except ValueError as e:
    _die("%s does not parse: %s" % (target, e))

if all(k in cfg for k in ANSWER_KEYS):
    print("shell.json menu.answer.* already present, skipping")
    sys.exit(0)
if any(k in cfg for k in ANSWER_KEYS):
    _die("shell.json has some but not all menu.answer.* keys, live file drifted")

# Insert before "menu.inputPrompt" to keep the file alphabetical.
new_cfg = {}
inserted = False
for k, v in cfg.items():
    if k == "menu.inputPrompt" and not inserted:
        for ak, av in ANSWER_KEYS.items():
            new_cfg[ak] = av
        inserted = True
    new_cfg[k] = v
if not inserted:
    _die('shell.json has no "menu.inputPrompt" anchor, live file drifted')
for ak, av in ANSWER_KEYS.items():
    new_cfg.setdefault(ak, av)

text = json.dumps(new_cfg, indent=2, ensure_ascii=False) + "\n"
_atomic_write(target, text)
with open(target, encoding="utf-8") as f:
    after = json.load(f)
for k, v in ANSWER_KEYS.items():
    if after.get(k) != v:
        _die("shell.json key %s is not correct after edit" % k)
print("patched: shell.json menu.answer.* keys (%d)" % len(ANSWER_KEYS))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# --- Region binds: correct patch 01's stale Super+Shift+S comments ---
# Patch 01 reclaimed the chord from Google Maps / Amap with a comment
# saying it is web search; web search moved to !bangs, so the chord is
# free now. Patch 01 itself is untouched: its replacement strings are
# already live on installed machines, and editing them would make its
# re-run die on the missing anchor.
step "Correcting the stale Super+Shift+S comments in the region binds"
_PY_OUT="$(mktemp)"
python3 - "$FORK_OUT" >"$_PY_OUT" 2>&1 <<'PY' || { cat "$_PY_OUT" >&2; rm -f "$_PY_OUT"; die "patch 175 region comment edit failed"; }
import os
import stat
import sys
import tempfile

root = sys.argv[1]
changed = []


def _die(msg):
    print("ERROR: " + msg, file=sys.stderr)
    sys.exit(1)


def _atomic_write(path, text):
    d = os.path.dirname(path)
    mode = stat.S_IMODE(os.stat(path).st_mode)
    fd, tmp = tempfile.mkstemp(dir=d, prefix=".answers-bangs.175.", suffix=".tmp")
    try:
        with os.fdopen(fd, "w", encoding="utf-8") as f:
            f.write(text)
        os.chmod(tmp, mode)
        os.replace(tmp, path)
    except BaseException:
        try:
            os.unlink(tmp)
        except OSError:
            pass
        raise


REPLACEMENTS = [
    ("default/hypr/bindings/regions/global.lua",
     "-- Hexciri: Super+Shift+S is web search in v1 (hexciri-web-search), not Google Maps.",
     "-- Hexciri: Super+Shift+S is unbound now (web search is !bangs in the menu and dock search), not Google Maps.",
     "global.lua Super+Shift+S comment"),
    ("default/hypr/bindings/regions/cn.lua",
     "-- Hexciri: Super+Shift+S is web search in v1 (hexciri-web-search), not Amap.",
     "-- Hexciri: Super+Shift+S is unbound now (web search is !bangs in the menu and dock search), not Amap.",
     "cn.lua Super+Shift+S comment"),
]

for rel, old, new, label in REPLACEMENTS:
    fp = root + "/" + rel
    try:
        with open(fp) as f:
            s = f.read()
    except FileNotFoundError:
        _die("%s not in fork output, cannot apply (%s)" % (rel, label))
    if new in s:
        print("%s: already present, skipping" % label)
        continue
    if s.count(old) != 1:
        _die("%s: anchor occurs %d times, want exactly 1 (%s)" % (rel, s.count(old), label))
    s = s.replace(old, new, 1)
    _atomic_write(fp, s)
    changed.append(label)

for label in changed:
    print("patched: %s" % label)
print("region comment patch: %d file edits applied" % len(changed))
PY
cat "$_PY_OUT" >>"$_patch_log"
_PY_EDITS=$(grep -c '^patched: ' "$_PY_OUT" || true)
CHANGED=$((CHANGED + _PY_EDITS))
rm -f "$_PY_OUT"

# Syntax-check the installed engine files. They are JS, not bash, so
# bash -n would fail on them by construction and is deliberately not
# used here (patch 15's pattern).
if command -v node >/dev/null 2>&1; then
  node --check "$FORK_OUT/shell/plugins/dock/Answers.js" || die "node --check failed on installed dock Answers.js"
  node --check "$FORK_OUT/shell/plugins/dock/Bangs.js" || die "node --check failed on installed dock Bangs.js"
else
  warn "node not found, skipping dock engine syntax check"
fi

printf 'instant answers + bangs patch: %d file edits applied\n' "$CHANGED" >>"$_patch_log"
info "  patch 175: instant answers + bang searches in the dock app menu, answer-provider plumbing in the shell, Super+Shift+S removed"

