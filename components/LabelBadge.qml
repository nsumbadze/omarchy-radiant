import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Stub.js" as Stub

// A jump label on a window card: the letters to type, centred on the card.
// Typed letters dim; a label the typing no longer leads to fades back.
Item {
  id: badge

  property var radiant: null
  property string label: ""

  readonly property var rad: radiant || Stub.radiant
  readonly property string typed: rad.labelPrefix
  readonly property bool leads: label.indexOf(typed) === 0
  readonly property real p: rad.labelP

  width: Math.max(height, letters.implicitWidth + 18 * rad.expansion)
  height: Math.round(30 * rad.expansion)
  visible: label !== "" && p > 0.001
  opacity: p * (leads ? 1 : 0.22)
  scale: Geo.lerp(0.82, 1, p)

  Rectangle {
    visible: rad.effects
    x: 2; y: 3; width: parent.width; height: parent.height
    radius: rad.radius(8)
    color: rad.shadow(0.60)
  }
  Rectangle {
    anchors.fill: parent
    radius: rad.radius(8)
    color: badge.leads ? rad.accent(0.96) : rad.surf(0.20, 0.92)
    border.width: 1
    border.color: rad.accentLit(0.70)
  }
  Row {
    id: letters
    anchors.centerIn: parent
    Text {
      textFormat: Text.PlainText
      text: badge.leads ? badge.typed : ""
      color: rad.bg(0.45)
      font.family: rad.font
      font.pixelSize: rad.fontPx(15)
      font.bold: true
    }
    Text {
      textFormat: Text.PlainText
      text: badge.leads ? badge.label.slice(badge.typed.length) : badge.label
      color: badge.leads ? rad.bg(1) : rad.fg(0.80)
      font.family: rad.font
      font.pixelSize: rad.fontPx(15)
      font.bold: true
    }
  }
}
