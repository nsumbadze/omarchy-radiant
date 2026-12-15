import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// One window on the Stage, drawn as hypr-radiant draws it: two solid
// shadows, the live texture on a raised surface, a glass highlight, the
// accent edge and signal lock when selected, the close button on hover,
// and the title pill underneath.
Item {
  id: card

  property var radiant: null
  property var frame: null
  property var window: null
  property var rect: ({ x: 0, y: 0, w: 0, h: 0 })
  property var layoutRect: null
  property bool selected: false
  property bool dragged: false
  property bool closing: false
  property bool hovered: false
  property real reveal: 0
  property real hot: 0
  property real cardAlpha: 1

  readonly property var rad: radiant || Stub.radiant
  readonly property real sel: selected ? rad.selP : 0
  readonly property real lift: sel
  readonly property real windowAlpha: dragged ? cardAlpha * Geo.lerp(1, 0.18, rad.liftP) : cardAlpha
  readonly property int r: rad.radius(14)
  readonly property string label: Theme.windowLabel(window)

  x: rect.x
  y: rect.y
  width: Math.max(0, rect.w)
  height: Math.max(0, rect.h)
  visible: width > 1 && cardAlpha > 0.001

  // 1. ambient shadow, 2. contact shadow
  Rectangle {
    visible: rad.effects
    x: -4; y: 6 + 8 * card.lift; width: card.width + 8; height: card.height + 8
    radius: rad.radius(24)
    color: rad.shadow(card.windowAlpha * (0.34 + 0.24 * card.lift))
  }
  Rectangle {
    visible: rad.effects
    x: 5; y: 9 + 5 * card.lift; width: card.width; height: card.height
    radius: rad.radius(16)
    color: rad.shadow(card.windowAlpha * (0.62 + 0.20 * card.lift))
  }

  // 3. selected glow
  Rectangle {
    visible: rad.effects && card.selected
    x: -8; y: -8; width: card.width + 16; height: card.height + 16
    radius: rad.radius(22)
    color: rad.accent(card.cardAlpha * 0.10 * card.sel)
  }

  // 4. surface, 5. texture
  Rectangle {
    anchors.fill: parent
    radius: card.r
    color: rad.surf(0.12, card.windowAlpha)
  }
  Preview {
    anchors.fill: parent
    anchors.margins: 2
    radius: card.r
    window: card.window
    opacity: card.windowAlpha
    live: rad.shown && (rad.liveAll || card.selected || card.hovered)
  }

  // 6. glass top highlight
  Rectangle {
    x: 0.6 * card.r; y: 0
    width: Math.max(0, card.width - 1.2 * card.r); height: 1
    color: rad.surf(0.60, 0.20 * card.windowAlpha)
  }

  // 7. selected edge and lock
  Rectangle {
    visible: card.selected
    x: -border.width; y: -border.width
    width: card.width + 2 * border.width; height: card.height + 2 * border.width
    radius: card.r + 1
    color: "transparent"
    border.width: rad.border(1)
    border.color: rad.selBorder(0.82 * card.cardAlpha)
  }
  SignalLock {
    visible: card.selected && !card.dragged
    anchors.fill: parent
    p: rad.selP
    color: rad.accent(1)
    alpha: card.windowAlpha
  }

  // 8. close button
  Item {
    id: closeBox
    readonly property var spot: card.layoutRect ? Geo.closeSpot(card.layoutRect) : null
    readonly property var shown: spot ? Geo.scaled(card.frame.show(spot), Geo.lerp(0.82, 1, card.reveal), 0) : null
    readonly property real rev: card.cardAlpha * card.reveal
    visible: card.hovered && !!shown && card.reveal > 0.01 && !card.closing
    x: shown ? shown.x - card.x : 0
    y: shown ? shown.y - card.y : 0
    width: shown ? shown.w : 0
    height: width
    readonly property real dot: Math.round(width / 2)

    Rectangle {
      visible: rad.effects
      x: -5; y: -5; width: parent.width + 10; height: parent.height + 10
      radius: parent.dot + 5
      color: rad.accent(0.24 * closeBox.rev * card.hot)
    }
    Rectangle {
      visible: rad.effects
      x: 1; y: 2; width: parent.width; height: parent.height
      radius: parent.dot
      color: rad.shadow(0.42 * closeBox.rev)
    }
    Rectangle {
      anchors.fill: parent
      radius: parent.dot
      color: rad.surf(0.34, 0.94 * closeBox.rev, 0.94 * card.hot)
    }
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: "✕"
      color: Qt.tint(rad.fg(1), rad.bg(card.hot))
      opacity: 0.96 * closeBox.rev
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
  }

  // 9. jump label
  LabelBadge {
    anchors.centerIn: parent
    radiant: card.radiant
    label: card.window ? (rad.labels[card.window.key] || "") : ""
    z: 3
  }

  // 10. title pill
  Item {
    id: pill
    readonly property var box: Geo.titlePill(card.rect, card.frame.displayed, Theme.byteLength(card.label), rad.expansion)
    readonly property real a: card.windowAlpha
    x: box.x - card.x
    y: box.y - card.y
    width: box.w
    height: box.h
    visible: !card.dragged || rad.liftP < 0.5

    Rectangle {
      visible: rad.effects
      x: 3; y: 4; width: parent.width; height: parent.height
      radius: rad.radius(9)
      color: rad.shadow(0.52 * pill.a)
    }
    Rectangle {
      anchors.fill: parent
      radius: rad.radius(9)
      color: rad.surf(0.10, 0.72 * pill.a * (card.selected ? 0.96 : 0.78), card.selected ? 0.18 : 0.04)
    }
    Rectangle {
      visible: card.selected
      x: 12; y: parent.height - 1; width: parent.width - 24; height: 1; radius: 1
      color: rad.accent(0.64 * pill.a)
    }
    Text {
      x: 11; anchors.verticalCenter: parent.verticalCenter; width: 18 * rad.expansion
      textFormat: Text.PlainText
      text: Theme.appGlyph(card.window ? card.window.appClass : "")
      color: rad.accent(1)
      opacity: pill.a * (card.selected ? 1 : 0.82)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
    Text {
      x: 33 * rad.expansion; anchors.verticalCenter: parent.verticalCenter; width: Math.max(1, parent.width - 45 * rad.expansion)
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: card.label
      color: rad.fg(1)
      opacity: pill.a * (card.selected ? 1 : 0.76)
      font.family: rad.font
      font.pixelSize: rad.fontPx(11)
    }
  }
}
