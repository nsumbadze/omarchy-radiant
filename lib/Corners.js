.pragma library

// Hot corner: open Radiant when the pointer rests in a chosen screen corner.
// Pure parts, tested under node (test/corners.test.mjs); the windows and the
// timing are in components/HotCorner.qml.

var CORNERS = ["top_left", "top_right", "bottom_left", "bottom_right"]
// The corner window, in logical pixels: as small as a pointer pushed into
// the corner can still land on.
var SIZE = 2
// Still in the corner after the rest: a little room for a hand that drifts.
var DWELL = 6
// The pointer has to leave this far before the corner works again.
var REARM = 32

function isCorner(corner) { return CORNERS.indexOf(corner) !== -1 }

// Layer-shell anchors for a corner.
function anchors(corner) {
  var c = String(corner)
  return { top: c.indexOf("top_") === 0, bottom: c.indexOf("bottom_") === 0, left: /_left$/.test(c), right: /_right$/.test(c) }
}

// The corner square of `size` on a monitor { x, y, w, h }, in global logical
// coordinates as Hyprland reports the cursor.
function zone(mon, corner, size) {
  var a = anchors(corner)
  return { x: a.left ? mon.x : mon.x + mon.w - size, y: a.top ? mon.y : mon.y + mon.h - size, w: size, h: size }
}

function inside(r, x, y) { return x >= r.x && y >= r.y && x < r.x + r.w && y < r.y + r.h }

function monitorAt(mons, x, y) {
  for (var i = 0; i < mons.length; i++) if (inside(mons[i], x, y)) return mons[i]
  return null
}

// What a look at the pointer means, within `size` of the corner of the
// monitor it is on:
//   "fire"  in the corner and no fullscreen window has focus
//   "hold"  in the corner, but a fullscreen window has focus
//   "away"  not in the corner
// cursor: { x, y } from `hyprctl cursorpos -j`; active: `hyprctl activewindow
// -j` (fullscreen 1 is maximized, 2 fullscreen, 3 both); mons: parsed monitors.
function decide(cursor, active, mons, corner, size) {
  if (!cursor || !isCorner(corner)) return "away"
  var x = Number(cursor.x), y = Number(cursor.y)
  if (!isFinite(x) || !isFinite(y)) return "away"
  var mon = monitorAt(mons || [], x, y)
  if (!mon || !inside(zone(mon, corner, size), x, y)) return "away"
  return active && Number(active.fullscreen) >= 2 ? "hold" : "fire"
}

// `hyprctl -j --batch` output: its JSON values one after another, parsed;
// one that does not parse is null.
function splitJson(text) {
  var s = String(text || "")
  var out = []
  var depth = 0, start = -1, quoted = false, escaped = false
  for (var i = 0; i < s.length && out.length < 16; i++) {
    var c = s.charAt(i)
    if (quoted) {
      if (escaped) escaped = false
      else if (c === "\\") escaped = true
      else if (c === "\"") quoted = false
      continue
    }
    if (c === "\"") { if (depth > 0) quoted = true; continue }
    if (c === "{" || c === "[") { if (depth++ === 0) start = i }
    else if ((c === "}" || c === "]") && depth > 0 && --depth === 0) {
      var v = null
      try { v = JSON.parse(s.slice(start, i + 1)) } catch (e) { v = null }
      out.push(v)
    }
  }
  return out
}
