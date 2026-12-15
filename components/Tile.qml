import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// One workspace card in the Wall, Carousel or Ribbon: header with its
// number, its windows in a grid with footers, the crosshair when empty, and
// the entrance, selection and drop effects hypr-radiant gives these cards.
Item {
  id: tile

  property var radiant: null
  property var frame: null
  property int ws: 1
  property int order: 0
  property int count: 1
  property bool isCreate: false

  readonly property var rad: radiant || Stub.radiant
  readonly property string layout: frame.layout
  readonly property var ent: frame.ent
  readonly property bool focused: layout !== "workspace_wall" && ws === frame.tileLayout.hero
  readonly property bool thumbnail: layout === "carousel" && !focused
  readonly property bool blade: layout === "ribbon" && !focused
  readonly property bool owns: frame.hasSelection && rad.sel.ws === ws
  readonly property bool wsSel: owns && rad.sel.kind !== "window"
  readonly property bool current: ws === frame.active
  readonly property var windows: frame.windowsOn(ws)
  readonly property bool empty: windows.length === 0
  readonly property real drop: rad.dropTarget && rad.dropTarget.monitor === frame.monitorName && rad.dropTarget.ws === ws ? rad.dropP : 0

  readonly property real stagger: count > 1 ? order / (count - 1) * ent.stagger : 0
  readonly property real ce: Theme.smoothstep((frame.pushP - stagger) / Math.max(0.01, 1 - stagger))
  readonly property real selE: Theme.smoothstep(rad.selP)
  readonly property real hoverLift: owns ? selE : 0
  readonly property var base: frame.tileBase(ws) || ({ x: 0, y: 0, w: 0, h: 0 })
  readonly property var box: {
    var s = Geo.lerp(ent.startScale, 1, ce) * Geo.lerp(1, wsSel ? 1.018 : 1.006, hoverLift) * Geo.lerp(1, 1.03, drop)
    var r = Geo.scaled(base, s, -Geo.lerp(0, wsSel ? 7 : 3, hoverLift) - 6 * drop)
    var v = layout === "workspace_wall" ? ent.wallV + (ent.wallExtra ? 7 * (order % 3) : 0) : ent.carouselV
    r.y += (1 - ce) * v
    if (ent.altH) r.x += (1 - ce) * 64 * (order % 2 === 0 ? -1 : 1)
    if (ent.sweep) {
      var dir = r.x + r.w / 2 - frame.fw / 2
      r.x += (1 - ce) * 220 * (dir < 0 ? -1 : 1)
    }
    return r
  }
  readonly property bool compact: thumbnail ? (box.w <= 110 || box.h <= 70) : (box.w <= 140 || box.h <= 120)
  readonly property int round: blade ? rad.radius(2) : (layout === "ribbon" && focused) ? rad.radius(8) : compact ? rad.radius(14) : rad.radius(18)
  readonly property real cardAlpha: frame.contentAlpha * ce * (blade ? 0.62 : thumbnail ? 0.80 : 1)
  readonly property real detail: cardAlpha * Theme.smoothstep((frame.openP - 0.08) / 0.72)
  readonly property real headerH: layout === "ribbon" ? 0 : Math.max(rad.fontPx(compact ? 11 : 14) + 12, compact ? 26 : focused ? Math.max(40, Math.min(52, 0.105 * box.h)) : Math.max(30, Math.min(38, 0.18 * box.h)))
  readonly property var winRects: frame.tileWindows(ws, box)

  x: box.x
  y: box.y
  width: Math.max(0, box.w)
  height: Math.max(0, box.h)
  visible: cardAlpha > 0.001

  // Glow
  Rectangle {
    readonly property real strength: tile.focused ? 0.065 : tile.wsSel ? 0.075 * tile.selE : tile.current ? 0.032 : 0.02 * tile.selE
    readonly property real spread: tile.focused ? 10 : tile.wsSel ? 11 : 7
    visible: rad.effects && !tile.compact && (tile.owns || tile.current || tile.focused)
    x: -spread; y: -spread; width: tile.width + 2 * spread; height: tile.height + 2 * spread
    radius: tile.round + spread
    color: rad.accent(strength * tile.cardAlpha)
  }
  // Drop halo
  Rectangle {
    readonly property real o: Geo.lerp(4, 14, tile.drop)
    visible: rad.effects && tile.drop > 0
    x: -o; y: -o; width: tile.width + 2 * o; height: tile.height + 2 * o
    radius: tile.round + o
    color: rad.accent(0.12 * tile.drop)
  }
  // Shadow
  Rectangle {
    readonly property real shadowLift: tile.wsSel ? 9 * tile.selE : tile.owns ? 4 * tile.selE : 0
    visible: rad.effects && !tile.thumbnail
    x: 5; y: 7 + 0.3 * shadowLift; width: tile.width; height: tile.height
    radius: tile.round + 2
    color: rad.shadow(tile.cardAlpha * (tile.blade ? 0.50 : 0.34 + 0.12 * tile.hoverLift))
  }
  // Surface
  Rectangle {
    anchors.fill: parent
    radius: tile.round
    readonly property real lift: tile.isCreate ? 0.075 : tile.empty ? 0.085 : tile.focused ? 0.155 : tile.wsSel ? 0.145 + 0.035 * tile.selE : tile.current ? 0.13 : tile.owns ? 0.125 : 0.105
    readonly property real tintAmount: (tile.focused ? 0.16 : tile.wsSel ? 0.14 + 0.08 * tile.selE : tile.current ? 0.11 : tile.owns ? 0.10 : 0.045) + 0.22 * tile.drop
    color: rad.surf(lift, tile.cardAlpha * (tile.empty ? 0.64 : 0.74), tintAmount)
    border.width: 1
    border.color: rad.fg(tile.cardAlpha * (tile.blade ? 0.16 : 0.065))
  }
  // Focused carousel / ribbon card
  Rectangle {
    readonly property int bw: tile.layout === "ribbon" ? 3 : 2
    visible: tile.focused
    x: -bw; y: -bw; width: tile.width + 2 * bw; height: tile.height + 2 * bw
    radius: tile.round + bw
    color: "transparent"
    border.width: bw
    border.color: rad.accentLit(0.76 * tile.cardAlpha)
  }
  // Ribbon blade edges
  Rectangle {
    visible: tile.blade
    readonly property bool leftOfHero: tile.box.x < frame.fw / 2
    x: leftOfHero ? tile.width - 2 : 0; y: 8; width: 2; height: tile.height - 16
    color: rad.accentLit(0.32 * tile.cardAlpha)
  }
  Rectangle {
    visible: tile.blade
    readonly property bool leftOfHero: tile.box.x < frame.fw / 2
    x: leftOfHero ? 0 : tile.width - 2; y: 3; width: 2; height: tile.height - 6
    color: rad.shadow(0.72 * tile.cardAlpha)
  }
  // Wall: active marker
  Rectangle {
    visible: tile.layout === "workspace_wall" && tile.current
    x: 16; y: 0; width: Math.min(48, 0.18 * tile.width); height: 1
    color: rad.accent(0.58 * tile.cardAlpha)
  }

  // Header
  Rectangle {
    visible: tile.headerH > 0
    x: 14; y: tile.headerH; width: tile.width - 28; height: 1
    color: tile.focused ? rad.accent(0.22 * tile.cardAlpha) : tile.owns ? rad.accent(0.12 * tile.cardAlpha) : rad.fg(0.075 * tile.cardAlpha)
  }
  Text {
    visible: tile.headerH > 0
    x: tile.compact ? 10 : 15; y: (tile.headerH - height) / 2
    width: tile.width - x - 10
    elide: Text.ElideRight
    textFormat: Text.PlainText
    // Its slot in this monitor's ten, as on the bar; a visitor keeps its number.
    readonly property int shown: Geo.blockOf(tile.ws) === tile.frame.block ? Geo.slotOf(tile.ws) : tile.ws
    text: tile.isCreate ? "+" : (shown < 10 ? "0" : "") + shown
    color: tile.focused || tile.owns ? rad.accentLit(1) : rad.fg(1)
    opacity: tile.detail * (tile.focused ? 1 : tile.owns ? 0.96 : 0.82)
    font.family: rad.font
    font.pixelSize: rad.fontPx(tile.compact ? 11 : 14)
  }

  // Empty: crosshair, and CREATE on the create card.
  Item {
    visible: tile.empty
    readonly property real size: tile.focused ? 42 : tile.compact ? 20 : 30
    readonly property real cy: tile.headerH + (tile.height - tile.headerH) * 0.45
    readonly property color c: tile.isCreate ? rad.accentLit(0.58 * tile.detail) : rad.fg(0.16 * tile.detail)
    Rectangle { x: tile.width / 2 - parent.size / 2; y: parent.cy; width: parent.size; height: 1; color: parent.c }
    Rectangle { x: tile.width / 2; y: parent.cy - parent.size / 2; width: 1; height: parent.size; color: parent.c }
    Text {
      visible: tile.isCreate && !tile.compact
      x: 0; y: parent.cy + parent.size / 2 + 8; width: tile.width; height: 24
      horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
      textFormat: Text.PlainText
      text: rad.t("tile.create")
      color: rad.accentLit(0.88 * tile.detail)
      font.family: rad.font
      font.pixelSize: rad.fontPx(9)
    }
  }

  // Windows
  Repeater {
    model: tile.blade ? tile.windows.slice(0, 1) : tile.windows
    Item {
      id: win
      required property var modelData
      readonly property var raw: tile.winRects[modelData.key] || ({ x: 0, y: 0, w: 0, h: 0 })
      readonly property bool selected: tile.frame.hasSelection && rad.sel.kind === "window" && rad.sel.key === modelData.key
      readonly property real s: selected ? tile.selE : 0
      readonly property var r: tile.blade ? Geo.inset(tile.box, 3) : Geo.scaled(raw, Geo.lerp(1, 1.018, s), -3 * s)
      readonly property bool dragged: rad.dragKey === modelData.key
      readonly property real a: dragged ? tile.cardAlpha * Geo.lerp(1, 0.16, rad.liftP) : tile.cardAlpha
      x: r.x - tile.box.x
      y: r.y - tile.box.y
      width: Math.max(0, r.w)
      height: Math.max(0, r.h)

      // Vacated slot outline while dragging (Wall).
      Rectangle {
        visible: win.dragged && tile.layout === "workspace_wall"
        anchors.fill: parent
        radius: rad.radius(14)
        color: "transparent"
        border.width: 1
        border.color: rad.accent(0.34 * rad.liftP)
      }

      Item {
        anchors.fill: parent
        visible: !tile.blade
        Rectangle {
          visible: rad.effects && win.selected
          x: -6; y: -6; width: win.width + 12; height: win.height + 12
          radius: rad.radius(20)
          color: rad.accent(0.055 * win.s * win.a)
        }
        Rectangle {
          visible: rad.effects
          x: 3; y: 5 + 2 * win.s; width: win.width; height: win.height
          radius: rad.radius(16)
          color: rad.shadow(win.a * (win.selected ? 0.52 : 0.34))
        }
        Rectangle {
          anchors.fill: parent
          radius: rad.radius(14)
          color: rad.surf(win.selected ? 0.25 : 0.19, 0.82 * win.a, win.selected ? 0.18 * win.s : 0.055)
        }
      }

      // Texture: blade, thumbnail, card with footer, or the label alone.
      readonly property int kind: tile.blade ? 0 : (tile.thumbnail && !tile.compact && height > 28) ? 1 : (!tile.compact && height > 88) ? 2 : 3
      Rectangle {
        visible: win.kind <= 2
        x: win.kind === 0 ? 0 : win.kind === 1 ? 5 : 7
        y: x
        width: win.kind === 0 ? win.width : win.width - 2 * x
        height: win.kind === 2 ? win.height - 28 * rad.expansion - 10 : (win.kind === 0 ? win.height : win.height - 2 * x)
        radius: win.kind === 0 ? rad.radius(1) : rad.radius(12)
        color: rad.surf(0.08, (win.kind === 0 ? 0.90 : 0.92) * win.a)
        Preview {
          anchors.fill: parent
          radius: parent.radius
          window: win.modelData
          opacity: win.kind === 0 ? 0.82 * win.a : win.a
          // Only the large card and the selected window stay live, unless
          // Live previews is All.
          live: rad.shown && (rad.liveAll || tile.focused || win.selected)
        }
      }
      Text {
        visible: win.kind === 2
        x: 11; y: win.height - 20 * rad.expansion
        textFormat: Text.PlainText
        text: Theme.appGlyph(win.modelData.appClass)
        color: rad.accent(1)
        opacity: tile.detail * (win.selected ? 1 : 0.70)
        font.family: rad.font
        font.pixelSize: rad.fontPx(11)
      }
      Text {
        visible: win.kind >= 2
        x: win.kind === 2 ? 32 * rad.expansion : tile.compact ? 8 : 12
        y: win.kind === 2 ? win.height - 21 * rad.expansion : tile.compact ? 5 : 8
        width: Math.max(1, win.width - x - 10)
        elide: Text.ElideRight
        textFormat: Text.PlainText
        text: Theme.windowLabel(win.modelData)
        color: rad.fg(1)
        opacity: tile.detail * (win.selected ? 1 : win.kind === 2 ? 0.78 : 0.76)
        font.family: rad.font
        font.pixelSize: rad.fontPx(tile.compact && win.kind === 3 ? 9 : 12)
      }

      // Selected
      Rectangle {
        visible: win.selected && !tile.blade
        anchors.fill: parent
        radius: rad.radius(14)
        color: "transparent"
        border.width: 1
        border.color: rad.accentLit(Geo.lerp(0.22, 0.66, tile.selE))
      }
      Rectangle {
        visible: win.selected && !tile.blade
        x: 12; y: 0; width: Math.min(72, 0.34 * win.width); height: 1
        color: rad.accentLit(0.78 * tile.selE)
      }
      SignalLock {
        visible: win.selected && !tile.blade
        anchors.fill: parent
        p: rad.selP
        color: rad.accentLit(1)
        alpha: win.a
      }
      LabelBadge {
        anchors.centerIn: parent
        radiant: tile.radiant
        label: rad.labels[win.modelData.key] || ""
      }
    }
  }

  // Workspace lock and drop target
  SignalLock {
    visible: tile.wsSel || tile.drop > 0
    anchors.fill: parent
    p: tile.drop > 0 ? tile.drop : rad.selP
    color: rad.accentLit(1)
    alpha: tile.cardAlpha
  }
  Item {
    anchors.fill: parent
    visible: tile.drop > 0
    Rectangle {
      x: -2; y: -2; width: tile.width + 4; height: tile.height + 4
      radius: tile.round + 2
      color: "transparent"
      border.width: 2
      border.color: rad.accentLit(Geo.lerp(0.20, 0.86, tile.drop))
    }
    Rectangle {
      x: 7; y: 7; width: tile.width - 14; height: tile.height - 14
      radius: Math.max(0, tile.round - 7)
      color: "transparent"
      border.width: 1
      border.color: rad.accentLit(0.26 * tile.drop)
    }
    Item {
      visible: tile.width > 142 && tile.height > 96
      x: (tile.width - width) / 2; y: tile.height - height - 12 + 10 * (1 - tile.drop)
      width: Math.min(tile.width - 16, 118 * rad.expansion); height: 24 * rad.expansion
      Rectangle { visible: rad.effects; x: 2; y: 3; width: parent.width; height: parent.height; radius: rad.radius(10); color: rad.shadow(0.50 * tile.drop) }
      Rectangle {
        anchors.fill: parent
        radius: rad.radius(10)
        color: rad.surf(0.10, 0.94 * tile.drop, 0.22)
        border.width: 1
        border.color: rad.accent(0.44 * tile.drop)
      }
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        width: parent.width - 8; horizontalAlignment: Text.AlignHCenter; fontSizeMode: Text.HorizontalFit
        text: tile.isCreate ? rad.t("drop.new") : rad.t("drop.move")
        color: rad.accentLit(1)
        opacity: tile.drop
        font.family: rad.font
        font.pixelSize: rad.fontPx(9)
      }
    }
  }
}
