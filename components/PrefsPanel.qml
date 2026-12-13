import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Stub.js" as Stub

// Preferences (Ctrl+,): square-cornered panel with accent brackets, one row
// per setting, saved as soon as it changes, as in hypr-radiant.
Item {
  id: prefs

  property var radiant: null
  readonly property var rad: radiant || Stub.radiant
  readonly property var rows: rad.prefRows
  readonly property var g: Geo.prefsPanel(width, height, rows.length, rad.expansion)
  readonly property real a: rad.openP
  readonly property var focusedRow: rad.prefsFocus < rows.length ? rows[rad.prefsFocus] : null

  function isActive(row, value) {
    var v = rad.prefs[row.key]
    if (row.key === "workspace_view" && v === "config") return value === rad.layout
    return v === value
  }

  // Track motion in screen coordinates. Resizing the panel under a still
  // pointer must not move keyboard focus to another preference.
  HoverHandler { id: pointer }
  readonly property point cursor: pointer.point.position
  onCursorChanged: {
    if (!visible || !pointer.hovered) return
    for (var i = 0; i <= rows.length; i++) {
      var r = i < rows.length ? g.rows[i] : g.app
      if (i === rows.length && rad.layout !== "stage") break
      if (cursor.x >= r.x && cursor.x < r.x + r.w && cursor.y >= r.y && cursor.y < r.y + r.h) {
        rad.prefsFocus = i
        break
      }
    }
  }

  readonly property string status: {
    var row = focusedRow
    if (!row || (row.key !== "font_percent" && row.key !== "chrome" && row.key !== "shelf" && row.key !== "window_navigation")) return ""
    var follows = rad.prefs[row.key] === (row.key === "font_percent" ? "0" : "config")
    if (row.key === "chrome" && rad.eff.chrome === "native" && !rad.ch.desktop)
      return rad.t(follows ? "prefs.nativeUnavailableConfig" : "prefs.nativeUnavailableSaved")
    return rad.t(follows ? "prefs.followsConfig" : "prefs.overridesConfig")
  }
  readonly property string chromeLine: {
    if (!focusedRow || focusedRow.key !== "chrome") return ""
    var kind = rad.eff.chrome === "radiant" ? rad.t("prefs.styleRadiant")
      : rad.eff.chrome === "native" ? (rad.ch.desktop ? rad.t("prefs.styleDesktop") : rad.t("prefs.styleFallback"))
      : rad.t("prefs.styleFixed")
    var corners = rad.ch.rounding < 0 ? rad.t("prefs.rounded") : rad.ch.rounding === 0 ? rad.t("prefs.square") : rad.t("prefs.cornersPx").arg(rad.ch.rounding)
    var borders = rad.ch.border < 0 ? rad.t("prefs.accentBorders") : rad.t("prefs.bordersPx").arg(rad.ch.border)
    return kind + ": " + corners + ", " + borders + "; " + (rad.effects ? rad.t("prefs.effectsOn") : rad.t("prefs.effectsOff"))
  }

  component Label: Text {
    property real boxW: 100
    property real boxH: 30
    property int base: 11
    width: boxW
    height: boxH
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    wrapMode: Text.WordWrap
    maximumLineCount: 2
    fontSizeMode: Text.Fit
    minimumPixelSize: 7
    textFormat: Text.PlainText
    font.family: rad.font
    font.pixelSize: rad.fontPx(base)
  }

  Rectangle {
    anchors.fill: parent
    color: rad.bg(0.58 * prefs.a)
    MouseArea { anchors.fill: parent; hoverEnabled: true; onPressed: rad.togglePrefs() }
  }

  Item {
    id: panel
    x: prefs.g.panel.x; y: prefs.g.panel.y
    width: prefs.g.panel.w; height: prefs.g.panel.h
    opacity: prefs.a

    Rectangle {
      anchors.fill: parent
      color: rad.surf(0, 0.985)
      border.width: 1
      border.color: rad.fg(0.24)
      MouseArea { anchors.fill: parent; hoverEnabled: true }
    }
    // Accent brackets
    Rectangle { x: 0; y: 0; width: 64; height: 2; color: rad.accent(0.94) }
    Rectangle { x: 0; y: 0; width: 2; height: 28; color: rad.accent(0.94) }
    Rectangle { x: panel.width - 64; y: panel.height - 2; width: 64; height: 2; color: rad.accent(0.64) }
    Rectangle { x: panel.width - 2; y: panel.height - 28; width: 2; height: 28; color: rad.accent(0.64) }

    // Status
    Text {
      visible: prefs.status !== ""
      x: 22; y: 10; width: panel.width - 76
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: prefs.status
      color: rad.fg(0.78)
      font.family: rad.font; font.pixelSize: rad.fontPx(9)
    }
    Text {
      visible: prefs.chromeLine !== ""
      x: 22; y: 26 * rad.expansion; width: panel.width - 76
      elide: Text.ElideRight
      textFormat: Text.PlainText
      text: prefs.chromeLine
      color: rad.accent(0.90)
      font.family: rad.font; font.pixelSize: rad.fontPx(9)
    }

    // Close
    Rectangle {
      x: prefs.g.close.x - prefs.g.panel.x; y: prefs.g.close.y - prefs.g.panel.y
      width: 24; height: 24
      color: closeMouse.containsMouse ? rad.fg(0.08) : "transparent"
      border.width: 1
      border.color: rad.fg(closeMouse.containsMouse ? 0.25 : 0.40)
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: "X"
        color: closeMouse.containsMouse ? rad.accent(1) : rad.fg(0.72)
        font.family: rad.font; font.pixelSize: rad.fontPx(11)
      }
      MouseArea { id: closeMouse; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rad.togglePrefs() }
    }

    // Rows
    Repeater {
      model: prefs.rows
      Item {
        id: row
        required property var modelData
        required property int index
        readonly property var box: prefs.g.rows[index] || { x: 0, y: 0, w: 0, h: 0 }
        readonly property bool focused: rad.prefsFocus === index
        readonly property real s: prefs.g.s
        readonly property real optX: prefs.g.labelW
        readonly property real optW: width - optX
        x: box.x - prefs.g.panel.x; y: box.y - prefs.g.panel.y
        width: box.w; height: box.h

        Rectangle {
          anchors.fill: parent
          color: row.focused ? rad.fg(0.08) : "transparent"
          border.width: row.focused ? 1 : 0
          border.color: rad.fg(0.25)
        }
        Label {
          x: 4; y: 0; boxW: prefs.g.labelW - 8; boxH: row.height
          text: rad.t("prefs.row." + row.modelData.key)
          color: row.focused ? rad.accent(1) : rad.fg(0.58)
        }

        // Options
        Repeater {
          model: row.modelData.theme ? [] : row.modelData.values
          Rectangle {
            id: opt
            required property string modelData
            required property int index
            readonly property int n: row.modelData.values.length
            readonly property real w: (row.optW - 6 * (n - 1)) / n
            readonly property bool active: prefs.isActive(row.modelData, modelData)
            x: row.optX + index * (w + 6); y: 8 * row.s
            width: w; height: row.height - 16 * row.s
            color: active ? rad.fg(0.18) : "transparent"
            border.width: 1
            border.color: rad.fg(active && row.focused ? 0.30 : 0.40)
            Label {
              x: 4; boxW: opt.width - 8; boxH: opt.height
              text: row.modelData.names[opt.index]
              color: opt.active ? rad.accent(1) : rad.fg(0.72)
            }
            MouseArea {
              anchors.fill: parent
              hoverEnabled: true
              cursorShape: Qt.PointingHandCursor
              onClicked: { rad.prefsFocus = row.index; rad.setPref(row.modelData.key, opt.modelData) }
            }
          }
        }

        // THEME: < [name + swatches] >
        Item {
          visible: !!row.modelData.theme
          readonly property real areaW: Math.min(row.optW, 480 * rad.expansion)
          x: row.width - areaW; y: 8 * row.s
          width: areaW; height: row.height - 16 * row.s

          Rectangle {
            width: 42; height: parent.height
            color: "transparent"; border.width: 1; border.color: rad.fg(0.36)
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: "<"; color: rad.fg(0.76); font.family: rad.font; font.pixelSize: rad.fontPx(11) }
            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rad.stepPref(row.index, -1) }
          }
          Rectangle {
            x: 48; width: parent.width - 96; height: parent.height
            color: rad.fg(row.focused ? 0.15 : 0.08)
            border.width: 1; border.color: rad.fg(row.focused ? 0.30 : 0.20)
            Text {
              x: 12; anchors.verticalCenter: parent.verticalCenter
              width: parent.width - 80
              elide: Text.ElideRight
              textFormat: Text.PlainText
              text: {
                var slug = rad.prefs.native_theme
                if (!slug || slug === "auto") return rad.t("prefs.themeCurrent")
                for (var i = 0; i < rad.themes.length; i++) if (rad.themes[i].slug === slug) return rad.themes[i].name.toUpperCase()
                return slug.toUpperCase()
              }
              color: row.focused ? rad.accent(1) : rad.fg(0.78)
              font.family: rad.font; font.pixelSize: rad.fontPx(11)
            }
            Row {
              anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter
              spacing: 4
              Rectangle { width: 14; height: 8; radius: 1; color: rad.q(rad.pal.background); opacity: 0.94 }
              Rectangle { width: 14; height: 8; radius: 1; color: rad.q(rad.pal.foreground); opacity: 0.94 }
              Rectangle { width: 14; height: 8; radius: 1; color: rad.q(rad.pal.accent); opacity: 0.94 }
            }
          }
          Rectangle {
            x: parent.width - 42; width: 42; height: parent.height
            color: "transparent"; border.width: 1; border.color: rad.fg(0.36)
            Text { anchors.centerIn: parent; textFormat: Text.PlainText; text: ">"; color: rad.fg(0.76); font.family: rad.font; font.pixelSize: rad.fontPx(11) }
            MouseArea { anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: rad.stepPref(row.index, 1) }
          }
        }
      }
    }

    // APP WINDOWS
    Rectangle {
      readonly property bool focused: rad.prefsFocus === prefs.rows.length
      visible: rad.layout === "stage"
      x: prefs.g.app.x - prefs.g.panel.x; y: prefs.g.app.y - prefs.g.panel.y
      width: prefs.g.app.w; height: prefs.g.app.h
      color: focused ? rad.fg(0.08) : "transparent"
      border.width: 1
      border.color: rad.fg(focused ? 0.25 : 0.40)
      Text {
        anchors.centerIn: parent
        textFormat: Text.PlainText
        text: rad.t("prefs.appWindows")
        color: parent.focused ? rad.accent(1) : rad.fg(0.72)
        font.family: rad.font; font.pixelSize: rad.fontPx(11)
      }
      MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: rad.openApp()
      }
    }
  }
}
