.pragma library

// Layout math ported from hypr-radiant's src/overview/WorkspaceWallLayout.cpp,
// OverlayGeometry.cpp, SearchPanelGeometry.cpp and PreferencesPanelGeometry.cpp.
// Pure functions of sizes and window lists, tested under node
// (test/geometry.test.mjs). Rects are { x, y, w, h } in monitor pixels.

function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
function centered(avail, size) { return Math.max(0, (avail - size) / 2) }
function inset(r, d) { return { x: r.x + d, y: r.y + d, w: Math.max(0, r.w - 2 * d), h: Math.max(0, r.h - 2 * d) } }
function lerp(a, b, t) { return a + (b - a) * t }
function lerpRect(a, b, t) { return { x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t), w: lerp(a.w, b.w, t), h: lerp(a.h, b.h, t) } }

function scaled(r, s, dy) {
  var w = r.w * s, h = r.h * s
  return { x: r.x - (w - r.w) / 2, y: r.y - (h - r.h) / 2 + (dy || 0), w: w, h: h }
}

function contains(r, x, y) {
  return r && r.w > 0 && r.h > 0 && x >= r.x && y >= r.y && x < r.x + r.w && y < r.y + r.h
}

// Largest size of `aspect` in (aw, ah).
function fit(aspect, aw, ah) {
  var w = aw, h = w / aspect
  if (h > ah) { h = ah; w = h * aspect }
  return { w: w, h: h }
}

function fitted(win, slot, fill) {
  var s = fit(Math.max(1, win.w) / Math.max(1, win.h), Math.max(1, slot.w * fill), Math.max(1, slot.h * fill))
  return { x: slot.x + centered(slot.w, s.w), y: slot.y + centered(slot.h, s.h), w: s.w, h: s.h }
}

function grid(count) {
  var columns = Math.max(1, Math.ceil(Math.sqrt(count)))
  return { columns: columns, rows: Math.max(1, Math.ceil(count / columns)) }
}

// Uniform scale of `child` from `source` into `target`, letterboxed.
function remap(child, source, target) {
  if (!source || source.w <= 0 || source.h <= 0) return child
  var s = Math.min(target.w / source.w, target.h / source.h)
  var ox = target.x + (target.w - source.w * s) / 2
  var oy = target.y + (target.h - source.h * s) / 2
  return { x: ox + (child.x - source.x) * s, y: oy + (child.y - source.y) * s, w: child.w * s, h: child.h * s }
}

// Proportional (non-uniform) remap, for cards whose aspect is the monitor's.
function remapRect(child, source, target) {
  if (!source || source.w <= 0 || source.h <= 0) return child
  return {
    x: target.x + (child.x - source.x) * target.w / source.w,
    y: target.y + (child.y - source.y) * target.h / source.h,
    w: child.w * target.w / source.w,
    h: child.h * target.h / source.h
  }
}

// FNV-1a, then a mixer: 0..1 noise from a window's stable id and a salt.
function hash(text) {
  var h = 0x811c9dc5
  var s = String(text)
  for (var i = 0; i < s.length; i++) {
    h ^= s.charCodeAt(i)
    h = Math.imul(h, 0x01000193)
  }
  return h >>> 0
}

function noise(seed, salt) {
  var v = (seed ^ Math.imul(salt, 0x9e3779b1)) >>> 0
  v = Math.imul(v ^ (v >>> 16), 0x85ebca6b)
  v = Math.imul(v ^ (v >>> 13), 0xc2b2ae35)
  v = (v ^ (v >>> 16)) >>> 0
  return (v & 0xffff) / 65535
}

// ------------------------------------------------------------ workspaces

// Omarchy gives every monitor its own ten workspaces: the first monitor's
// block is 1-10, the next one's 11-20, and so on, and Super + 3 goes to the
// third of the focused monitor's own. A monitor's cards are its own block's
// workspaces; ones from another block sitting on it (their monitor is
// unplugged) follow as guests, as in Omarchy's bar.
var SLOTS = 10

function blockOf(id) { return Math.floor((id - 1) / SLOTS) }
function slotOf(id) { return (id - 1) % SLOTS + 1 }

// A lid change can move a workspace to another monitor. Keep its slot
// stable, and distinguish visitors when the same slot appears twice.
function workspaceLabel(id, block, ids) {
  var slot = slotOf(id)
  var label = (slot < 10 ? "0" : "") + slot
  if (blockOf(id) !== block && ids.some(function(other) { return other !== id && slotOf(other) === slot }))
    return label + " · " + (blockOf(id) + 1)
  return label
}

function sortNum(list) { return list.sort(function(a, b) { return a - b }) }

//   workspaces: [{ id, monitor }] (monitor = name), all of them.
function split(monitorName, workspaces, activeId, block) {
  var own = {}, guests = {}, taken = {}
  for (var i = 0; i < workspaces.length; i++) {
    var ws = workspaces[i]
    if (!(ws.id > 0)) continue
    taken[ws.id] = true
    var here = !ws.monitor || ws.monitor === monitorName
    if (blockOf(ws.id) === block) { if (here) own[ws.id] = true }
    else if (here) guests[ws.id] = true
  }
  if (activeId > 0) { taken[activeId] = true; if (blockOf(activeId) === block) own[activeId] = true; else guests[activeId] = true }
  return { own: own, guests: guests, taken: taken, base: block * SLOTS }
}

function highest(set, base) {
  var hi = base
  for (var k in set) hi = Math.max(hi, Number(k))
  return hi
}

// The first workspace after the highest of the block's own that nothing
// uses, or -1 when the block is full.
function createIn(parts) {
  for (var id = highest(parts.own, parts.base) + 1; id <= parts.base + SLOTS; id++) if (!parts.taken[id]) return id
  return -1
}

function result(own, guests, create) {
  if (create > 0) own[create] = true
  return { ids: sortNum(Object.keys(own).map(Number)).concat(sortNum(Object.keys(guests).map(Number))), create: create }
}

// The shelf: the block's workspaces up to its highest in use (the gaps too,
// unless another monitor has them), the guests, and a create slot.
function shelfIds(monitorName, workspaces, activeId, block) {
  var parts = split(monitorName, workspaces, activeId, block || 0)
  var own = parts.own
  for (var id = parts.base + 1; id <= highest(own, parts.base); id++) if (!parts.taken[id] || own[id]) own[id] = true
  return result(own, parts.guests, createIn(parts))
}

// Carousel and Ribbon: no gap filling.
function sequenceIds(monitorName, workspaces, activeId, block) {
  var parts = split(monitorName, workspaces, activeId, block || 0)
  return result(parts.own, parts.guests, createIn(parts))
}

// Wall: the block's first six, or up to its highest in use, and the guests.
// No create card.
function wallIds(monitorName, workspaces, activeId, block) {
  var parts = split(monitorName, workspaces, activeId, block || 0)
  var own = {}
  var top = Math.min(parts.base + SLOTS, Math.max(parts.base + 6, highest(parts.own, parts.base)))
  for (var id = parts.base + 1; id <= top; id++) own[id] = true
  return result(own, parts.guests, -1)
}

// ------------------------------------------------------------------ stage

// The Stage frame for a W x H monitor with `n` shelf cards, previewing
// card `previewIndex`.
function stageFrame(W, H, n, previewIndex) {
  var edgePad = clamp(W * 0.0125, 16, 32)
  var topPad = clamp(H * 0.022, 16, 32)
  var gap = clamp(W * 0.00625, 8, 14)
  var cardH = clamp(H * 0.145, 96, 168)
  var cardW = cardH * W / Math.max(1, H)
  var railH = cardH + 24
  var totalW = n * cardW + Math.max(0, n - 1) * gap
  var railW = Math.min(Math.max(1, W - edgePad * 2), totalW + 24)
  var railX = centered(W, railW)
  var left = railX + 12, right = railX + railW - 12
  var cardsX = totalW <= railW - 24 ? left + centered(railW - 24, totalW)
    : clamp(W / 2 - cardW / 2 - previewIndex * (cardW + gap), right - totalW, left)
  var cards = []
  for (var i = 0; i < n; i++) cards.push({ x: cardsX + i * (cardW + gap), y: topPad + 12, w: cardW, h: cardH })

  var side = clamp(W * 0.033, 24, 72)
  var stageTop = topPad + railH + clamp(H * 0.042, 28, 48)
  var bottomPad = clamp(H * 0.065, 48, 72)
  var stage = { x: side, y: Math.min(stageTop, H), w: Math.max(0, W - side * 2), h: Math.max(0, H - stageTop - bottomPad) }
  var cInset = Math.min(24, W * 0.025)
  var bottom = stage.y + stage.h
  var cy = Math.min(bottom, topPad + 70)
  var collapsed = { x: cInset, y: cy, w: Math.max(0, W - 2 * cInset), h: Math.max(0, bottom - cy) }
  return {
    rail: { x: railX, y: topPad, w: railW, h: railH },
    cards: cards, cardW: cardW, cardH: cardH,
    overflowLeft: cardsX < left - 0.5,
    overflowRight: cardsX + totalW > right + 0.5,
    stage: stage, collapsed: collapsed, topPad: topPad
  }
}

// Stage order: real y, then x, then stable id.
function stageOrder(windows) {
  return windows.slice().sort(function(a, b) {
    return a.y - b.y || a.x - b.x || (String(a.stableId) < String(b.stableId) ? -1 : 1)
  })
}

// Window rects in stage coordinates for an arrangement:
// "spatial" | "grouped" | "deck" | "uniform" (App Exposé).
function arrange(mode, windows, stage, W, H, scale) {
  var out = {}
  var n = windows.length
  if (!n || stage.w <= 0 || stage.h <= 0) return out
  if (mode === "grouped") return grouped(windows, stage, W)
  if (mode === "uniform") return uniform(windows, stage, W)
  var list = stageOrder(windows)
  if (mode === "deck") return deck(list, stage, W)
  var g = grid(n)
  var content = inset(stage, clamp(Math.min(stage.w, stage.h) * 0.035, 18, 40))
  var gap = clamp(W * 0.014, 18, 28)
  var label = H >= 400 ? 8 + 26 * Math.max(1, scale || 1) : 0
  var cellW = Math.max(1, (content.w - gap * (g.columns - 1)) / g.columns)
  var cellH = Math.max(1, (content.h - gap * (g.rows - 1)) / g.rows)
  for (var i = 0; i < n; i++) {
    var win = list[i]
    var row = Math.floor(i / g.columns), column = i % g.columns
    var inRow = Math.min(g.columns, n - row * g.columns)
    var rowX = content.x + centered(content.w, inRow * cellW + (inRow - 1) * gap)
    var cell = { x: rowX + column * (cellW + gap), y: content.y + row * (cellH + gap), w: cellW, h: cellH }
    var seed = hash(win.stableId || win.key)
    var density = n === 1 ? 0.8 : 0.8 + noise(seed, 0x51a7) * 0.14
    var usable = Math.max(1, cellH - label)
    var s = fit(Math.max(1, win.w) / Math.max(1, win.h), Math.max(1, cellW * density), Math.max(1, usable * density))
    var freeX = Math.max(0, cellW - s.w), freeY = Math.max(0, usable - s.h)
    var wave = ((i + seed) % 2 === 0 ? -1 : 1) * Math.min(12, freeY * 0.24)
    out[win.key] = {
      x: clamp(cell.x + centered(cellW, s.w) + (noise(seed, 0x8d31) - 0.5) * freeX * 0.72, cell.x, Math.max(cell.x, cell.x + cellW - s.w)),
      y: clamp(cell.y + centered(usable, s.h) + (noise(seed, 0xc247) - 0.5) * freeY * 0.62 + wave, cell.y, Math.max(cell.y, cell.y + usable - s.h)),
      w: s.w, h: s.h
    }
  }
  return out
}

function byClass(windows) {
  return windows.slice().sort(function(a, b) {
    var ca = String(a.appClass), cb = String(b.appClass)
    return ca < cb ? -1 : ca > cb ? 1 : a.workspace - b.workspace || (String(a.stableId) < String(b.stableId) ? -1 : 1)
  })
}

function grouped(windows, stage, W) {
  var out = {}
  var list = byClass(windows)
  var groups = []
  for (var i = 0; i < list.length; i++) {
    if (!groups.length || groups[groups.length - 1][0].appClass !== list[i].appClass) groups.push([])
    groups[groups.length - 1].push(list[i])
  }
  var g = grid(groups.length)
  var gap = clamp(W * 0.030, 52, 104)
  var cw = Math.max(1, (stage.w - gap * (g.columns - 1)) / g.columns)
  var chh = Math.max(1, (stage.h - gap * (g.rows - 1)) / g.rows)
  var wgap = clamp(W * 0.0035, 6, 12)
  for (var k = 0; k < groups.length; k++) {
    var cell = { x: stage.x + (k % g.columns) * (cw + gap), y: stage.y + Math.floor(k / g.columns) * (chh + gap), w: cw, h: chh }
    var inner = grid(groups[k].length)
    var sw = Math.max(1, (cell.w - wgap * (inner.columns - 1)) / inner.columns)
    var sh = Math.max(1, (cell.h - wgap * (inner.rows - 1)) / inner.rows)
    for (var j = 0; j < groups[k].length; j++) {
      var slot = { x: cell.x + (j % inner.columns) * (sw + wgap), y: cell.y + Math.floor(j / inner.columns) * (sh + wgap), w: sw, h: sh }
      out[groups[k][j].key] = fitted(groups[k][j], slot, 0.96)
    }
  }
  return out
}

function deck(list, stage, W) {
  var out = {}
  var content = inset(stage, clamp(Math.min(stage.w, stage.h) * 0.025, 14, 28))
  if (list.length === 1) { out[list[0].key] = fitted(list[0], content, 0.88); return out }
  var gap = clamp(W * 0.010, 14, 22)
  var heroW = Math.max(1, content.w * 0.60)
  out[list[0].key] = fitted(list[0], { x: content.x, y: content.y, w: heroW, h: content.h }, 0.96)
  var g = grid(list.length - 1)
  var sideX = content.x + heroW + gap
  var sideW = Math.max(1, content.w - heroW - gap)
  var sw = Math.max(1, (sideW - gap * (g.columns - 1)) / g.columns)
  var sh = Math.max(1, (content.h - gap * (g.rows - 1)) / g.rows)
  for (var i = 1; i < list.length; i++) {
    var k = i - 1
    out[list[i].key] = fitted(list[i], { x: sideX + (k % g.columns) * (sw + gap), y: content.y + Math.floor(k / g.columns) * (sh + gap), w: sw, h: sh }, 0.94)
  }
  return out
}

function uniform(windows, stage, W) {
  var out = {}
  var list = byClass(windows)
  var g = grid(list.length)
  var gap = clamp(W * 0.012, 14, 24)
  var cw = Math.max(1, (stage.w - gap * (g.columns - 1)) / g.columns)
  var chh = Math.max(1, (stage.h - gap * (g.rows - 1)) / g.rows)
  for (var i = 0; i < list.length; i++) {
    var cell = { x: stage.x + (i % g.columns) * (cw + gap), y: stage.y + Math.floor(i / g.columns) * (chh + gap), w: cw, h: chh }
    var s = fit(Math.max(1, list[i].w) / Math.max(1, list[i].h), cw * 0.985, chh * 0.96)
    out[list[i].key] = { x: cell.x + centered(cw, s.w), y: cell.y + centered(chh, s.h), w: s.w, h: s.h }
  }
  return out
}

// All workspaces: the monitor's windows by workspace, in `order` (the shelf's
// ids; others after, by id), each workspace's in stage order.
function byWorkspace(windows, order) {
  var ids = order || []
  function rank(ws) { var i = ids.indexOf(ws); return i === -1 ? 100000 + ws : i }
  return windows.slice().sort(function(a, b) {
    return rank(a.workspace) - rank(b.workspace) || a.y - b.y || a.x - b.x || (String(a.stableId) < String(b.stableId) ? -1 : 1)
  })
}

// All workspaces on the Stage: one cell per workspace in a grid, a header
// strip on top of each, its windows in a grid below.
//   -> { rects: { key: rect }, cells: [{ ws, rect, header }] }
function workspaceGroups(windows, stage, W, scale, order) {
  var out = { rects: {}, cells: [] }
  if (!windows.length || stage.w <= 0 || stage.h <= 0) return out
  var list = byWorkspace(windows, order)
  var groups = []
  for (var i = 0; i < list.length; i++) {
    if (!groups.length || groups[groups.length - 1].ws !== list[i].workspace) groups.push({ ws: list[i].workspace, windows: [] })
    groups[groups.length - 1].windows.push(list[i])
  }
  var g = grid(groups.length)
  var gap = clamp(W * 0.018, 24, 56)
  var e = Math.max(1, scale || 1)
  var header = 28 * e, label = 8 + 26 * e
  var cw = Math.max(1, (stage.w - gap * (g.columns - 1)) / g.columns)
  var chh = Math.max(1, (stage.h - gap * (g.rows - 1)) / g.rows)
  var wgap = clamp(W * 0.005, 8, 14)
  for (var k = 0; k < groups.length; k++) {
    var row = Math.floor(k / g.columns), column = k % g.columns
    var inRow = Math.min(g.columns, groups.length - row * g.columns)
    var rowX = stage.x + centered(stage.w, inRow * cw + (inRow - 1) * gap)
    var cell = { x: rowX + column * (cw + gap), y: stage.y + row * (chh + gap), w: cw, h: chh }
    var body = { x: cell.x, y: cell.y + header, w: cell.w, h: Math.max(1, cell.h - header) }
    out.cells.push({ ws: groups[k].ws, rect: cell, header: { x: cell.x, y: cell.y, w: cell.w, h: header } })
    var inner = grid(groups[k].windows.length)
    var sw = Math.max(1, (body.w - wgap * (inner.columns - 1)) / inner.columns)
    var sh = Math.max(1, (body.h - wgap * (inner.rows - 1)) / inner.rows)
    for (var j = 0; j < groups[k].windows.length; j++) {
      // Room under each window for its title pill.
      var slot = { x: body.x + (j % inner.columns) * (sw + wgap), y: body.y + Math.floor(j / inner.columns) * (sh + wgap), w: sw, h: Math.max(1, sh - label) }
      out.rects[groups[k].windows[j].key] = fitted(groups[k].windows[j], slot, 0.94)
    }
  }
  return out
}

// Title pill under a stage card, clamped into the displayed stage.
function titlePill(card, displayed, labelLength, scale) {
  var e = Math.max(1, scale || 1)
  var upper = Math.max(1, Math.min(380 * e, displayed.w - 24))
  var lower = Math.min(136, upper)
  var w = clamp((104 + 6.2 * labelLength) * e, lower, upper)
  return {
    x: clamp(card.x + centered(card.w, w), displayed.x, Math.max(displayed.x, displayed.x + displayed.w - w)),
    y: Math.min(card.y + card.h + 8, displayed.y + displayed.h - 26 * e),
    w: w, h: 26 * e
  }
}

// Quick Look: the window enlarged in the middle of a W x H monitor, room left
// for its title underneath, never larger than the window itself.
function quickLook(win, W, H, scale) {
  var e = Math.max(1, scale || 1)
  var padX = clamp(W * 0.06, 24, 120), padY = clamp(H * 0.06, 24, 96)
  var label = 38 * e
  var aw = Math.max(1, W - 2 * padX), ah = Math.max(1, H - 2 * padY - label)
  var ww = Math.max(1, win.w), wh = Math.max(1, win.h)
  var s = fit(ww / wh, Math.min(aw, ww), Math.min(ah, wh))
  return { x: centered(W, s.w), y: padY + centered(ah, s.h), w: s.w, h: s.h }
}

// Close hotspot, in layout coordinates; null for small cards.
function closeSpot(rect) {
  if (rect.w < 96 || rect.h < 96) return null
  return { x: rect.x + rect.w - 8 - 22, y: rect.y + 8, w: 22, h: 22 }
}

// ------------------------------------------------------------- other layouts

// Wall: monitor-aspect cards in a sqrt grid; windows in a uniform grid
// inside each card below a title rail.
function wall(W, H, ids, spacing) {
  var sp = clamp(Number(spacing) || 1, 0.5, 2)
  var pad = 112 * sp, gap = 24 * sp
  var g = grid(ids.length)
  var gw = Math.max(1, W - pad * 2), gh = Math.max(1, H - pad * 2)
  var cellW = Math.max(0, gw - gap * (g.columns - 1)) / g.columns
  var cellH = Math.max(0, gh - gap * (g.rows - 1)) / g.rows
  var s = fit(Math.max(0.2, W / Math.max(1, H)), cellW, cellH)
  var packedW = s.w * g.columns + gap * (g.columns - 1)
  var packedH = s.h * g.rows + gap * (g.rows - 1)
  var x0 = pad + centered(gw, packedW), y0 = pad + centered(gh, packedH)
  var cards = {}
  for (var i = 0; i < ids.length; i++) {
    cards[ids[i]] = { x: x0 + (i % g.columns) * (s.w + gap), y: y0 + Math.floor(i / g.columns) * (s.h + gap), w: s.w, h: s.h }
  }
  return { cards: cards, windowGap: 10 * sp, windowInset: 22 * sp }
}

// Windows inside a wall card: uniform grid below the title rail.
function wallWindows(card, windows, windowGap, windowInset) {
  var out = {}
  var list = windows.slice().sort(function(a, b) { return String(a.stableId) < String(b.stableId) ? -1 : 1 })
  if (!list.length) return out
  var rail = clamp(card.h * 0.12, 24, 38)
  var inner = inset(card, windowInset)
  inner = { x: inner.x, y: inner.y + rail, w: inner.w, h: Math.max(1, inner.h - rail) }
  var g = grid(list.length)
  var w = Math.max(1, (inner.w - windowGap * (g.columns - 1)) / g.columns)
  var h = Math.max(1, (inner.h - windowGap * (g.rows - 1)) / g.rows)
  for (var i = 0; i < list.length; i++) {
    out[list[i].key] = { x: inner.x + (i % g.columns) * (w + windowGap), y: inner.y + Math.floor(i / g.columns) * (h + windowGap), w: w, h: h }
  }
  return out
}

// Carousel: the previewed workspace as a hero, the rest stacked left/right.
function carousel(W, H, ids, heroId) {
  var aspect = W / Math.max(1, H)
  var heroH = Math.min(0.60 * H, 0.58 * W / aspect)
  var heroW = heroH * aspect
  var hero = { x: (W - heroW) / 2, y: (H - heroH) / 2, w: heroW, h: heroH }
  var at = Math.max(0, ids.indexOf(heroId))
  var before = ids.slice(0, at), after = ids.slice(at + 1)
  var maxSide = Math.max(1, before.length, after.length)
  var edgePad = clamp(0.035 * W, 28, 68)
  var colGap = clamp(0.010 * W, 12, 20)
  var rowGap = clamp(0.012 * H, 8, 14)
  var sideW = Math.max(1, hero.x - edgePad - colGap)
  var prefW = Math.min(sideW, clamp(0.15 * W, 190, 290))
  var th = Math.min(prefW / aspect, (heroH - (maxSide - 1) * rowGap) / maxSide)
  var tw = th * aspect
  var cards = {}
  cards[ids[at]] = hero
  function column(list, x) {
    var total = list.length * th + Math.max(0, list.length - 1) * rowGap
    var y = hero.y + (heroH - total) / 2
    for (var i = 0; i < list.length; i++) cards[list[i]] = { x: x, y: y + i * (th + rowGap), w: tw, h: th }
  }
  column(before, hero.x - colGap - tw)
  column(after, hero.x + heroW + colGap)
  return { cards: cards, hero: ids[at] }
}

// Ribbon: hero plus overlapping blades.
function ribbon(W, H, ids, heroId) {
  var aspect = W / Math.max(1, H)
  var ref = Math.max(0.42, Math.min(W / 1920, H / 1080))
  var heroW = Math.min(768 * ref, 0.58 * W)
  var heroH = Math.min(heroW / aspect, 475 * ref)
  var hero = { x: (W - heroW) / 2, y: (H - heroH) / 2, w: heroW, h: heroH }
  var bladeW = Math.max(54, 108 * ref)
  var bladeH = Math.min(heroH * 432 / 475, 432 * ref)
  var step = Math.max(38, 78 * ref)
  var heroGap = Math.max(5, 8 * ref)
  var at = Math.max(0, ids.indexOf(heroId))
  var cards = {}
  cards[ids[at]] = hero
  var by = hero.y + (heroH - bladeH) / 2
  for (var k = 0; k < at; k++) {
    var id = ids[at - 1 - k]
    cards[id] = { x: hero.x - heroGap - bladeW - k * step, y: by, w: bladeW, h: bladeH }
  }
  for (var j = at + 1; j < ids.length; j++) {
    cards[ids[j]] = { x: hero.x + heroW + heroGap + (j - at - 1) * step, y: by, w: bladeW, h: bladeH }
  }
  return { cards: cards, hero: ids[at] }
}

// ------------------------------------------------------------- panels

function searchPanel(W, H, count, scale) {
  var e = Math.max(1, scale || 1)
  var panelW = Math.min(680 * e, Math.max(1, W - 48))
  var maxH = Math.min(420 * e, Math.max(1, H - 96))
  var rowH = Math.min(56 * e, 0.4 * maxH)
  var rowGap = Math.min(6, 0.02 * maxH)
  var ins = Math.min(20, (panelW - 1) / 2)
  var inputTop = Math.min(20, 0.08 * maxH)
  var inputH = Math.min(48 * e, maxH - 2 * inputTop)
  var resGap = Math.min(20, 0.06 * maxH)
  var footer = Math.min(40 * e, 0.18 * maxH)
  var fixed = inputTop + inputH + resGap + footer
  var capacity = Math.max(1, Math.min(count, Math.floor((maxH - fixed + rowGap) / (rowH + rowGap)), 6))
  var rowsH = count === 0 ? 72 * e : capacity * rowH + (capacity - 1) * rowGap
  var panelH = Math.min(maxH, Math.max(Math.min(136, maxH), fixed + rowsH))
  var c = centered(H, panelH)
  var panel = { x: centered(W, panelW), y: clamp(0.35 * H - panelH / 2, Math.min(48, c), H - panelH - Math.min(48, c)), w: panelW, h: panelH }
  var input = { x: panel.x + ins, y: panel.y + inputTop, w: panelW - 2 * ins, h: inputH }
  return { panel: panel, input: input, resultsY: input.y + inputH + resGap, rowH: rowH, rowGap: rowGap, capacity: capacity }
}

function prefsPanel(W, H, rows, scale) {
  var e = Math.max(1, scale || 1)
  var header = 46 * e
  var panelW = Math.min(820 * e, Math.max(1, W - 56))
  var prefH = header + 42 + (34 + rows * 60) * e
  var panelH = Math.min(prefH, H - 56)
  var panel = { x: centered(W, panelW), y: centered(H, panelH), w: panelW, h: panelH }
  var s = clamp((panelH - header) / Math.max(1, prefH - header), 0, 1)
  var rowW = panelW - 44
  var out = []
  for (var i = 0; i < rows; i++) out.push({ x: panel.x + 22, y: panel.y + header + i * 60 * e * s, w: rowW, h: (60 * e - 8) * s })
  return {
    panel: panel, rows: out, s: s,
    labelW: Math.min(154 * e, 0.24 * rowW),
    close: { x: panel.x + panelW - 38, y: panel.y + 12, w: 24, h: 24 },
    app: { x: panel.x + 22, y: panel.y + panelH - (22 + 34 * e) * s, w: rowW, h: 34 * e * s }
  }
}

// Dragged card: lifted size around the pointer.
function dragCard(source, px, py, lift) {
  var w = clamp(source.w * 0.58, 180, 320)
  var aspect = source.h > 0 ? source.w / source.h : 16 / 9
  var h = clamp(w / Math.max(0.2, aspect), 100, 220)
  return lerpRect(source, { x: px - w / 2, y: py - h / 2, w: w, h: h }, clamp(lift, 0, 1))
}

function landing(card, ws) {
  if (card.w <= 0 || card.h <= 0 || ws.w <= 0 || ws.h <= 0) return card
  var s = Math.min(1, ws.w * 0.46 / card.w, ws.h * 0.46 / card.h)
  var w = card.w * s, h = card.h * s
  return { x: ws.x + (ws.w - w) / 2, y: ws.y + (ws.h - h) / 2, w: w, h: h }
}

// ------------------------------------------------------------- navigation

function center(r) { return { x: r.x + r.w / 2, y: r.y + r.h / 2 } }

// Nearest rect in direction (dx, dy) by |primary|*1000 + |secondary|;
// wraps to the farthest on the other side when `wrap`.
//   rects: { id: rect }
function nearest(rects, from, dx, dy, wrap) {
  var a = rects[from]
  if (!a) return null
  var ca = center(a)
  var best = null, bestScore = Infinity, far = null, farScore = -Infinity
  for (var id in rects) {
    if (String(id) === String(from)) continue
    var c = center(rects[id])
    var p = dx !== 0 ? (c.x - ca.x) * dx : (c.y - ca.y) * dy
    var q = dx !== 0 ? Math.abs(c.y - ca.y) : Math.abs(c.x - ca.x)
    if (p > 1) {
      var score = p * 1000 + q
      if (score < bestScore) { bestScore = score; best = id }
    } else if (p < -1) {
      var fs = -p * 1000 - q
      if (fs > farScore) { farScore = fs; far = id }
    }
  }
  return best !== null ? best : (wrap ? far : null)
}

// Spatial window move: overlapping row/column first, then distance.
function spatialMove(rects, from, dx, dy) {
  var a = rects[from]
  if (!a) return null
  var ca = center(a)
  var best = null, bestKey = null
  for (var id in rects) {
    if (id === from) continue
    var r = rects[id], c = center(r)
    var p = dx !== 0 ? (c.x - ca.x) * dx : (c.y - ca.y) * dy
    if (p <= 1) continue
    var overlap = dx !== 0 ? (r.y < a.y + a.h && a.y < r.y + r.h) : (r.x < a.x + a.w && a.x < r.x + r.w)
    var d = Math.hypot(c.x - ca.x, c.y - ca.y)
    var key = (overlap ? 0 : 1e9) + d
    if (bestKey === null || key < bestKey) { bestKey = key; best = id }
  }
  return best
}
