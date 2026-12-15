import QtQuick
import qs.Commons
import "../lib/Stub.js" as Stub

// The key hints along the bottom: rises 14 px into place when the pointer
// reaches the bottom edge.
Item {
  id: dock

  property var radiant: null
  property real frameW: 0
  property real frameH: 0
  property real progress: 0

  readonly property var rad: radiant || Stub.radiant
  readonly property real dockAlpha: rad.openP * progress
  readonly property var hints: {
    var list = [
      { keys: rad.vim ? "←→/hl" : "←→", action: rad.t("hint.workspace") },
      { keys: rad.vim ? "↑↓/kj" : "↑↓", action: rad.t("hint.window") }
    ]
    if (rad.tabCycles) {
      list.push({ keys: "tab", action: rad.t("hint.nextWindow") })
      if (rad.layout === "stage") list.push({ keys: "ctrl+tab", action: rad.t("hint.arrangement") })
    } else if (rad.layout === "stage") {
      list.push({ keys: "tab", action: rad.t("hint.appsSpatial") })
    }
    if (rad.layout === "stage") list.push({ keys: "`", action: rad.scope === "all" ? rad.t("hint.thisWorkspace") : rad.t("hint.allWorkspaces") })
    list.push({ keys: "space", action: rad.t("hint.quickLook") })
    list.push({ keys: rad.labelKey, action: rad.t("hint.labels") })
    list.push({ keys: "↵", action: rad.t("hint.open") })
    list.push({ keys: "/", action: rad.t("hint.find") })
    list.push({ keys: "ctrl+,", action: rad.t("hint.settings") })
    return list
  }

  width: row.childrenRect.width + 30
  height: row.implicitHeight + 12 * rad.expansion
  x: (frameW - width) / 2
  y: frameH - 34 - height + (1 - progress) * 14
  visible: dockAlpha > 0.001

  Rectangle {
    visible: rad.effects
    x: -3; y: 9; width: dock.width + 6; height: dock.height
    radius: rad.radius(19)
    color: rad.shadow(0.40 * dock.dockAlpha)
  }
  Rectangle {
    visible: rad.effects
    x: 3; y: 5; width: dock.width - 6; height: dock.height
    radius: rad.radius(13)
    color: rad.shadow(0.55 * dock.dockAlpha)
  }
  Rectangle {
    anchors.fill: parent
    radius: rad.radius(13)
    color: rad.surf(0.10, 0.72 * 0.90 * dock.dockAlpha)
    border.width: 1
    border.color: rad.accentLit(0.55 * 0.55 * dock.dockAlpha)
  }

  Flow {
    id: row
    x: 15
    anchors.verticalCenter: parent.verticalCenter
    width: Math.max(1, dock.frameW - 94)
    spacing: 15
    Repeater {
      model: dock.hints
      Row {
        required property var modelData
        spacing: 6
        Text {
          textFormat: Text.PlainText
          text: modelData.keys
          color: rad.accentLit(0.96 * dock.dockAlpha)
          font.family: rad.font
          font.pixelSize: rad.fontPx(11)
        }
        Text {
          textFormat: Text.PlainText
          text: modelData.action
          color: rad.fg(0.58 * dock.dockAlpha)
          font.family: rad.font
          font.pixelSize: rad.fontPx(11)
        }
      }
    }
  }
}
