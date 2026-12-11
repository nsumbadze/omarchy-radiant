import QtQuick
import "../lib/Theme.js" as Theme

// One animated value, as hypr-radiant animates everything: linear progress
// through the motion profile's curve, retargeting from wherever it is.
Item {
  id: tween
  visible: false

  property string motion: "config"
  property int duration: 180
  property real from: 0
  property real to: 0
  property real t: 1
  property bool forward: true
  readonly property real value: from + (to - from) * Theme.curve(motion, t, forward)
  readonly property bool running: anim.running

  // Animate to `v` over `ms` (default: duration).
  function go(v, ms) {
    if (v === to && (anim.running || t >= 1)) return
    var start = value
    anim.stop()
    from = start
    to = v
    forward = v >= start
    var d = ms === undefined ? duration : ms
    if (d <= 0) { t = 1; return }
    anim.duration = d
    t = 0
    anim.start()
  }

  // 0 -> 1 from the start.
  function replay(ms) {
    anim.stop()
    from = 0
    to = 1
    forward = true
    var d = ms === undefined ? duration : ms
    if (d <= 0) { t = 1; return }
    anim.duration = d
    t = 0
    anim.start()
  }

  function set(v) {
    anim.stop()
    from = v
    to = v
    t = 1
  }

  NumberAnimation {
    id: anim
    target: tween
    property: "t"
    from: 0
    to: 1
    easing.type: Easing.Linear
  }
}
