.pragma library

// Where each window goes in the overview, kept apart from the QML so it can
// be tested under node (test/expose.test.mjs). Same idea as hypr-radiant's
// Stage view (https://github.com/nsumbadze/hypr-radiant): windows keep their
// rough reading order, rows are balanced, and the biggest scale that fits wins.

// windows: [{ key, x, y, w, h }] in monitor pixels.
// area: { w, h }. Returns { key: { x, y, w, h, scale } } in area pixels.
function layout(windows, area, options) {
  var opts = options || {}
  var gap = opts.gap === undefined ? 24 : opts.gap
  var label = opts.label === undefined ? 28 : opts.label
  var maxScale = opts.maxScale === undefined ? 0.85 : opts.maxScale
  var n = windows.length
  var out = {}
  if (n === 0 || area.w <= 0 || area.h <= 0) return out

  // Reading order: top to bottom by centre, left to right within a row.
  var ordered = windows.slice().sort(function(a, b) {
    return (a.y + a.h / 2) - (b.y + b.h / 2) || (a.x + a.w / 2) - (b.x + b.w / 2)
  })

  var best = null
  for (var r = 1; r <= n; r++) {
    var rows = split(ordered, r)
    var scale = maxScale
    var heights = 0
    for (var i = 0; i < rows.length; i++) {
      var width = 0
      var tallest = 0
      for (var j = 0; j < rows[i].length; j++) {
        width += Math.max(1, rows[i][j].w)
        tallest = Math.max(tallest, rows[i][j].h)
      }
      scale = Math.min(scale, (area.w - gap * (rows[i].length - 1)) / width)
      heights += tallest
    }
    scale = Math.min(scale, (area.h - gap * (rows.length - 1) - label * rows.length) / Math.max(1, heights))
    if (!best || scale > best.scale + 1e-6) best = { rows: rows, scale: scale }
  }

  var s = Math.max(0.02, best.scale)
  var total = 0
  var rowHeights = []
  for (var a = 0; a < best.rows.length; a++) {
    var h = 0
    for (var b = 0; b < best.rows[a].length; b++) h = Math.max(h, best.rows[a][b].h * s)
    rowHeights.push(h)
    total += h + label
  }
  total += gap * (best.rows.length - 1)

  var y = (area.h - total) / 2
  for (var c = 0; c < best.rows.length; c++) {
    var row = best.rows[c]
    var rowWidth = gap * (row.length - 1)
    for (var d = 0; d < row.length; d++) rowWidth += row[d].w * s
    var x = (area.w - rowWidth) / 2
    for (var e = 0; e < row.length; e++) {
      var win = row[e]
      out[win.key] = {
        x: Math.round(x),
        y: Math.round(y + (rowHeights[c] - win.h * s) / 2),
        w: Math.round(win.w * s),
        h: Math.round(win.h * s),
        scale: s
      }
      x += win.w * s + gap
    }
    y += rowHeights[c] + label + gap
  }
  return out
}

// `ordered` cut into r rows as evenly as possible, each sorted left to right.
function split(ordered, r) {
  var rows = []
  var per = Math.ceil(ordered.length / r)
  for (var i = 0; i < ordered.length; i += per) {
    rows.push(ordered.slice(i, i + per).sort(function(a, b) { return (a.x + a.w / 2) - (b.x + b.w / 2) }))
  }
  return rows
}

// The card the arrow keys go to from `from`: the nearest one whose centre is
// that way, preferring the same row or column.
function neighbour(rects, from, dx, dy) {
  var a = rects[from]
  if (!a) return from
  var ax = a.x + a.w / 2
  var ay = a.y + a.h / 2
  var best = null
  for (var key in rects) {
    if (key === from) continue
    var b = rects[key]
    var mx = b.x + b.w / 2 - ax
    var my = b.y + b.h / 2 - ay
    var ahead = dx !== 0 ? mx * dx : my * dy
    var aside = Math.abs(dx !== 0 ? my : mx)
    if (ahead <= 1) continue
    var cost = ahead + aside * 2
    if (!best || cost < best.cost) best = { key: key, cost: cost }
  }
  return best ? best.key : from
}

// Windows whose title or app matches every word typed, best first: app
// names that start with the query, then titles that contain it.
function search(windows, query) {
  var words = String(query || "").toLowerCase().split(/\s+/).filter(function(w) { return w.length })
  if (!words.length) return windows.slice()
  var scored = []
  for (var i = 0; i < windows.length; i++) {
    var w = windows[i]
    var app = String(w.appClass || "").toLowerCase()
    var title = String(w.title || "").toLowerCase()
    var hay = app + " " + title
    var ok = true
    for (var j = 0; j < words.length; j++) if (hay.indexOf(words[j]) === -1) { ok = false; break }
    if (!ok) continue
    var score = app.indexOf(words[0]) === 0 ? 0 : app.indexOf(words[0]) !== -1 ? 1 : 2
    scored.push({ w: w, score: score, order: i })
  }
  scored.sort(function(a, b) { return a.score - b.score || a.order - b.order })
  return scored.map(function(s) { return s.w })
}

// `hyprctl clients -j` -> the windows the overview shows, checked and bounded.
function parseClients(json) {
  var list = []
  try { list = JSON.parse(json) } catch (e) { return [] }
  if (!Array.isArray(list)) return []
  var out = []
  for (var i = 0; i < list.length && out.length < 200; i++) {
    var c = list[i]
    if (!c || !c.mapped || c.hidden) continue
    var address = String(c.address || "")
    if (!/^0x[0-9a-f]+$/i.test(address)) continue
    var ws = c.workspace || {}
    var wsId = Number(ws.id)
    // Special workspaces (scratchpads) have negative ids; leave them out.
    if (!(wsId >= 1)) continue
    out.push({
      key: address,
      address: address,
      x: Number(c.at && c.at[0]) || 0,
      y: Number(c.at && c.at[1]) || 0,
      w: Math.max(1, Number(c.size && c.size[0]) || 1),
      h: Math.max(1, Number(c.size && c.size[1]) || 1),
      workspace: wsId,
      monitor: Number(c.monitor),
      appClass: String(c.class || c.initialClass || "").slice(0, 80),
      title: String(c.title || "").slice(0, 200),
      floating: !!c.floating,
      fullscreen: Number(c.fullscreen) || 0,
      focus: Number(c.focusHistoryID) || 0
    })
  }
  return out
}

// Lua for a Hyprland dispatch against one window, address checked.
function target(address) {
  var a = String(address || "")
  if (!/^0x[0-9a-f]+$/i.test(a)) throw new Error("bad address: " + a)
  return "window = \"address:" + a + "\""
}

function focusLua(address) {
  return "hl.dsp.focus({ " + target(address) + " })"
}

function closeLua(address) {
  return "hl.dsp.window.close({ " + target(address) + " })"
}

function moveLua(address, workspace) {
  var ws = Number(workspace)
  if (!(ws >= 1 && ws <= 99 && Math.floor(ws) === ws)) throw new Error("bad workspace: " + workspace)
  return "hl.dsp.window.move({ workspace = \"" + ws + "\", follow = false, " + target(address) + " })"
}

function workspaceLua(workspace) {
  var ws = Number(workspace)
  if (!(ws >= 1 && ws <= 99 && Math.floor(ws) === ws)) throw new Error("bad workspace: " + workspace)
  return "hl.dsp.focus({ workspace = \"" + ws + "\" })"
}
