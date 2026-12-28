import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui
import "components"
import "lib/Expose.js" as Expose
import "lib/Geometry.js" as Geo
import "lib/Theme.js" as Theme
import "lib/Prefs.js" as Prefs
import "lib/Shortcut.js" as Shortcut
import "lib/Labels.js" as Labels

// Radiant: hypr-radiant (https://github.com/nsumbadze/hypr-radiant) as an
// Omarchy shell overlay. Same layouts (Stage, Wall, Carousel, Ribbon), the
// same Stage arrangements (Spatial, Grouped, Deck, App Exposé), search,
// preferences (Ctrl+,) and keys, drawn from the same numbers as the
// compositor plugin's renderer.
//
// This file holds the state and the keyboard; components/Frame.qml draws
// one monitor.
//
// Payloads (omarchy-shell shell summon io.github.nsumbadze.radiant '<json>'):
//   {}                       open
//   {"workspace": N}         open previewing workspace N
//   {"app": true}            App Exposé for the focused window's app
//   {"preferences": true}    open with the preferences panel
//   {"shelf": "toggle"}      show / hide / toggle the workspace bar
//   {"scope": "all"}         every window on the monitor ("workspace": this one)
Item {
  id: root

  property var shell: null
  property var manifest: null
  readonly property string pluginId: (manifest && manifest.id) || "io.github.nsumbadze.radiant"

  // ------------------------------------------------------------- settings

  readonly property string configDir: Quickshell.env("XDG_CONFIG_HOME") ? Quickshell.env("XDG_CONFIG_HOME") + "/hypr-radiant" : Quickshell.env("HOME") + "/.config/hypr-radiant"
  property var prefs: Prefs.parsePrefs("")
  property var config: Prefs.parseConfig("")
  readonly property var eff: Prefs.effective(prefs, config)

  readonly property string layout: eff.layout
  readonly property string motion: eff.motion === "config" ? "config" : eff.motion
  // Off when animations are off in Hyprland (Omarchy's reduce motion).
  readonly property int d0: Style.reduceMotion ? 0 : config.animation_duration
  readonly property int dur: Theme.duration(motion, d0, layout)
  readonly property var ent: Theme.entrance(motion)
  readonly property var ch: Theme.chrome(eff.chrome, config.rounding, config.border_size, config.effects, desktopChrome)
  readonly property bool effects: ch.effects
  readonly property real expansion: Math.max(1, eff.fontScale)
  function fontPx(base) { return Math.max(1, Math.round(base * eff.fontScale)) }
  readonly property string font: config.font_family || "JetBrainsMono Nerd Font"
  readonly property bool vim: config.vim_keys === 1
  readonly property bool tabCycles: config.tab_cycles_windows === 1
  readonly property string labelKey: config.label_key
  // Every window card streams live, not only the selected or hovered one.
  readonly property bool liveAll: prefs.live_previews === "all"
  readonly property string shelfMode: eff.shelf
  readonly property bool spatialNav: eff.navigation === "spatial"
  property var desktopChrome: null

  // ---------------------------------------------------------------- palette

  property var themePalette: null
  readonly property var pal: themePalette || {
    background: Theme.rgba(Commons.Color.background) || Theme.rgba("#212325"),
    foreground: Theme.rgba(Commons.Color.foreground) || Theme.rgba("#d8dadd"),
    accent: Theme.rgba(Commons.Color.accent) || Theme.rgba("#7b858e")
  }
  readonly property var fgPal: pal.foreground
  readonly property var bgPal: pal.background
  readonly property var accentLitPal: Theme.tint(pal.accent, fgPal, 0.24)
  readonly property var selectedBorderPal: config.border_color !== "auto" && Theme.rgba(config.border_color) ? Theme.rgba(config.border_color) : pal.accent

  function q(c) { return Qt.rgba(c.r, c.g, c.b, c.a) }
  function surf(lift, alpha, tintAmount) {
    var s = Theme.surface(pal.background, lift, alpha === undefined ? 1 : alpha)
    return q(tintAmount ? Theme.tint(s, pal.accent, tintAmount) : s)
  }
  function accent(alpha) { return q(Theme.withAlpha(pal.accent, alpha === undefined ? 1 : alpha)) }
  function accentLit(alpha) { return q(Theme.withAlpha(accentLitPal, alpha === undefined ? 1 : alpha)) }
  function fg(alpha) { return q(Theme.withAlpha(fgPal, alpha === undefined ? 1 : alpha)) }
  function bg(alpha) { return q(Theme.withAlpha(bgPal, alpha === undefined ? 1 : alpha)) }
  function shadow(alpha) { return Qt.rgba(0, 0, 0, 0.45 * alpha) }
  function selBorder(alpha) { return q(Theme.withAlpha(selectedBorderPal, alpha === undefined ? 1 : alpha)) }
  function radius(own) { return Theme.radius(ch, own) }
  function border(own) { return Theme.border(ch, own) }

  // ----------------------------------------------------------------- state

  property bool opened: false
  property bool closing: false
  property bool shown: false
  readonly property bool armed: opened && settledData

  property var windows: []
  property var workspaces: []
  property var monitors: []
  readonly property string focusedMonitor: {
    for (var i = 0; i < monitors.length; i++) if (monitors[i].focused) return monitors[i].name
    return monitors.length ? monitors[0].name : ""
  }

  // Selection: { monitor, kind: "workspace"|"create"|"window", ws, key }.
  property var sel: ({ monitor: "", kind: "workspace", ws: -1, key: "" })
  // The workspace each monitor's stage (or hero) shows.
  property var previews: ({})
  property var shelfOn: ({})
  property var shelfByKeys: ({})
  property var returnWindow: ({})
  property string arrangement: "spatial"
  property string appFilter: ""
  // "workspace": the previewed workspace's windows; "all": every window on
  // the monitor, grouped by workspace (Stage only).
  property string scope: "workspace"

  property bool searching: false
  property string query: ""
  property int searchIndex: 0
  property var beforeSearch: null
  readonly property var results: searching ? Expose.suggestions(windows, workspaces, query, Theme.appLabel) : []

  property bool prefsOpen: false
  property int prefsFocus: 0
  property var themes: []

  // Drag: the window, where it came from, the pointer (global), the target.
  property string dragKey: ""
  property real dragX: 0
  property real dragY: 0
  property var dragSource: null
  property var dropTarget: null
  property var settle: null

  // Quick Look: the window shown enlarged, where it grew from, on which
  // monitor; quickOpen is false while it shrinks back.
  property string quickKey: ""
  property string quickMonitor: ""
  property var quickFrom: null
  property bool quickOpen: false

  // Jump labels: { window key: letters }, kept while they fade out, and what
  // has been typed so far.
  property bool labeling: false
  property var labels: ({})
  property string labelPrefix: ""

  // A window animating out after its close button.
  property string closingKey: ""
  property double blockActivationUntil: 0

  readonly property var frames: frameMap
  property var frameMap: ({})
  function registerFrame(name, frame) { var m = {}; for (var k in frameMap) m[k] = frameMap[k]; m[name] = frame; frameMap = m }
  function unregisterFrame(name, frame) {
    if (frameMap[name] !== frame) return
    var m = {}; for (var k in frameMap) if (k !== name) m[k] = frameMap[k]; frameMap = m
  }

  Tween { id: openT; motion: root.motion; duration: root.dur }
  Tween { id: selT; motion: root.motion; duration: Math.round(0.92 * root.dur) }
  Tween { id: liftT; motion: root.motion }
  Tween { id: dropT; motion: root.motion }
  Tween { id: closeT; motion: root.motion }
  Tween { id: settleT; motion: root.motion }
  Tween { id: quickT; motion: root.motion }
  Tween { id: labelT; motion: root.motion }
  readonly property var liftTweenRef: liftT
  readonly property var dropTweenRef: dropT
  readonly property var settleTweenRef: settleT
  readonly property real openP: openT.value
  readonly property real selP: selT.value
  readonly property real liftP: liftT.value
  readonly property real dropP: dropT.value
  readonly property real closeP: closeT.value
  readonly property real settleP: settleT.value
  readonly property real quickP: quickT.value
  readonly property real labelP: labelT.value

  // ------------------------------------------------------------ lifecycle

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) { payload = {} }
    if (root.opened && !root.closing) {
      // Already open: only the payload's extra.
      var again = root.payloadWorkspace(payload)
      if (again > 0) root.preview(root.focusedMonitor, again)
      if (payload.app) root.openApp()
      if (payload.preferences) root.togglePrefs()
      if (payload.shelf) root.shelfCommand(String(payload.shelf))
      if (payload.scope) root.setScope(String(payload.scope))
      if (payload.find !== undefined && payload.find !== false) root.startSearch(typeof payload.find === "string" ? payload.find : "")
      return
    }
    closeTimer.stop()
    root.closing = false
    root.settledData = false
    root.opened = true
    later.stop()
    root.searching = false
    root.query = ""
    root.prefsOpen = false
    root.dragKey = ""
    root.dropTarget = null
    root.settle = null
    root.closingKey = ""
    root.dropQuickLook()
    root.dropLabels()
    root.shelfOn = ({})
    root.shelfByKeys = ({})
    root.returnWindow = ({})
    root.arrangement = root.prefs.window_view || "spatial"
    root.appFilter = ""
    root.scope = root.eff.scope
    root.pendingPayload = payload
    openT.set(0)
    root.loadSettings()
    if (!root.ruleApplied || root.ruleEffects !== root.effects) root.applyLayerRule()
    reader.start()
  }

  property var pendingPayload: ({})

  // Fade out (the shell's hide, a toggle, the close payload).
  function close() {
    if (!root.opened) return
    root.opened = false
    root.closing = true
    root.prefsOpen = false
    root.searching = false
    openT.go(0, Math.round(0.67 * root.dur))
    closeTimer.interval = Math.max(1, Math.round(0.67 * root.dur))
    closeTimer.restart()
  }

  // Esc, activation, number jumps: gone in the same frame.
  function closeNow() {
    closeTimer.stop()
    root.opened = false
    root.closing = false
    root.shown = false
    openT.set(0)
    root.release()
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
  }

  // Closed: drop the windows so no previews stay around.
  function release() {
    later.stop()
    root.windows = []
    root.dragKey = ""
    root.dragSource = null
    liftT.set(0)
    root.settle = null
    root.closingKey = ""
    root.dropQuickLook()
    root.dropLabels()
  }

  function toggle() {
    if (root.opened) root.close()
    else root.open("{}")
  }

  Timer {
    id: closeTimer
    onTriggered: { root.closing = false; root.shown = false; root.release() }
  }

  // All three reads are in.
  function loaded(clientsJson, workspacesJson, monitorsJson) {
    var first = !root.settledData
    root.monitors = Expose.parseMonitors(monitorsJson)
    root.workspaces = Expose.parseWorkspaces(workspacesJson)
    root.windows = Expose.parseClients(clientsJson)
    root.settledData = true
    if (first) { root.begin(); root.shown = true }
    else root.keepSelection()
    if (root.closeVerify) root.verifyClose()
  }

  property bool settledData: false

  // First data after opening: selection, previews, entrance.
  function begin() {
    var previews = {}
    for (var i = 0; i < root.monitors.length; i++) previews[root.monitors[i].name] = root.monitors[i].active
    var payload = root.pendingPayload || {}
    var focused = root.monitorByName(root.focusedMonitor)
    var ws = root.payloadWorkspace(payload)
    if (focused && ws > 0) previews[focused.name] = ws
    root.previews = previews
    root.sel = { monitor: root.focusedMonitor, kind: "workspace", ws: focused ? previews[focused.name] : -1, key: "" }
    if (root.layout === "stage" && root.shelfMode === "always") root.setShelf(root.focusedMonitor, true, false)
    openT.go(1, root.dur)
    selT.replay()
    root.replayAll(Math.round(0.78 * root.dur))
    if (payload.app) root.openApp()
    if (payload.preferences) root.togglePrefs()
    if (payload.shelf) root.shelfCommand(String(payload.shelf))
    if (payload.scope === "all" || payload.scope === "workspace") root.scope = payload.scope
    if (payload.find !== undefined && payload.find !== false) root.startSearch(typeof payload.find === "string" ? payload.find : "")
    Qt.callLater(function() { if (root.opened) root.focusKeys() })
  }

  // After a re-read: keep the selection if it still exists.
  function keepSelection() {
    if (root.quickKey && !root.windowByKey(root.quickKey)) root.dropQuickLook()
    if (root.sel.kind === "window" && !root.windowByKey(root.sel.key)) {
      var f = root.frameFor(root.sel.monitor)
      var list = f ? f.stageList : []
      root.select(list.length ? { monitor: root.sel.monitor, kind: "window", ws: list[0].workspace, key: list[0].key }
        : { monitor: root.sel.monitor, kind: "workspace", ws: root.previewOf(root.sel.monitor), key: "" })
    }
  }

  function replayAll(ms) {
    for (var k in root.frameMap) root.frameMap[k].replay(ms)
  }

  function focusKeys() {
    var f = root.frameFor(root.focusedMonitor)
    if (f) f.takeKeys()
  }

  function refresh() { reader.start() }

  // --------------------------------------------------------------- lookups

  function monitorByName(name) {
    for (var i = 0; i < root.monitors.length; i++) if (root.monitors[i].name === name) return root.monitors[i]
    return null
  }
  function monitorById(id) {
    for (var i = 0; i < root.monitors.length; i++) if (root.monitors[i].id === id) return root.monitors[i]
    return null
  }
  function windowByKey(key) {
    for (var i = 0; i < root.windows.length; i++) if (root.windows[i].key === key) return root.windows[i]
    return null
  }
  function frameFor(name) { return root.frameMap[name] || null }
  function previewOf(name) {
    var v = root.previews[name]
    if (v !== undefined) return v
    var m = root.monitorByName(name)
    return m ? m.active : -1
  }
  function activeOf(name) {
    var m = root.monitorByName(name)
    return m ? m.active : -1
  }

  // ------------------------------------------------------------- selection

  function select(target) {
    var same = root.sel.monitor === target.monitor && root.sel.kind === target.kind && root.sel.ws === target.ws && root.sel.key === (target.key || "")
    root.sel = { monitor: target.monitor, kind: target.kind, ws: target.ws, key: target.key || "" }
    if (!same) selT.replay()
    // Stage, Carousel and Ribbon follow the selection's workspace; App Exposé
    // and All workspaces already show every workspace.
    if (root.layout !== "workspace_wall" && target.ws > 0 && !root.appFilter && !(root.layout === "stage" && root.scope === "all")) root.preview(target.monitor, target.ws)
  }

  function preview(monitorName, ws) {
    if (root.previewOf(monitorName) === ws) return
    var f = root.frameFor(monitorName)
    if (f) f.beginPush()
    var p = {}
    for (var k in root.previews) p[k] = root.previews[k]
    p[monitorName] = ws
    root.previews = p
  }

  function isSelectedWs(monitorName, ws) {
    return root.sel.monitor === monitorName && root.sel.ws === ws
  }

  // ------------------------------------------------------------------ shelf

  function shelfShown(name) { return !!root.shelfOn[name] }

  // automation: pointer, scroll, keys, gestures. Always only shows, Hidden
  // only hides; the explicit command does either.
  function setShelf(name, visible, automation) {
    if (root.layout !== "stage") return
    if (automation) {
      if (root.shelfMode === "always" && !visible) return
      if (root.shelfMode === "hidden" && visible) return
    }
    if (!!root.shelfOn[name] === visible) return
    var m = {}
    for (var k in root.shelfOn) m[k] = root.shelfOn[k]
    m[name] = visible
    root.shelfOn = m
  }

  function setShelfByKeys(name, v) {
    var m = {}
    for (var k in root.shelfByKeys) m[k] = root.shelfByKeys[k]
    m[name] = v
    root.shelfByKeys = m
  }

  function shelfCommand(arg) {
    var name = root.sel.monitor || root.focusedMonitor
    if (arg === "show" || arg === "open") root.setShelf(name, true, false)
    else if (arg === "hide" || arg === "close") root.setShelf(name, false, false)
    else root.setShelf(name, !root.shelfShown(name), false)
  }

  // --------------------------------------------------------------- actions

  function dispatch(lua) {
    try { Hyprland.dispatch(lua) } catch (e) { console.warn("radiant:", e) }
  }

  function focusWorkspace(monitorName, ws) {
    if (!(ws >= 1 && ws <= 999)) return
    var name = monitorName || root.focusedMonitor
    var mon = root.monitorByName(name)
    // One of the monitor's own ten: Omarchy's slot focus, as Super + N.
    if (mon && Geo.blockOf(ws) === root.blockFor(name, mon.active)) {
      try { root.dispatch(Expose.slotFocusLua(Geo.slotOf(ws), name)); return } catch (e) {}
    }
    if (monitorName && monitorName !== root.focusedMonitor) {
      try { root.dispatch(Expose.monitorFocusLua(monitorName)) } catch (e) {}
    }
    try { root.dispatch(Expose.workspaceLua(ws)) } catch (e) {}
  }

  // Omarchy's block of ten for a monitor: from its state file, else from the
  // workspace the monitor shows.
  property var blocks: ({})
  function blockFor(monitorName, activeId) {
    var b = root.blocks[monitorName]
    if (b !== undefined) return b
    return activeId > 0 ? Geo.blockOf(activeId) : 0
  }

  // {"workspace": N}: slot N (1-10) of the focused monitor, or a workspace id.
  function payloadWorkspace(payload) {
    var n = Math.floor(Number(payload && payload.workspace))
    if (!(n >= 1 && n <= 999)) return -1
    if (n > 10) return n
    var mon = root.monitorByName(root.focusedMonitor)
    return root.blockFor(root.focusedMonitor, mon ? mon.active : -1) * 10 + n
  }

  FileView {
    path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/omarchy/monitors/workspaces"
    watchChanges: true
    printErrors: false
    onLoaded: root.blocks = Expose.parseBlocks(text())
    onLoadFailed: root.blocks = ({})
    onFileChanged: reload()
  }

  function activate(target) {
    if (!target || Date.now() < root.blockActivationUntil) return
    if (target.kind === "window") {
      var w = root.windowByKey(target.key)
      if (!w) return
      root.closeNow()
      root.dispatch(Expose.focusLua(w.address))
    } else if (target.kind === "workspace" || target.kind === "create") {
      root.closeNow()
      root.focusWorkspace(target.monitor, target.ws)
    }
  }

  // 1-9: that slot of the focused monitor's ten, as Super + N.
  function jump(n) {
    var mon = root.monitorByName(root.focusedMonitor)
    var ws = root.blockFor(root.focusedMonitor, mon ? mon.active : -1) * 10 + n
    root.closeNow()
    root.focusWorkspace(root.focusedMonitor, ws)
  }

  // Close button: the card shrinks away, then a polite close.
  function closeWindow(key) {
    var w = root.windowByKey(key)
    if (!w || root.closingKey) return
    var c = root.d0 === 0 ? 0 : Math.max(110, Math.min(220, Math.round(root.d0 * 0.82)))
    root.closingKey = key
    closeT.set(1)
    closeT.go(0, c)
    root.blockActivationUntil = Date.now() + c + 140
    closeSend.address = w.address
    closeSend.interval = Math.max(1, c)
    closeSend.restart()
  }

  Timer {
    id: closeSend
    property string address: ""
    onTriggered: {
      try { root.dispatch(Expose.closeLua(address)) } catch (e) {}
      closeCheck.restart()
    }
  }

  // Still there (a save prompt, say): bring the card back.
  Timer {
    id: closeCheck
    interval: 140
    // Decided once the read after the close request has landed.
    onTriggered: { root.closeVerify = true; root.refresh() }
  }
  Timer { id: restoreClose; interval: 400; onTriggered: root.closingKey = "" }
  property bool closeVerify: false
  function verifyClose() {
    root.closeVerify = false
    if (root.closingKey && root.windowByKey(root.closingKey)) {
      closeT.go(1, Math.max(80, Math.round(0.55 * root.d0)))
      restoreClose.restart()
    }
  }

  function sendWindow(key, target) {
    var w = root.windowByKey(key)
    if (!w || !target) return
    try {
      root.dispatch(Expose.moveLua(w.address, target.ws))
      if (target.kind === "create") {
        var m = root.monitorById(w.monitor)
        if (m && m.name !== target.monitor) root.dispatch(Expose.workspaceToMonitorLua(target.ws, target.monitor))
      }
    } catch (e) {}
    root.blockActivationUntil = Date.now() + 320
    later.restart()
  }

  // App Exposé: every window of one app on the monitor, all workspaces.
  function openApp() {
    var w = root.sel.kind === "window" ? root.windowByKey(root.sel.key) : null
    if (!w) {
      for (var i = 0; i < root.windows.length; i++) if (root.windows[i].focus === 0) w = root.windows[i]
    }
    if (!w || root.layout !== "stage") return
    root.prefsOpen = false
    root.appFilter = w.appClass
    root.arrangement = "uniform"
    var f = root.frameFor(root.sel.monitor || root.focusedMonitor)
    if (f) {
      f.replay(root.dur)
      var list = f.stageList
      if (list.length) root.select({ monitor: f.monitorName, kind: "window", ws: list[0].workspace, key: list[0].key })
    }
  }

  // Tab: Spatial -> Grouped -> Deck -> Spatial; App Exposé -> Spatial;
  // All workspaces -> this workspace.
  function cycleArrangement() {
    if (root.layout !== "stage") return
    if (root.appFilter) { root.appFilter = ""; root.arrangement = "spatial" }
    else if (root.scope === "all") { root.setScope("workspace"); return }
    else root.arrangement = root.arrangement === "spatial" ? "grouped" : root.arrangement === "grouped" ? "deck" : "spatial"
    root.replayAll(root.dur)
    selT.replay()
    root.keepSelection()
  }

  // ----------------------------------------------------------- quick look

  function startQuickLook() {
    if (root.sel.kind !== "window" || root.dragKey || root.closingKey) return
    var f = root.frameFor(root.sel.monitor)
    var r = f ? f.windowRect(root.sel.key) : null
    if (!r) return
    quickEnd.stop()
    if (root.quickKey !== root.sel.key) {
      root.quickKey = root.sel.key
      root.quickMonitor = f.monitorName
      root.quickFrom = r
      quickT.set(0)
    }
    root.quickOpen = true
    quickT.go(1, root.dur)
  }

  // Back into its card, quicker than it came out.
  function endQuickLook() {
    if (!root.quickKey || !root.quickOpen) return
    root.quickOpen = false
    var ms = Math.round(0.67 * root.dur)
    quickT.go(0, ms)
    quickEnd.interval = Math.max(1, ms)
    quickEnd.restart()
  }

  function dropQuickLook() {
    quickEnd.stop()
    quickT.set(0)
    root.quickOpen = false
    root.quickKey = ""
    root.quickFrom = null
  }

  Timer { id: quickEnd; onTriggered: if (!root.quickOpen) root.dropQuickLook() }

  // --------------------------------------------------------- jump labels

  // A label on every window card: the focused monitor's first, each in
  // reading order.
  function startLabels() {
    root.endQuickLook()
    var names = Object.keys(root.frameMap).sort(function(a, b) {
      if (a === root.focusedMonitor || b === root.focusedMonitor) return a === root.focusedMonitor ? -1 : 1
      var ma = root.monitorByName(a), mb = root.monitorByName(b)
      return (ma ? ma.x : 0) - (mb ? mb.x : 0) || (ma ? ma.y : 0) - (mb ? mb.y : 0)
    })
    var keys = []
    for (var i = 0; i < names.length; i++) keys = keys.concat(Labels.readingOrder(root.frameMap[names[i]].labelItems()))
    if (!keys.length) return
    root.labels = Labels.assign(keys, root.vim)
    root.labelPrefix = ""
    root.labeling = true
    labelT.go(1, Math.round(0.6 * root.dur))
  }

  function endLabels() {
    if (!root.labeling) return
    root.labeling = false
    root.labelPrefix = ""
    labelT.go(0, Math.round(0.4 * root.dur))
  }

  function dropLabels() {
    labelT.set(0)
    root.labeling = false
    root.labelPrefix = ""
    root.labels = ({})
  }

  // A letter: a whole label goes to its window; a letter no label continues
  // with is ignored.
  function typeLabel(letter) {
    var r = Labels.resolve(root.labels, root.labelPrefix + letter)
    if (r.key) {
      var w = root.windowByKey(r.key)
      if (w) root.activate({ monitor: root.sel.monitor, kind: "window", ws: w.workspace, key: w.key })
      return
    }
    if (r.any) root.labelPrefix += letter
  }

  // ` and {"scope": ...}: every window on the monitor, or this workspace's.
  function setScope(value) {
    if (root.layout !== "stage" || (value !== "all" && value !== "workspace")) return
    if (root.scope === value && !root.appFilter) return
    root.appFilter = ""
    root.scope = value
    // Back to the workspace the selection is on.
    if (value === "workspace" && root.sel.ws > 0) {
      var p = {}
      for (var k in root.previews) p[k] = root.previews[k]
      p[root.sel.monitor] = root.sel.ws
      root.previews = p
    }
    root.replayAll(root.dur)
    selT.replay()
    root.keepSelection()
  }

  // --------------------------------------------------------------- moving

  function cycleWindow(step) {
    var f = root.frameFor(root.sel.monitor)
    if (!f) return
    var list = f.listOrder
    if (!list.length) return
    var at = -1
    for (var i = 0; i < list.length; i++) if (list[i].key === root.sel.key) at = i
    var next = at < 0 ? (step > 0 ? 0 : list.length - 1) : (at + step + list.length) % list.length
    if (root.shelfByKeys[f.monitorName]) { root.setShelf(f.monitorName, false, true); root.setShelfByKeys(f.monitorName, false) }
    root.select({ monitor: f.monitorName, kind: "window", ws: list[next].workspace, key: list[next].key })
  }

  function move(dx, dy) {
    var f = root.frameFor(root.sel.monitor) || root.frameFor(root.focusedMonitor)
    if (!f) return
    var before = root.sel
    var next = f.moveFrom(before, dx, dy, root.spatialNav, root.config.shelf_navigation === "all")
    if (!next) return
    if (next.kind === "window" && before.kind !== "window" && next.key === "" ) return
    root.select(next)
    if (root.layout === "stage" && root.shelfMode === "auto" && (root.spatialNav || root.config.shelf_navigation === "all")) {
      var onShelf = next.kind !== "window"
      if (onShelf && (before.kind === "window" || root.config.shelf_navigation === "all") && !root.shelfShown(f.monitorName)) {
        root.setShelf(f.monitorName, true, true)
        root.setShelfByKeys(f.monitorName, true)
      } else if (before.kind !== "window" && next.kind === "window" && root.shelfByKeys[f.monitorName]) {
        root.setShelf(f.monitorName, false, true)
        root.setShelfByKeys(f.monitorName, false)
      }
    }
  }

  // ------------------------------------------------------------- search

  function startSearch(text) {
    if (root.prefsOpen) return
    root.endQuickLook()
    root.endLabels()
    root.beforeSearch = root.sel
    root.searching = true
    root.query = (text || "").slice(0, 64)
    root.searchIndex = 0
  }

  function endSearch() {
    root.searching = false
    root.query = ""
    if (root.beforeSearch) root.sel = root.beforeSearch
  }

  function activateResult(r) {
    if (!r) return
    if (r.kind === "workspace") { root.closeNow(); root.focusWorkspace(root.focusedMonitor, r.workspace) }
    else if (r.window) { root.closeNow(); root.dispatch(Expose.focusLua(r.window.address)) }
  }

  // ---------------------------------------------------------- preferences

  readonly property var prefRows: Prefs.visibleRows(layout)

  function togglePrefs() {
    if (root.searching) return
    root.endQuickLook()
    root.endLabels()
    root.prefsOpen = !root.prefsOpen
    if (root.prefsOpen) {
      root.prefsFocus = 0
      themeList.start()
      root.loadTheme()
      var name = root.sel.monitor || root.focusedMonitor
      root.setShelf(name, false, false)
      var f = root.frameFor(name)
      if (f) f.showDock(true)
    } else if (root.layout === "stage" && root.shelfMode === "always") {
      root.setShelf(root.sel.monitor || root.focusedMonitor, true, false)
    }
  }

  function prefValues(row) {
    if (row.theme) return ["auto"].concat(root.themes.map(function(t) { return t.slug }))
    return row.values
  }

  function setPref(key, value) {
    if (root.prefs[key] === value) return
    var p = {}
    for (var k in root.prefs) p[k] = root.prefs[k]
    p[key] = value
    root.prefs = p
    root.writePrefs(key, value)
    if (key === "window_scope") Qt.callLater(function() { root.setScope(value) })
    if (key === "workspace_view" || key === "window_view" || key === "motion") {
      root.arrangement = p.window_view || "spatial"
      root.appFilter = ""
      Qt.callLater(function() { root.replayAll(root.dur); root.keepSelection() })
    }
    if (key === "native_theme") root.loadTheme()
    if (key === "chrome" && root.eff.chrome === "native") desktopProc.running = true
    if (key === "shelf" && root.layout === "stage") {
      var name = root.sel.monitor || root.focusedMonitor
      if (root.shelfMode === "always") root.setShelf(name, true, false)
      if (root.shelfMode === "hidden") root.setShelf(name, false, false)
    }
  }

  function stepPref(rowIndex, delta) {
    var row = root.prefRows[rowIndex]
    if (!row) return
    if (row.theme) {
      var values = root.prefValues(row)
      var at = Math.max(0, values.indexOf(root.prefs.native_theme))
      root.setPref("native_theme", values[(at + delta + values.length) % values.length])
      return
    }
    var effective = row.key === "workspace_view" ? root.layout : ""
    root.setPref(row.key, Prefs.step(row, root.prefs[row.key], delta, effective))
  }

  // ------------------------------------------------------------- keyboard

  // The focused overlay inhibits global shortcuts along with gestures.
  // Handle the toggle here too, without bypassing other apps' inhibitors.
  property bool superPressed: false
  onArmedChanged: superPressed = false

  function handleRelease(event) {
    if (event.isAutoRepeat || !root.superPressed) return
    root.superPressed = false
    if (root.armed && event.key === Qt.Key_Meta) {
      event.accepted = true
      root.closeNow()
    }
  }

  function handleKey(event) {
    event.accepted = true
    if (!root.armed) return
    if (!event.isAutoRepeat) {
      root.superPressed = root.shortcutKey === "Super_L" && event.key === Qt.Key_Meta
        && event.nativeScanCode === 133 && !(event.modifiers & ~Qt.MetaModifier)
      if (event.key === Qt.Key_R && event.modifiers === Qt.MetaModifier) {
        root.closeNow()
        return
      }
    }
    if (event.modifiers & (Qt.MetaModifier | Qt.AltModifier)) return
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var shift = (event.modifiers & Qt.ShiftModifier) !== 0
    var key = Util.readingKey ? Util.readingKey(event) : event.key
    var text = event.text || ""

    if (ctrl && (event.key === Qt.Key_Comma)) { root.togglePrefs(); return }

    if (root.prefsOpen) {
      var count = root.prefRows.length + 1
      if (event.key === Qt.Key_Escape) root.togglePrefs()
      else if (event.key === Qt.Key_Up || (root.vim && event.key === Qt.Key_K)) root.prefsFocus = (root.prefsFocus - 1 + count) % count
      else if (event.key === Qt.Key_Down || (root.vim && event.key === Qt.Key_J)) root.prefsFocus = (root.prefsFocus + 1) % count
      else if (key === Qt.Key_Left || (root.vim && event.key === Qt.Key_H)) root.stepPref(root.prefsFocus, -1)
      else if (key === Qt.Key_Right || (root.vim && event.key === Qt.Key_L)) root.stepPref(root.prefsFocus, 1)
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
        if (root.prefsFocus === root.prefRows.length) root.openApp()
        else root.togglePrefs()
      }
      return
    }

    if (root.searching) {
      var n = root.results.length
      if (event.key === Qt.Key_Escape) root.endSearch()
      else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) root.activateResult(root.results[root.searchIndex])
      else if (event.key === Qt.Key_Up || event.key === Qt.Key_Left) { if (n) root.searchIndex = (root.searchIndex - 1 + n) % n }
      else if (event.key === Qt.Key_Down || event.key === Qt.Key_Right) { if (n) root.searchIndex = (root.searchIndex + 1) % n }
      else if (event.key === Qt.Key_Backspace) { root.query = root.query.slice(0, -1); root.searchIndex = 0 }
      else if (!ctrl && text.length === 1 && text.charCodeAt(0) >= 32 && text.charCodeAt(0) < 127) {
        root.query = (root.query + text).slice(0, 64)
        root.searchIndex = 0
      }
      return
    }

    if (root.labeling) {
      if (event.key === Qt.Key_Escape || (!ctrl && text === root.labelKey)) root.endLabels()
      else if (event.key === Qt.Key_Backspace) root.labelPrefix = root.labelPrefix.slice(0, -1)
      else if (!ctrl && /^[a-z]$/i.test(text)) root.typeLabel(text.toLowerCase())
      return
    }
    if (!ctrl && text === root.labelKey) { root.startLabels(); return }

    if (root.quickOpen) {
      if (event.key === Qt.Key_Escape || (event.key === Qt.Key_Space && !ctrl)) { root.endQuickLook(); return }
      if (event.key !== Qt.Key_Return && event.key !== Qt.Key_Enter) root.endQuickLook()
    }
    if (event.key === Qt.Key_Space && !ctrl) { root.startQuickLook(); return }
    if (!ctrl && text === "`") { root.setScope(root.scope === "all" ? "workspace" : "all"); return }

    if (event.key === Qt.Key_Escape) { root.closeNow(); return }
    if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      root.activate(root.sel)
      return
    }
    if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      if (root.tabCycles && !ctrl) root.cycleWindow(event.key === Qt.Key_Backtab || shift ? -1 : 1)
      else if (!root.tabCycles || ctrl) root.cycleArrangement()
      return
    }
    var vimKey = root.vim && !ctrl
    if (key === Qt.Key_Left || (vimKey && event.key === Qt.Key_H)) { root.move(-1, 0); return }
    if (key === Qt.Key_Right || (vimKey && event.key === Qt.Key_L)) { root.move(1, 0); return }
    if (event.key === Qt.Key_Up || (vimKey && event.key === Qt.Key_K)) { root.move(0, -1); return }
    if (event.key === Qt.Key_Down || (vimKey && event.key === Qt.Key_J)) { root.move(0, 1); return }
    if (!ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) { root.jump(event.key - Qt.Key_0); return }
    if (!ctrl && text === "/") { root.startSearch(""); return }
    if (!ctrl && !root.vim && text.length === 1 && text.charCodeAt(0) > 32 && text.charCodeAt(0) < 127 && event.key !== Qt.Key_0) {
      root.startSearch(text)
    }
  }

  // ------------------------------------------------------------------ data

  // Take one fresh snapshot per open. A snapshot from the last open can
  // select the wrong workspace and rebuilding every delegate flashes previews.
  QtObject {
    id: reader
    property bool pending: false
    function start() {
      if (!root.opened) return
      if (readProc.running) { pending = true; return }
      pending = false
      readProc.running = true
    }
  }

  Process {
    id: readProc
    command: ["hyprctl", "-j", "--batch", "clients; workspaces; monitors"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.opened) return
        if (reader.pending) { Qt.callLater(reader.start); return }
        var parts = text.split(/\]\s*\n\s*\[/)
        if (parts.length !== 3) {
          console.warn("radiant: unexpected hyprctl output")
          if (!root.settledData) root.closeNow()
          return
        }
        root.loaded(parts[0] + "]", "[" + parts[1] + "]", "[" + parts[2])
      }
    }
  }

  Timer { id: later; interval: 60; onTriggered: root.refresh() }

  readonly property var refreshEvents: ({
    closewindow: true, openwindow: true, movewindowv2: true, createworkspacev2: true, destroyworkspacev2: true,
    workspacev2: true, focusedmonv2: true, moveworkspacev2: true, changefloatingmode: true, fullscreen: true,
    monitoraddedv2: true, monitorremovedv2: true
  })
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (!root.refreshEvents[name]) return
      if (!root.opened) return
      if (name === "workspacev2" || name === "focusedmonv2" || name === "changefloatingmode" || name === "fullscreen") return
      later.restart()
    }
  }

  // Frosted glass: Hyprland blurs what is behind the overlay, as it did for
  // the compositor plugin. A runtime layer rule for this overlay's own
  // namespace, added when it first opens and again after a config reload
  // (which drops it) or an Effects change. Nothing is written to your config.
  property bool ruleApplied: false
  property bool ruleEffects: false
  function applyLayerRule() {
    root.ruleApplied = true
    root.ruleEffects = root.effects
    dispatch('function() hl.layer_rule({ match = { namespace = "^omarchy-radiant$" }, no_anim = true, animation = "none", blur = '
      + (root.effects ? "true" : "false") + ', ignore_alpha = 0.3 }) end')
  }
  onEffectsChanged: if (root.shown && root.ruleEffects !== root.effects) applyLayerRule()
  // Register directly with the shell so a keypress needs no IPC client.
  GlobalShortcut {
    appid: "omarchy-radiant"
    name: "toggle"
    description: "Radiant overview"
    onPressed: if (root.shell) root.shell.toggle(root.pluginId, "{}")
  }

  property string shortcutKey: ""
  property bool configReady: false
  readonly property bool shortcutEnabled: configReady && config.shortcut_enabled === 1
  onShortcutEnabledChanged: syncShortcut()
  function syncShortcut() {
    root.shortcutKey = ""
    if (root.shortcutEnabled) shortcutProbe.running = true
    else root.dispatch(Shortcut.binding(""))
  }
  Process {
    id: shortcutProbe
    command: ["hyprctl", "-j", "binds"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        if (!root.shortcutEnabled) return
        root.shortcutKey = Shortcut.choose(text)
        if (root.shortcutKey) root.dispatch(Shortcut.binding(root.shortcutKey))
      }
    }
  }
  Component.onDestruction: if (root.shortcutEnabled) root.dispatch(Shortcut.binding(""))
  Connections {
    target: Hyprland
    function onRawEvent(event) {
      if (event.name !== "configreloaded") return
      root.ruleApplied = false
      if (root.shortcutEnabled) root.syncShortcut()
    }
  }

  // ------------------------------------------------------------ settings io

  function loadSettings() {
    prefsFile.reload()
    configFile.reload()
    if (root.eff.chrome === "native") desktopProc.running = true
    root.loadTheme()
  }

  // Only the changed key is rewritten; other lines and comments, and keys
  // the compositor plugin knows and this one doesn't, stay as they are. The
  // folder is made on the first write, not on open. Then the file is read
  // again, so an edit made elsewhere since the last read is kept. Changes
  // that could not be saved wait for the next write.
  property var prefsChanges: ({})
  property bool prefsMerging: false
  function writePrefs(key, value) {
    var c = {}
    for (var k in root.prefsChanges) c[k] = root.prefsChanges[k]
    c[key] = value
    root.prefsChanges = c
    if (!mkdir.running) mkdir.running = true
  }
  Process {
    id: mkdir
    command: ["mkdir", "-p", root.configDir]
    onExited: function(code) {
      if (code !== 0) {
        console.warn("radiant: preferences not saved, cannot create", root.configDir)
        return
      }
      root.prefsMerging = true
      // A reload during a save never reports back.
      prefsFile.waitForJob()
      prefsFile.reload()
    }
  }
  function prefsRead(text) {
    var merged = Prefs.mergePrefs(text, root.prefsChanges)
    root.prefs = Prefs.parsePrefs(merged)
    if (!root.prefsMerging) return
    root.prefsMerging = false
    root.prefsChanges = ({})
    // Not from inside the read's own signal: FileView is still finishing it.
    Qt.callLater(function() { prefsFile.setText(merged) })
  }

  FileView {
    id: prefsFile
    path: root.configDir + "/preferences.conf"
    atomicWrites: true
    watchChanges: true
    printErrors: false
    onLoaded: root.prefsRead(text())
    onLoadFailed: function(error) {
      if (!root.prefsMerging) return
      if (error === FileViewError.FileNotFound) { root.prefsRead(""); return }
      // Unreadable is not empty: writing now would drop what is in it.
      root.prefsMerging = false
      console.warn("radiant: preferences not saved, cannot read", path + ":", FileViewError.toString(error))
    }
    onSaveFailed: function(error) { console.warn("radiant: preferences not saved:", FileViewError.toString(error)) }
    onFileChanged: reload()
  }

  FileView {
    id: configFile
    path: root.configDir + "/shell.conf"
    watchChanges: true
    printErrors: false
    onLoaded: { root.config = Prefs.parseConfig(text()); root.configReady = true }
    onLoadFailed: { root.config = Prefs.parseConfig(""); root.configReady = true }
    onFileChanged: reload()
  }

  // Hyprland's own rounding and border size, for "Match desktop".
  Process {
    id: desktopProc
    command: ["sh", "-c", "hyprctl getoption decoration:rounding -j; echo; hyprctl getoption general:border_size -j"]
    stdout: StdioCollector {
      onStreamFinished: {
        var parts = String(text).split(/\n(?=\{)/)
        try {
          var r = JSON.parse(parts[0]), b = JSON.parse(parts[1])
          root.desktopChrome = { rounding: Number(r.int), border: Number(b.int) }
        } catch (e) { root.desktopChrome = null }
      }
    }
  }

  // The THEME row: a named Omarchy theme's colours, else the desktop's.
  // One read at a time; a result for a theme no longer picked is dropped, and
  // the latest pick is read once the running one ends.
  function loadTheme() {
    var slug = root.prefs.native_theme
    if (!slug || slug === "auto" || !/^[a-z0-9][a-z0-9._-]{0,63}$/i.test(slug)) { root.themePalette = null; return }
    if (themeProc.running) return
    themeProc.slug = slug
    themeProc.command = ["sh", "-c", "cat \"$HOME/.config/omarchy/themes/$1/colors.toml\" 2>/dev/null || cat \"${OMARCHY_PATH:-/usr/share/omarchy}/themes/$1/colors.toml\"", "radiant", slug]
    themeProc.running = true
  }

  Process {
    id: themeProc
    property string slug: ""
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: if (themeProc.slug === root.prefs.native_theme) root.themePalette = Theme.parseColorsToml(text)
    }
    onRunningChanged: if (!running && themeProc.slug !== root.prefs.native_theme) Qt.callLater(root.loadTheme)
  }

  Process {
    id: themeList
    function start() { running = true }
    command: ["sh", "-c", "ls -1 \"${OMARCHY_PATH:-/usr/share/omarchy}/themes\" \"$HOME/.config/omarchy/themes\" 2>/dev/null | grep -v '^\\.' | grep -v ':$' | grep -v '^$' | sort -u"]
    stdout: StdioCollector {
      onStreamFinished: {
        var slugs = String(text).split("\n").filter(function(s) { return /^[a-z0-9][a-z0-9._-]{0,63}$/i.test(s) })
        root.themes = slugs.slice(0, 200).map(function(s) { return { slug: s, name: Theme.themeName(s) } })
          .sort(function(a, b) { return a.name < b.name ? -1 : 1 })
      }
    }
  }

  // Hot corner (preferences, off by default).
  HotCorner {
    corner: root.prefs.hot_corner
    blocked: root.opened || root.shown || root.closing
    onFired: if (root.shell) root.shell.summon(root.pluginId, "{}")
  }

  // --------------------------------------------------------------- windows

  Variants {
    model: Quickshell.screens
    delegate: OverlayWindow {
      id: overlay
      required property var modelData
      screen: modelData
      shown: root.shown && root.monitorByName(modelData.name) !== null
      shownKeyboardFocus: !root.closing && modelData.name === root.focusedMonitor ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
      WlrLayershell.namespace: "omarchy-radiant"
      // Every monitor opens at once, not only the focused one: the scale
      // check still applies, this skips the 250 ms wait for focus.
      onShownChanged: if (shown) focusConfirmed = true

      // Exclusive keyboard focus alone still lets compositor gestures
      // switch workspaces and open panels behind the overview.
      ShortcutInhibitor {
        window: overlay
        enabled: overlay.shown && overlay.shownKeyboardFocus === WlrKeyboardFocus.Exclusive
      }

      Frame {
        anchors.fill: parent
        radiant: root
        monitorName: overlay.modelData.name
      }
    }
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
  function t(key) { return strings.t(key) }
  function tn(key, n) { return strings.tn(key, n) }
}
