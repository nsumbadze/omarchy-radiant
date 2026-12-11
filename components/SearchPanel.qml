import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// Find: apps, then windows, then workspaces, in hypr-radiant's search panel.
Item {
  id: search

  property var radiant: null
  readonly property var rad: radiant || Stub.radiant
  readonly property var list: rad.results
  readonly property var g: Geo.searchPanel(width, height, list.length)
  readonly property real a: rad.openP
  readonly property int start: Math.max(0, Math.min(rad.searchIndex - g.capacity + 1, list.length - g.capacity))
  readonly property var shownRows: list.slice(start, start + g.capacity)

  function rowColors(selected) {
    return selected ? rad.accent(0.18) : Qt.rgba(0.092, 0.099, 0.125, 0.82 * a)
  }

  // Dim behind it; a press outside the panel leaves find.
  Rectangle {
    anchors.fill: parent
    color: rad.bg((rad.layout === "stage" ? 0.58 : 0.72) * search.a)
    MouseArea {
      anchors.fill: parent
      hoverEnabled: true
      onPressed: rad.endSearch()
    }
  }

  Item {
    x: search.g.panel.x; y: search.g.panel.y
    width: search.g.panel.w; height: search.g.panel.h

    Rectangle {
      visible: rad.effects
      x: 8; y: 12; width: parent.width; height: parent.height
      radius: rad.radius(24)
      color: rad.shadow(search.a)
    }
    Rectangle {
      anchors.fill: parent
      radius: rad.radius(24)
      color: Qt.tint(Qt.rgba(0.058, 0.063, 0.082, 0.97 * search.a), rad.bg(0.34 * search.a))
      border.width: 1
      border.color: rad.selBorder(0.62)
      MouseArea { anchors.fill: parent; hoverEnabled: true }
    }

    // Input
    Rectangle {
      x: search.g.input.x - search.g.panel.x; y: search.g.input.y - search.g.panel.y
      width: search.g.input.w; height: search.g.input.h
      radius: rad.radius(12)
      color: Qt.tint(Qt.rgba(0.108, 0.115, 0.144, 0.98), rad.bg(0.28))

      Text {
        id: prompt
        x: 16; anchors.verticalCenter: parent.verticalCenter
        textFormat: Text.PlainText
        text: ">"
        color: rad.accent(1)
        font.family: rad.font; font.pixelSize: 14
      }
      Text {
        x: prompt.x + prompt.width + 10; anchors.verticalCenter: parent.verticalCenter
        width: Math.max(1, parent.width - 106 - x)
        elide: Text.ElideLeft
        textFormat: Text.PlainText
        text: (rad.query.length ? rad.query : rad.t("search.placeholder")) + "_"
        color: rad.fg(rad.query.length ? 1 : 0.38)
        font.family: rad.font; font.pixelSize: 14
      }
      Text {
        x: parent.width - 84; y: 17
        textFormat: Text.PlainText
        text: rad.t("search.found").arg((search.list.length < 10 ? "0" : "") + Math.min(99, search.list.length))
        color: rad.fg(0.50)
        font.family: rad.font; font.pixelSize: 11
      }
    }

    // Rows
    Repeater {
      model: search.shownRows
      Item {
        id: row
        required property var modelData
        required property int index
        readonly property int at: search.start + index
        readonly property bool selected: at === rad.searchIndex
        x: search.g.input.x - search.g.panel.x
        y: search.g.resultsY - search.g.panel.y + index * (search.g.rowH + search.g.rowGap)
        width: search.g.input.w
        height: search.g.rowH

        Rectangle { anchors.fill: parent; radius: rad.radius(12); color: search.rowColors(row.selected) }
        Rectangle {
          visible: row.selected
          x: 0; y: 10; width: 4; height: row.height - 20; radius: 2
          color: rad.accent(1)
        }
        Text {
          x: 18; y: 8
          textFormat: Text.PlainText
          text: row.modelData.kind === "app" ? "APP" : row.modelData.kind === "window" ? "WIN" : "WS"
          color: row.selected ? rad.accent(0.94) : rad.fg(0.48)
          font.family: rad.font; font.pixelSize: 9
        }
        Text {
          x: 18; y: 25
          textFormat: Text.PlainText
          text: row.modelData.kind === "workspace" ? "#" + row.modelData.workspace : Theme.appGlyph(row.modelData.window ? row.modelData.window.appClass : "")
          color: row.selected ? rad.accent(1) : rad.fg(0.72)
          font.family: rad.font; font.pixelSize: 14
        }
        Rectangle {
          x: 58; y: 10; width: 1; height: row.height - 20
          color: row.selected ? rad.accent(0.42) : rad.fg(0.11)
        }
        Text {
          x: 76; y: 8; width: Math.max(1, row.width - 184)
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: row.modelData.label
          color: rad.fg(row.selected ? 1 : 0.88)
          font.family: rad.font; font.pixelSize: 14
        }
        Text {
          x: 76; y: 31; width: Math.max(1, row.width - 184)
          elide: Text.ElideRight
          textFormat: Text.PlainText
          text: row.modelData.kind === "app" ? rad.tn("search.appContext", row.modelData.count).arg(row.modelData.count)
            : row.modelData.kind === "window" ? rad.t("search.windowContext").arg(row.modelData.app).arg(row.modelData.window.workspace)
            : rad.t("search.workspaceContext")
          color: rad.fg(row.selected ? 0.58 : 0.42)
          font.family: rad.font; font.pixelSize: 11
        }
        Text {
          x: row.width - 78; y: 22
          textFormat: Text.PlainText
          text: row.modelData.kind === "app" ? "OPEN" : row.modelData.kind === "window" ? "FOCUS" : "SWITCH"
          color: row.selected ? rad.accent(0.88) : rad.fg(0.28)
          font.family: rad.font; font.pixelSize: 9
        }
        MouseArea {
          anchors.fill: parent
          hoverEnabled: true
          cursorShape: Qt.PointingHandCursor
          onContainsMouseChanged: if (containsMouse) rad.searchIndex = row.at
          onClicked: rad.activateResult(row.modelData)
        }
      }
    }

    // Nothing found
    Item {
      visible: search.list.length === 0
      x: search.g.input.x - search.g.panel.x; y: search.g.resultsY - search.g.panel.y
      width: search.g.input.w; height: 64
      Rectangle { anchors.fill: parent; radius: rad.radius(12); color: search.rowColors(false) }
      Rectangle { x: 0; y: 12; width: 3; height: parent.height - 24; color: rad.accent(0.42) }
      Text {
        x: 18; y: 12
        textFormat: Text.PlainText
        text: rad.t("search.none")
        color: rad.accent(0.78)
        font.family: rad.font; font.pixelSize: 14
      }
      Text {
        x: 18; y: 37
        textFormat: Text.PlainText
        text: rad.t("search.noneHint")
        color: rad.fg(0.48)
        font.family: rad.font; font.pixelSize: 11
      }
    }

    Text {
      x: 28; y: parent.height - 24
      textFormat: Text.PlainText
      text: rad.t("search.footer")
      color: rad.fg(0.48)
      font.family: rad.font; font.pixelSize: 11
    }
  }
}
