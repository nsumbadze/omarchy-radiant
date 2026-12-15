import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// Quick Look (Space): the selected window grows from its card to a large
// live preview in the middle of the monitor, over a dimmed overview, and
// shrinks back into its card. Click it to go to the window; click beside it,
// Space or Esc to put it back.
Item {
  id: ql

  property var radiant: null
  property var frame: null

  readonly property var rad: radiant || Stub.radiant
  readonly property real p: rad.quickP
  readonly property var window: rad.quickKey && rad.quickMonitor === frame.monitorName ? rad.windowByKey(rad.quickKey) : null
  readonly property var from: rad.quickFrom || ({ x: 0, y: 0, w: 0, h: 0 })
  readonly property var to: window ? Geo.quickLook(window, frame.fw, frame.fh, rad.expansion) : from
  readonly property var r: Geo.lerpRect(from, to, p)
  readonly property real a: rad.openP
  readonly property string label: Theme.windowLabel(window)

  visible: !!window

  Rectangle {
    anchors.fill: parent
    color: rad.bg(0.62 * ql.p * ql.a)
  }

  MouseArea {
    anchors.fill: parent
    enabled: ql.visible && rad.armed
    hoverEnabled: true
    acceptedButtons: Qt.AllButtons
    onWheel: function(event) { event.accepted = true }
    onClicked: function(event) {
      if (event.button !== Qt.LeftButton) return
      if (Geo.contains(ql.r, event.x, event.y)) rad.activate({ monitor: ql.frame.monitorName, kind: "window", ws: ql.window.workspace, key: ql.window.key })
      else rad.endQuickLook()
    }
  }

  Item {
    x: ql.r.x; y: ql.r.y
    width: Math.max(0, ql.r.w); height: Math.max(0, ql.r.h)

    Rectangle {
      visible: rad.effects
      x: -6; y: 10; width: parent.width + 12; height: parent.height + 12
      radius: rad.radius(24)
      color: rad.shadow(0.70 * ql.a)
    }
    Rectangle {
      anchors.fill: parent
      radius: rad.radius(14)
      color: rad.surf(0.12, ql.a)
    }
    Preview {
      anchors.fill: parent
      anchors.margins: 2
      radius: rad.radius(14)
      window: ql.window
      opacity: ql.a
      live: rad.shown && ql.visible
    }
    Rectangle {
      x: -border.width; y: -border.width
      width: parent.width + 2 * border.width; height: parent.height + 2 * border.width
      radius: rad.radius(14) + 1
      color: "transparent"
      border.width: rad.border(1)
      border.color: rad.selBorder(0.82 * ql.a)
    }
  }

  // Title underneath, once grown.
  Item {
    readonly property var box: Geo.titlePill(ql.r, { x: 0, y: 0, w: ql.frame.fw, h: ql.frame.fh }, Theme.byteLength(ql.label), rad.expansion)
    x: box.x; y: box.y; width: box.w; height: box.h
    opacity: ql.a * Theme.smoothstep((ql.p - 0.4) / 0.6)

    Rectangle {
      anchors.fill: parent
      radius: rad.radius(9)
      color: rad.surf(0.10, 0.92, 0.18)
    }
    Text {
      x: 11; anchors.verticalCenter: parent.verticalCenter; width: 18 * rad.expansion
      textFormat: Text.PlainText
      text: Theme.appGlyph(ql.window ? ql.window.appClass : "")
      color: rad.accent(1)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
    Text {
      x: 33 * rad.expansion; anchors.verticalCenter: parent.verticalCenter; width: Math.max(1, parent.width - 45 * rad.expansion)
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: ql.label
      color: rad.fg(1)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
  }
}
