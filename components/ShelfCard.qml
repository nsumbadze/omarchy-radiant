import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Stub.js" as Stub

// One workspace on the Stage shelf: its windows as thumbnails where they
// really are, no number or label, as in hypr-radiant. The last card is
// "+ New". Selected cards lift, glow and get the signal lock; the active
// one has an accent underline.
Item {
  id: card

  property var radiant: null
  property var monitor: null
  property int ws: 1
  property bool isNew: false
  property var windows: []
  property var base: ({ x: 0, y: 0, w: 0, h: 0 })
  property bool selected: false
  property bool cardSelected: false
  property bool current: false
  property real drop: 0
  property real railAlpha: 1
  property int slideMs: 0

  readonly property var rad: radiant || Stub.radiant
  readonly property real sel: selected ? rad.selP : 0
  readonly property real lift: sel
  readonly property bool empty: !isNew && windows.length === 0
  readonly property var box: {
    var r = Geo.scaled(base, Geo.lerp(0.995, 1.032, sel), -5 * sel)
    return drop > 0 ? Geo.scaled(r, Geo.lerp(1, 1.04, drop), -5 * drop) : r
  }
  readonly property int r: rad.radius(14)

  x: box.x
  y: box.y
  width: box.w
  height: box.h
  opacity: railAlpha
  visible: railAlpha > 0.001

  // Glow
  Rectangle {
    visible: rad.effects && !card.isNew && (card.selected || card.drop > 0)
    x: -16; y: -16; width: card.width + 32; height: card.height + 32
    radius: rad.radius(30)
    color: rad.accent(0.07 * card.sel + 0.10 * card.drop)
  }
  Rectangle {
    visible: rad.effects && !card.isNew && (card.selected || card.drop > 0)
    x: -8; y: -8; width: card.width + 16; height: card.height + 16
    radius: rad.radius(22)
    color: rad.accent(0.15 * card.sel + 0.18 * card.drop)
  }

  // Shadow
  Rectangle {
    visible: rad.effects
    x: 3; y: 6 + 5 * card.lift; width: card.width; height: card.height
    radius: card.r
    color: card.isNew ? rad.shadow(0.22 + 0.30 * card.lift) : rad.shadow(0.44 + 0.36 * card.lift)
  }

  // Fill
  Rectangle {
    anchors.fill: parent
    radius: card.r
    color: card.isNew ? rad.surf(card.selected ? 0.20 : 0.11, card.selected ? 0.93 : 0.76, card.selected ? 0.18 : 0.10)
      : card.empty ? rad.surf(0.07, 0.52, 0.24 * card.drop)
      : card.selected ? rad.surf(0.26, 0.97, 0.12 + 0.24 * card.drop)
      : rad.surf(0.13, 0.82, 0.24 * card.drop)
  }

  // Thumbnails at their real positions, fitted at the monitor's aspect.
  Item {
    id: inner
    visible: !card.isNew
    readonly property var area: Geo.inset({ x: 0, y: 0, w: card.width, h: card.height }, 4)
    readonly property real mw: card.monitor ? Math.max(1, card.monitor.w) : 1
    readonly property real mh: card.monitor ? Math.max(1, card.monitor.h) : 1
    readonly property real k: Math.min(area.w / mw, area.h / mh)
    x: area.x + (area.w - mw * k) / 2
    y: area.y + (area.h - mh * k) / 2
    width: mw * k
    height: mh * k
    clip: true

    Repeater {
      model: card.isNew ? [] : card.windows
      Preview {
        required property var modelData
        x: (modelData.x - (card.monitor ? card.monitor.x : 0)) * inner.k
        y: (modelData.y - (card.monitor ? card.monitor.y : 0)) * inner.k
        width: Math.max(2, modelData.w * inner.k)
        height: Math.max(2, modelData.h * inner.k)
        radius: Math.min(4, card.r / 3)
        window: modelData
      }
    }
  }

  // "+ New"
  Text {
    visible: card.isNew
    x: 0; y: 0; width: card.width; height: card.height - 16 * rad.expansion - 8
    fontSizeMode: Text.Fit
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    text: "+"
    color: rad.accent(card.selected ? 1 : 0.78)
    font.family: rad.font
    font.pixelSize: rad.fontPx(32)
  }
  Text {
    visible: card.isNew
    x: 0; y: card.height - height - 8; width: card.width; height: 16 * rad.expansion
    fontSizeMode: Text.Fit
    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    text: rad.t("shelf.new")
    color: rad.fg(card.selected ? 0.82 : 0.56)
    font.family: rad.font
    font.pixelSize: rad.fontPx(9)
  }

  SignalLock {
    visible: !card.isNew && (card.cardSelected || card.drop > 0)
    anchors.fill: parent
    p: card.drop > 0 ? card.drop : rad.selP
    color: rad.accent(1)
    alpha: 1
  }

  // Border
  Rectangle {
    readonly property bool strong: card.selected || card.drop > 0
    readonly property int bw: strong ? rad.border(2) : rad.border(1)
    x: -bw; y: -bw; width: card.width + 2 * bw; height: card.height + 2 * bw
    radius: card.r + bw
    color: "transparent"
    border.width: bw
    border.color: card.isNew ? (card.selected ? rad.selBorder(0.88) : rad.accent(0.46))
      : strong ? rad.selBorder(card.drop > 0 ? Geo.lerp(0.50, 1.0, card.drop) : 0.95)
      : rad.accent(card.current ? 0.30 : 0.10)
  }
  Rectangle {
    visible: card.drop > 0
    x: 6; y: 6; width: card.width - 12; height: card.height - 12
    radius: rad.radius(10)
    color: "transparent"
    border.width: 1
    border.color: rad.selBorder(0.32 * card.drop)
  }

  // Active, not selected: accent underline.
  Rectangle {
    visible: card.current && !card.selected && !card.isNew
    readonly property real lw: Math.min(18, Math.max(8, card.width - 32))
    x: (card.width - lw) / 2; y: card.height - 4; width: lw; height: 2; radius: 1
    color: rad.accent(0.56)
  }
}
