import QtQuick
import "../lib/Theme.js" as Theme

// hypr-radiant's selection mark on a card: while the selection animates, a
// line sweeps down and a packet runs clockwise round the edge; then four
// corner brackets close in from 104.5% and stay. Size this item to the card.
Item {
  id: lock

  property real p: 1
  property color color: "white"
  property real alpha: 1

  readonly property real strength: Math.sin(Math.PI * Math.max(0, Math.min(1, p)))
  readonly property real settled: Theme.smoothstep(p)

  // ---- sweep, packet and trace, only while animating
  Item {
    anchors.fill: parent
    visible: lock.strength > 0.001

    readonly property real i: Math.min(12, lock.width * 0.08, lock.height * 0.08)
    readonly property real th: Math.max(1, Math.min(3, lock.height * 0.018))
    readonly property real lineY: i + (lock.height - 2 * i - th) * Math.max(0, Math.min(1, lock.p))
    readonly property real lineW: Math.max(0, lock.width - 2 * i)

    Rectangle {
      x: parent.i; y: parent.lineY; width: parent.lineW; height: parent.th; radius: 1
      color: lock.color
      opacity: 0.28 * lock.strength * lock.alpha
    }
    Rectangle {
      readonly property real segW: Math.max(18, Math.min(88, 0.28 * parent.lineW))
      x: parent.i + (parent.lineW - segW) / 2; y: parent.lineY; width: segW; height: parent.th; radius: 1
      color: lock.color
      opacity: 0.86 * lock.strength * lock.alpha
    }

    // Trace box around which the packet runs.
    Item {
      id: trace
      readonly property real s: 1.035 + (1 - 1.035) * lock.settled
      width: lock.width * s
      height: lock.height * s
      x: (lock.width - width) / 2
      y: (lock.height - height) / 2

      Rectangle {
        anchors.fill: parent
        radius: 4
        color: "transparent"
        border.width: 1
        border.color: lock.color
        opacity: 0.10 * lock.strength * lock.alpha
      }

      Rectangle {
        readonly property real pp: Math.max(0, Math.min(0.9999, lock.p))
        readonly property int side: Math.min(3, Math.floor(pp * 4))
        readonly property real phase: pp * 4 - side
        readonly property real hw: Math.max(12, Math.min(58, 0.16 * trace.width))
        readonly property real vh: Math.max(10, Math.min(42, 0.16 * trace.height))
        width: side % 2 === 0 ? hw : 2
        height: side % 2 === 0 ? 2 : vh
        x: side === 0 ? (trace.width - hw) * phase
          : side === 1 ? trace.width - 2
          : side === 2 ? (trace.width - hw) * (1 - phase)
          : 0
        y: side === 0 ? 0
          : side === 1 ? (trace.height - vh) * phase
          : side === 2 ? trace.height - 2
          : (trace.height - vh) * (1 - phase)
        radius: 1
        color: lock.color
        opacity: 0.92 * lock.strength * lock.alpha
      }
    }
  }

  // ---- corner locks
  Item {
    id: corners
    readonly property real s: 1.045 + (1 - 1.045) * lock.settled
    readonly property real len: Math.max(8, Math.min(22, 0.13 * Math.min(lock.width, lock.height)))
    width: lock.width * s
    height: lock.height * s
    x: (lock.width - width) / 2
    y: (lock.height - height) / 2
    opacity: 0.52 * lock.settled * lock.alpha

    Repeater {
      model: 4
      Item {
        required property int index
        readonly property bool isRight: index === 1 || index === 2
        readonly property bool isBottom: index >= 2
        x: isRight ? corners.width - 5 - corners.len : 5
        y: isBottom ? corners.height - 5 - corners.len : 5
        width: corners.len
        height: corners.len
        Rectangle { x: 0; y: parent.isBottom ? parent.height - 2 : 0; width: parent.width; height: 2; radius: 1; color: lock.color }
        Rectangle { x: parent.isRight ? parent.width - 2 : 0; y: 0; width: 2; height: parent.height; radius: 1; color: lock.color }
      }
    }
  }
}
