import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.Commons
import qs.Commons as Commons

// One window on the stage: a live picture of it, its icon and title, and a
// close button while the pointer is on it. Drag it onto a workspace in the
// shelf to send it there.
Item {
  id: card

  property var window: null
  property real targetX: 0
  property real targetY: 0
  property real targetW: 100
  property real targetH: 100
  property bool selected: false
  property bool showWorkspace: false
  property bool live: true
  readonly property bool hovered: mouse.containsMouse

  signal activated()
  signal closeRequested()
  signal dragStarted()
  signal dragMoved(real sceneX, real sceneY)
  signal dragEnded(real sceneX, real sceneY)

  readonly property bool dragging: mouse.drag.active
  readonly property var toplevel: {
    if (!window) return null
    var want = String(window.address).replace(/^0x/, "")
    var list = Hyprland.toplevels.values
    for (var i = 0; i < list.length; i++) {
      if (String(list[i].address).replace(/^0x/, "") === want) return list[i]
    }
    return null
  }
  readonly property string iconSource: {
    var cls = window ? window.appClass : ""
    var entry = cls ? DesktopEntries.heuristicLookup(cls) : null
    var names = [entry && entry.icon, cls, cls.toLowerCase()]
    for (var i = 0; i < names.length; i++) {
      if (!names[i]) continue
      var path = Quickshell.iconPath(names[i], true)
      if (path) return path
    }
    return Quickshell.iconPath("application-x-executable", true)
  }

  x: targetX
  y: targetY
  width: targetW
  height: targetH
  z: dragging ? 100 : (selected ? 2 : 1)

  Behavior on x { enabled: !card.dragging; NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on y { enabled: !card.dragging; NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on width { NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }
  Behavior on height { NumberAnimation { duration: Style.duration(220); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

  scale: dragging ? 0.6 : 1
  Behavior on scale { NumberAnimation { duration: Style.duration(140); easing.type: Easing.OutCubic } }

  // The picture.
  Rectangle {
    id: frame
    anchors.fill: parent
    radius: Style.cornerRadius
    color: Commons.Util.alpha(Commons.Color.foreground, 0.05)
    clip: true

    ScreencopyView {
      id: shot
      anchors.fill: parent
      captureSource: card.toplevel ? card.toplevel.wayland : null
      live: card.live
      paintCursor: false
    }

    // No picture yet (or none to be had): the app's icon.
    IconImage {
      anchors.centerIn: parent
      visible: !shot.hasContent
      implicitSize: Math.min(parent.width, parent.height) * 0.3
      source: card.iconSource
    }
  }

  Rectangle {
    anchors.fill: parent
    anchors.margins: -Math.max(2, Style.space(3))
    radius: Style.cornerRadius + Style.space(3)
    color: "transparent"
    border.width: Math.max(2, Style.space(3))
    border.color: Commons.Color.accent
    opacity: card.selected ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(100) } }
  }

  // Icon and title underneath.
  Row {
    anchors { top: parent.bottom; topMargin: Style.space(8); horizontalCenter: parent.horizontalCenter }
    width: Math.min(implicitWidth, parent.width + Style.space(40))
    spacing: Style.space(6)
    opacity: card.dragging ? 0 : 1

    IconImage {
      anchors.verticalCenter: parent.verticalCenter
      implicitSize: Style.space(16)
      source: card.iconSource
    }
    Text {
      anchors.verticalCenter: parent.verticalCenter
      width: Math.min(implicitWidth, card.width + Style.space(40) - Style.space(22) - (wsBadge.visible ? wsBadge.width + Style.space(6) : 0))
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: card.window ? (card.window.title || card.window.appClass) : ""
      color: card.selected ? Commons.Color.foreground : Commons.Util.alpha(Commons.Color.foreground, 0.7)
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    Rectangle {
      id: wsBadge
      anchors.verticalCenter: parent.verticalCenter
      visible: card.showWorkspace
      height: Style.space(18)
      width: wsText.implicitWidth + Style.space(10)
      radius: Style.cornerRadius
      color: Commons.Util.alpha(Commons.Color.accent, 0.2)
      Text {
        id: wsText
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: card.window ? String(card.window.workspace) : ""
        color: Commons.Color.accent
        font.family: Style.font.family
        font.pixelSize: Style.font.caption
      }
    }
  }

  MouseArea {
    id: mouse
    anchors.fill: parent
    hoverEnabled: true
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    cursorShape: Qt.PointingHandCursor
    drag.target: card
    drag.threshold: 8

    property bool wasDragged: false
    onPressed: function(event) {
      wasDragged = false
      if (event.button === Qt.MiddleButton) card.closeRequested()
    }
    onPositionChanged: {
      if (!drag.active) return
      if (!wasDragged) { wasDragged = true; card.dragStarted() }
      var p = card.mapToItem(null, card.width / 2, card.height / 2)
      card.dragMoved(p.x, p.y)
    }
    onReleased: function(event) {
      if (event.button !== Qt.LeftButton) return
      if (wasDragged) {
        var p = card.mapToItem(null, card.width / 2, card.height / 2)
        card.dragEnded(p.x, p.y)
        card.x = Qt.binding(function() { return card.targetX })
        card.y = Qt.binding(function() { return card.targetY })
      } else {
        card.activated()
      }
    }
  }

  // Close, while the pointer is on the card.
  Rectangle {
    anchors { top: parent.top; right: parent.right; margins: Style.space(8) }
    width: Style.space(24); height: width; radius: width / 2
    visible: (card.hovered || closeMouse.containsMouse) && !card.dragging
    color: closeMouse.containsMouse ? Commons.Color.urgent : Commons.Util.alpha(Commons.Color.background, 0.85)
    Text {
      anchors.centerIn: parent
      textFormat: Text.PlainText
      text: "\u{F0156}"
      color: Commons.Color.foreground
      font.family: Style.font.family
      font.pixelSize: Style.font.body
    }
    MouseArea {
      id: closeMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: card.closeRequested()
    }
  }
}
