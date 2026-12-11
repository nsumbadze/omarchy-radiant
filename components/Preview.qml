import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets

// A window's live picture, cover-fitted (filled and cropped) into this item
// and clipped to `radius`, as hypr-radiant draws its textures.
ClippingRectangle {
  id: preview

  property var window: null
  property bool live: false
  property color fallback: "transparent"

  color: fallback

  readonly property var toplevel: {
    if (!window) return null
    var want = String(window.address).replace(/^0x/, "")
    var list = Hyprland.toplevels.values
    for (var i = 0; i < list.length; i++) {
      if (String(list[i].address).replace(/^0x/, "") === want) return list[i]
    }
    return null
  }
  readonly property real aspect: window ? Math.max(1, window.w) / Math.max(1, window.h) : 16 / 9
  readonly property bool wide: width / Math.max(1, height) < aspect

  Timer { id: warm; interval: 600; running: true }
  onVisibleChanged: if (visible) warm.restart()

  ScreencopyView {
    id: shot
    anchors.centerIn: parent
    width: preview.wide ? preview.height * preview.aspect : preview.width
    height: preview.wide ? preview.height : preview.width / preview.aspect
    captureSource: preview.toplevel ? preview.toplevel.wayland : null
    // Not live: stream briefly (hidden windows send an empty first frame),
    // then keep the picture.
    live: (preview.live || warm.running) && preview.visible && preview.width > 2
    paintCursor: false
  }

  IconImage {
    anchors.centerIn: parent
    visible: !shot.hasContent && preview.width > 24
    implicitSize: Math.min(preview.width, preview.height) * 0.3
    source: {
      var cls = preview.window ? preview.window.appClass : ""
      var entry = cls ? DesktopEntries.heuristicLookup(cls) : null
      return Quickshell.iconPath((entry && entry.icon) || String(cls).toLowerCase(), "application-x-executable")
    }
  }
}
