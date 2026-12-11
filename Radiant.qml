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

// Radiant: every window on the monitor at once, live, with its workspaces in
// a shelf along the top. Ported from the hypr-radiant compositor plugin
// (https://github.com/nsumbadze/hypr-radiant) to the Omarchy shell, so it
// needs no build and survives Hyprland updates.
//
// Open it with:  omarchy-shell shell toggle io.github.nsumbadze.radiant
//
//   click / Enter        go to the window
//   arrows, Tab          move between windows
//   type                 search every workspace
//   1-9                  show that workspace; again to go there
//   Ctrl+1-9 or drag     send the window to that workspace
//   middle click / Del   close the window
//   Esc                  clear the search, then close
Item {
  id: root

  property var shell: null
  property var manifest: null

  property bool opened: false
  property var clients: []
  property var monitor: null
  // The workspace the stage shows.
  property int viewed: -1
  property int active: -1
  property string selected: ""
  property string query: ""
  // The workspace a dragged window would land on, or -1.
  property int dropTarget: -1
  // Set once the stage has its rects, so cards start where their windows are
  // and then fly to their places.
  property bool settled: false

  readonly property string pluginId: (manifest && manifest.id) || "io.github.nsumbadze.radiant"
  readonly property bool searching: query.length > 0

  // Windows on this monitor, most recently used first.
  readonly property var mine: {
    if (!monitor) return []
    return clients.filter(function(c) { return c.monitor === monitor.id })
      .sort(function(a, b) { return a.focus - b.focus })
  }
  readonly property var workspaces: {
    var ids = mine.map(function(c) { return c.workspace })
    if (active >= 1) ids.push(active)
    ids = ids.filter(function(id, i) { return ids.indexOf(id) === i }).sort(function(a, b) { return a - b })
    // One empty workspace to drop windows on.
    var next = 1
    var taken = clients.map(function(c) { return c.workspace })
    while (taken.indexOf(next) !== -1 || ids.indexOf(next) !== -1) next++
    if (next <= 10) ids.push(next)
    return ids
  }
  // Shelf cards as tall as a tenth of the screen, smaller when many workspaces
  // would not fit across.
  readonly property real shelfCardHeight: {
    var aspect = monitor && monitor.h > 0 ? monitor.w / monitor.h : 16 / 9
    var room = overlay.width - Style.space(112) - Style.space(14) * Math.max(0, workspaces.length - 1)
    return Math.round(Math.max(Style.space(48), Math.min(overlay.height * 0.1, room / Math.max(1, workspaces.length) / aspect)))
  }
  readonly property var stageWindows: searching ? Expose.search(clients, query) : mine.filter(function(c) { return c.workspace === viewed })
  readonly property var rects: Expose.layout(stageWindows, { w: stage.width, h: stage.height }, {
    gap: Style.space(28), label: Style.space(30), maxScale: 0.8
  })

  // ------------------------------------------------------------ lifecycle

  // payload: {"workspace": N} opens on workspace N instead of the active one.
  property int wantedWorkspace: -1

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) { payload = {} }
    var ws = Number(payload.workspace)
    root.wantedWorkspace = ws >= 1 && ws <= 99 ? Math.floor(ws) : -1
    root.query = ""
    root.settled = false
    root.selected = ""
    clientsReader.running = true
    root.opened = true
    Qt.callLater(function() { keyCatcher.forceActiveFocus() })
  }

  function close() {
    root.opened = false
    root.settled = false
  }

  function dismiss() {
    root.close()
    if (root.shell && typeof root.shell.hide === "function") root.shell.hide(root.pluginId)
  }

  function toggle() {
    if (root.opened) root.dismiss()
    else root.open("{}")
  }

  // Both reads are done: pick the monitor and what the stage starts on.
  function loaded(clientsJson, monitorsJson) {
    var monitors = []
    try { monitors = JSON.parse(monitorsJson) } catch (e) { monitors = [] }
    var focused = null
    for (var i = 0; i < monitors.length; i++) if (monitors[i] && monitors[i].focused) focused = monitors[i]
    if (!focused) focused = monitors[0] || null
    if (focused) {
      var scale = Number(focused.scale) || 1
      var turned = (Number(focused.transform) || 0) % 2 === 1
      root.monitor = {
        id: Number(focused.id), name: String(focused.name),
        x: Number(focused.x) || 0, y: Number(focused.y) || 0,
        w: Math.round((turned ? focused.height : focused.width) / scale),
        h: Math.round((turned ? focused.width : focused.height) / scale)
      }
      root.active = focused.activeWorkspace ? Number(focused.activeWorkspace.id) : -1
    }
    root.clients = Expose.parseClients(clientsJson)
    root.viewed = root.wantedWorkspace >= 1 ? root.wantedWorkspace : root.active
    var here = root.stageWindows
    root.selected = here.length > 1 ? here[1].key : here.length ? here[0].key : ""
    Qt.callLater(function() { root.settled = true })
  }

  function refresh() {
    if (!clientsReader.running) clientsReader.running = true
  }

  // ---------------------------------------------------------------- actions

  function dispatch(lua) {
    try { Hyprland.dispatch(lua) } catch (e) { console.warn("radiant:", e) }
  }

  function windowByKey(key) {
    for (var i = 0; i < root.clients.length; i++) if (root.clients[i].key === key) return root.clients[i]
    return null
  }

  function go(key) {
    var w = root.windowByKey(key)
    if (!w) return
    root.dispatch(Expose.focusLua(w.address))
    root.dismiss()
  }

  function closeWindow(key) {
    var w = root.windowByKey(key)
    if (!w) return
    root.dispatch(Expose.closeLua(w.address))
    later.restart()
  }

  function sendTo(key, workspace) {
    var w = root.windowByKey(key)
    if (!w || w.workspace === workspace) return
    root.dispatch(Expose.moveLua(w.address, workspace))
    later.restart()
  }

  function show(workspace) {
    if (root.searching) root.query = ""
    if (root.viewed === workspace) {
      root.dispatch(Expose.workspaceLua(workspace))
      root.dismiss()
      return
    }
    root.viewed = workspace
    var here = root.stageWindows
    root.selected = here.length ? here[0].key : ""
  }

  // The shelf card under a point in overlay coordinates, by workspace id.
  function workspaceAt(x, y) {
    var hit = shelf.childAt(x - shelf.x, y - shelf.y)
    return hit && hit.workspace !== undefined ? hit.workspace : -1
  }

  function isTypedText(text) {
    return !!text && text.length === 1 && text.charCodeAt(0) > 32 && text.charCodeAt(0) !== 127
  }

  function handleKey(event) {
    var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
    var digit = event.key >= Qt.Key_1 && event.key <= Qt.Key_9 ? event.key - Qt.Key_0 : -1
    if (event.key === Qt.Key_Escape) {
      if (root.searching) root.query = ""
      else root.dismiss()
    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
      if (root.selected) root.go(root.selected)
    } else if (digit > 0 && ctrl) {
      if (root.selected) root.sendTo(root.selected, digit)
    } else if (digit > 0 && !root.searching) {
      root.show(digit)
    } else if (event.key === Qt.Key_Delete || (ctrl && event.key === Qt.Key_W)) {
      if (root.selected) root.closeWindow(root.selected)
    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
      var list = root.stageWindows
      if (!list.length) return
      var at = list.map(function(w) { return w.key }).indexOf(root.selected)
      var step = event.key === Qt.Key_Backtab ? -1 : 1
      root.selected = list[(at + step + list.length) % list.length].key
    } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right || event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
      var dx = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0
      var dy = event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0
      if (Commons.I18n.rightToLeft) dx = -dx
      root.selected = Expose.neighbour(root.rects, root.selected, dx, dy)
    } else if (event.key === Qt.Key_Backspace) {
      root.query = root.query.slice(0, -1)
    } else if (!ctrl && root.isTypedText(event.text) || (root.searching && event.text === " ")) {
      root.query = (root.query + event.text).slice(0, 64)
      var found = root.stageWindows
      root.selected = found.length ? found[0].key : ""
    } else {
      return
    }
    event.accepted = true
  }

  // ------------------------------------------------------------------ data

  property string clientsJson: ""

  Process {
    id: clientsReader
    command: ["hyprctl", "clients", "-j"]
    stdout: StdioCollector {
      onStreamFinished: {
        root.clientsJson = text
        monitorsReader.running = true
      }
    }
  }

  Process {
    id: monitorsReader
    command: ["hyprctl", "monitors", "-j"]
    stdout: StdioCollector { onStreamFinished: root.loaded(root.clientsJson, text) }
  }

  // Read again once Hyprland has moved or closed a window.
  Timer {
    id: later
    interval: 160
    onTriggered: root.refresh()
  }

  Connections {
    target: Hyprland
    enabled: root.opened
    function onRawEvent(event) {
      var name = event ? String(event.name) : ""
      if (name === "closewindow" || name === "openwindow") later.restart()
    }
  }

  // ---------------------------------------------------------------- window

  OverlayWindow {
    id: overlay
    shown: root.opened
    WlrLayershell.namespace: "omarchy-radiant"

    Rectangle {
      anchors.fill: parent
      color: Commons.Util.alpha(Commons.Color.background, 0.86)
    }

    MouseArea {
      anchors.fill: parent
      acceptedButtons: Qt.LeftButton | Qt.RightButton
      onClicked: root.dismiss()
    }

    Item {
      id: keyCatcher
      focus: true
      Keys.onPressed: function(event) { root.handleKey(event) }
    }

    // ------------------------------------------------------------- shelf
    Row {
      id: shelf
      anchors { top: parent.top; topMargin: Style.space(28); horizontalCenter: parent.horizontalCenter }
      spacing: Style.space(14)
      opacity: root.searching ? 0.35 : 1
      Behavior on opacity { NumberAnimation { duration: Style.duration(120) } }

      Repeater {
        model: root.workspaces
        delegate: WorkspaceCard {
          required property int modelData
          workspace: modelData
          monitor: root.monitor
          windows: root.mine.filter(function(c) { return c.workspace === modelData })
          viewed: modelData === root.viewed && !root.searching
          current: modelData === root.active
          dropping: modelData === root.dropTarget
          cardHeight: root.shelfCardHeight
          onPicked: root.show(modelData)
        }
      }
    }

    // ------------------------------------------------------------- stage
    Item {
      id: stage
      anchors {
        top: shelf.bottom; topMargin: Style.space(36)
        left: parent.left; leftMargin: Style.space(56)
        right: parent.right; rightMargin: Style.space(56)
        bottom: footer.top; bottomMargin: Style.space(16)
      }

      Repeater {
        id: stageRepeater
        property string draggingKey: ""
        model: root.stageWindows

        delegate: WindowCard {
          required property var modelData
          window: modelData
          // Where the window really is, in stage coordinates.
          readonly property var origin: root.monitor ? {
            x: modelData.x - root.monitor.x - stage.x,
            y: modelData.y - root.monitor.y - stage.y,
            w: modelData.w, h: modelData.h
          } : { x: 0, y: 0, w: modelData.w, h: modelData.h }
          readonly property var slot: root.rects[modelData.key] || origin
          readonly property bool fromOrigin: !root.settled && !root.searching && modelData.workspace === root.active

          targetX: fromOrigin ? origin.x : slot.x
          targetY: fromOrigin ? origin.y : slot.y
          targetW: fromOrigin ? origin.w : slot.w
          targetH: fromOrigin ? origin.h : slot.h
          selected: modelData.key === root.selected
          showWorkspace: root.searching
          live: root.opened

          onHoveredChanged: if (hovered) root.selected = modelData.key
          onActivated: root.go(modelData.key)
          onCloseRequested: root.closeWindow(modelData.key)
          onDragStarted: stageRepeater.draggingKey = modelData.key
          onDragMoved: function(sceneX, sceneY) { root.dropTarget = root.workspaceAt(sceneX, sceneY) }
          onDragEnded: function(sceneX, sceneY) {
            stageRepeater.draggingKey = ""
            root.dropTarget = -1
            var ws = root.workspaceAt(sceneX, sceneY)
            if (ws >= 1) root.sendTo(modelData.key, ws)
          }
        }
      }

      Text {
        anchors.centerIn: parent
        visible: root.stageWindows.length === 0
        textFormat: Text.PlainText
        text: root.searching ? strings.t("empty.search") : strings.t("empty.workspace")
        color: Commons.Util.alpha(Commons.Color.foreground, 0.5)
        font.family: Style.font.family
        font.pixelSize: Style.font.title
      }
    }

    // ------------------------------------------------------------ footer
    Item {
      id: footer
      anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: Style.space(24) }
      height: Style.space(34)

      Rectangle {
        anchors.centerIn: parent
        visible: root.searching
        height: parent.height
        width: Math.max(Style.space(260), queryText.implicitWidth + Style.space(40))
        radius: Style.cornerRadius
        color: Commons.Util.alpha(Commons.Color.foreground, 0.06)
        border.width: 1
        border.color: Commons.Color.accent
        Text {
          id: queryText
          anchors.centerIn: parent
          textFormat: Text.PlainText
          text: "\u{F0349}  " + root.query
          color: Commons.Color.foreground
          font.family: Style.font.family
          font.pixelSize: Style.font.title
        }
      }

      Text {
        anchors.centerIn: parent
        visible: !root.searching
        textFormat: Text.PlainText
        text: strings.t("hint")
        color: Commons.Util.alpha(Commons.Color.foreground, 0.45)
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }

  Commons.Translations { id: strings; directory: Qt.resolvedUrl("i18n") }
}
