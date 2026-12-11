import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// One workspace in the shelf, drawn as a small copy of the monitor with its
// windows where they are. Click to show it on the stage; drop a window on it
// to send the window there.
Item {
  id: card

  property int workspace: 1
  property var monitor: null
  property var windows: []
  property bool viewed: false
  property bool current: false
  property bool dropping: false
  property real cardHeight: 120

  signal picked()

  readonly property real aspect: monitor && monitor.h > 0 ? monitor.w / monitor.h : 16 / 9
  readonly property real k: monitor && monitor.w > 0 ? width / monitor.w : 0.1

  width: Math.round(cardHeight * aspect)
  height: cardHeight + label.height + Style.space(6)

  scale: dropping ? 1.06 : 1
  Behavior on scale { NumberAnimation { duration: Style.duration(120); easing.type: Easing.OutCubic } }

  function toplevelFor(address) {
    var want = String(address).replace(/^0x/, "")
    var list = Hyprland.toplevels.values
    for (var i = 0; i < list.length; i++) {
      if (String(list[i].address).replace(/^0x/, "") === want) return list[i]
    }
    return null
  }

  Rectangle {
    id: screen
    width: parent.width
    height: card.cardHeight
    radius: Style.cornerRadius
    clip: true
    color: Commons.Util.alpha(Commons.Color.foreground, card.viewed ? 0.1 : 0.05)
    border.width: card.viewed || card.dropping ? Math.max(2, Style.space(2)) : 1
    border.color: card.dropping || card.viewed ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.foreground, mouse.containsMouse ? 0.45 : 0.18)

    Repeater {
      model: card.windows
      delegate: Item {
        required property var modelData
        x: (modelData.x - card.monitor.x) * card.k
        y: (modelData.y - card.monitor.y) * card.k
        width: Math.max(4, modelData.w * card.k)
        height: Math.max(4, modelData.h * card.k)

        Rectangle {
          anchors.fill: parent
          radius: Math.max(1, Style.cornerRadius / 2)
          color: Commons.Util.alpha(Commons.Color.foreground, 0.08)
          border.width: 1
          border.color: Commons.Util.alpha(Commons.Color.foreground, 0.15)
        }
        ScreencopyView {
          id: mini
          anchors.fill: parent
          readonly property var toplevel: card.toplevelFor(parent.modelData.address)
          captureSource: toplevel ? toplevel.wayland : null
          live: false
          paintCursor: false
        }
        IconImage {
          anchors.centerIn: parent
          visible: !mini.hasContent
          implicitSize: Math.min(parent.width, parent.height) * 0.45
          source: {
            var cls = parent.modelData.appClass
            var entry = cls ? DesktopEntries.heuristicLookup(cls) : null
            return Quickshell.iconPath((entry && entry.icon) || cls.toLowerCase(), "application-x-executable")
          }
        }
      }
    }

    Text {
      anchors.centerIn: parent
      visible: card.windows.length === 0
      textFormat: Text.PlainText
      text: "+"
      color: Commons.Util.alpha(Commons.Color.foreground, 0.35)
      font.family: Style.font.family
      font.pixelSize: Style.font.display
    }
  }

  Row {
    id: label
    anchors { top: screen.bottom; topMargin: Style.space(6); horizontalCenter: parent.horizontalCenter }
    spacing: Style.space(5)
    Rectangle {
      anchors.verticalCenter: parent.verticalCenter
      visible: card.current
      width: Style.space(6); height: width; radius: width / 2
      color: Commons.Color.accent
    }
    Text {
      textFormat: Text.PlainText
      text: String(card.workspace)
      color: card.viewed ? Commons.Color.accent : Commons.Util.alpha(Commons.Color.foreground, 0.6)
      font.family: Style.font.family
      font.pixelSize: Style.font.body
      font.bold: card.viewed
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    cursorShape: Qt.PointingHandCursor
    onClicked: card.picked()
  }
}
