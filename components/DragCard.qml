import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// The window being dragged: it lifts to a readable card that follows the
// pointer, then settles into the workspace it was dropped on (or shrinks
// away where it was let go).
Item {
  id: drag

  property var radiant: null
  property var frame: null

  readonly property var rad: radiant || Stub.radiant
  readonly property bool dragging: !!rad.dragKey && !!rad.dragSource && rad.dragSource.monitor === frame.monitorName
  readonly property bool settling: !!rad.settle && rad.settle.monitor === frame.monitorName
  readonly property var window: dragging ? rad.windowByKey(rad.dragKey) : settling ? rad.settle.window : null
  readonly property real remaining: settling ? rad.settleP : 1
  readonly property real lift: dragging ? rad.liftP : remaining
  readonly property real a: settling ? remaining : 1
  readonly property var r: dragging ? Geo.dragCard(rad.dragSource.rect, rad.dragX, rad.dragY, rad.liftP)
    : settling ? Geo.lerpRect(rad.settle.from, rad.settle.to, Theme.smoothstep(1 - remaining))
    : ({ x: 0, y: 0, w: 0, h: 0 })

  visible: (dragging || settling) && !!window
  x: r.x
  y: r.y
  width: Math.max(0, r.w)
  height: Math.max(0, r.h)
  opacity: a * frame.openP

  Rectangle {
    visible: rad.effects
    x: -4; y: 6 + 10 * drag.lift; width: drag.width + 8; height: drag.height + 8
    radius: rad.radius(24)
    color: rad.shadow(0.28 + 0.30 * drag.lift)
  }
  Rectangle {
    visible: rad.effects
    x: 6; y: 10 + 6 * drag.lift; width: drag.width; height: drag.height
    radius: rad.radius(16)
    color: rad.shadow(0.44 + 0.28 * drag.lift)
  }
  Rectangle {
    anchors.fill: parent
    radius: rad.radius(14)
    color: rad.surf(0.14, 0.96)
  }
  Preview {
    anchors.fill: parent
    anchors.margins: 2
    radius: rad.radius(14)
    window: drag.window
    opacity: 0.96
    live: rad.shown
  }
  Rectangle {
    x: -1; y: -1; width: drag.width + 2; height: drag.height + 2
    radius: rad.radius(14) + 1
    color: "transparent"
    border.width: 1
    border.color: rad.selBorder(Geo.lerp(0.20, 0.74, drag.lift))
  }
  SignalLock {
    anchors.fill: parent
    p: drag.lift
    color: rad.accent(1)
    alpha: 1
  }

  // Chip with the app's glyph and name.
  Rectangle {
    visible: drag.width >= 140
    x: 10; y: drag.height - 8 - height + 6 * (1 - drag.lift); width: drag.width - 20; height: 24 * rad.expansion
    radius: rad.radius(8)
    color: rad.surf(0.08, 0.86 * drag.lift, 0.16)
    Text {
      x: 9; anchors.verticalCenter: parent.verticalCenter
      textFormat: Text.PlainText
      text: Theme.appGlyph(drag.window ? drag.window.appClass : "")
      color: rad.accent(drag.lift)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
    Text {
      x: 30 * rad.expansion; anchors.verticalCenter: parent.verticalCenter; width: parent.width - x - 10
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: Theme.windowLabel(drag.window)
      color: rad.fg(0.86 * drag.lift)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
  }
}
