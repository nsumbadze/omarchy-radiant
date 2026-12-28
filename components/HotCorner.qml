import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../lib/Corners.js" as Corners
import "../lib/Expose.js" as Expose

// Hot corner (off by default): a 2 px transparent layer window in the chosen
// corner of each monitor. When the pointer enters one, every corner window
// goes away at once, so a click there reaches what is underneath, and one
// look at the pointer 150 ms later decides: still in the corner, and no
// fullscreen window has focus, opens Radiant. The windows come back once the
// pointer has left the corner, and not while Radiant is open. With no window
// there is no hover to report the exit, so the pointer is looked at again
// after 250 ms, then less and less often, down to once a second while it
// stays parked. With the setting off there are no windows, timers or
// processes.
Item {
  id: hc

  property string corner: "off"
  // Radiant is open (or opening, or closing).
  property bool blocked: false
  signal fired()

  readonly property bool on: Corners.isCorner(corner)
  readonly property var edges: Corners.anchors(corner)
  // Entered, and the pointer not seen to leave since.
  property bool waiting: false
  readonly property bool armed: on && !blocked && !waiting
  property string mode: ""

  visible: false
  onOnChanged: { dwell.stop(); rearm.stop(); waiting = false }
  onBlockedChanged: if (!blocked && waiting && !dwell.running && !probe.running) rearm.restart()

  function entered() {
    if (!armed) return
    waiting = true
    rearm.interval = 250
    dwell.restart()
  }

  function look(m) {
    if (probe.running) return
    mode = m
    probe.running = true
  }

  function decided(text) {
    if (!on) return
    var parts = Corners.splitJson(text)
    var mons = Expose.parseMonitors(parts[2] || [])
    if (mode === "dwell" && !blocked && Corners.decide(parts[0], parts[1], mons, corner, Corners.DWELL) === "fire") fired()
    if (Corners.decide(parts[0], null, mons, corner, Corners.REARM) === "away") waiting = false
    else if (!blocked) rearm.restart()
  }

  Timer { id: dwell; interval: 150; onTriggered: hc.look("dwell") }
  Timer {
    id: rearm
    interval: 250
    onTriggered: {
      if (hc.blocked) return
      interval = Math.min(1000, interval * 2)
      hc.look("rearm")
    }
  }

  Process {
    id: probe
    command: ["hyprctl", "-j", "--batch", "cursorpos; activewindow; monitors"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: hc.decided(text)
    }
  }

  Variants {
    model: hc.on ? Quickshell.screens : []
    delegate: PanelWindow {
      required property var modelData
      screen: modelData
      visible: hc.armed
      anchors { top: hc.edges.top; bottom: hc.edges.bottom; left: hc.edges.left; right: hc.edges.right }
      implicitWidth: Corners.SIZE
      implicitHeight: Corners.SIZE
      color: "transparent"
      exclusionMode: ExclusionMode.Ignore
      WlrLayershell.layer: WlrLayer.Overlay
      WlrLayershell.namespace: "omarchy-radiant-corner"
      WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

      HoverHandler { onHoveredChanged: if (hovered) hc.entered() }
    }
  }
}
