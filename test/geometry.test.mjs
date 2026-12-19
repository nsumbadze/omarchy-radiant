// lib/Geometry.js, lib/Theme.js and lib/Prefs.js under node: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const load = (file, names) => new Function(
  readFileSync(new URL("../lib/" + file, import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "") +
  "\nreturn {" + names.join(",") + "}")()
const G = load("Geometry.js", ["shelfIds", "sequenceIds", "wallIds", "blockOf", "slotOf", "workspaceLabel", "stageFrame", "arrange", "remap", "titlePill", "closeSpot", "wall", "wallWindows", "carousel", "ribbon", "searchPanel", "prefsPanel", "nearest", "spatialMove", "dragCard", "landing", "quickLook", "byWorkspace", "workspaceGroups"])
const T = load("Theme.js", ["rgba", "surface", "curve", "duration", "appGlyph", "appLabel", "parseColorsToml", "chrome", "themeName"])
const P = load("Prefs.js", ["parsePrefs", "serializePrefs", "mergePrefs", "parseConfig", "effective", "visibleRows", "step", "ROWS"])

const overlaps = (a, b) => a.x < b.x + b.w - 0.01 && b.x < a.x + a.w - 0.01 && a.y < b.y + b.h - 0.01 && b.y < a.y + a.h - 0.01
const near = (a, b, e = 0.1) => Math.abs(a - b) < e

test("lid changes preserve slot labels even while monitor ownership changes", () => {
  const ids = [15, 16, 17, 18, 19, 20]
  for (const block of [1, 0, 1]) {
    assert.deepEqual(ids.map(id => G.workspaceLabel(id, block, ids)), ["05", "06", "07", "08", "09", "10"])
  }
  assert.notEqual(G.workspaceLabel(5, 0, [5, 15]), G.workspaceLabel(15, 0, [5, 15]))
})

test("one monitor: gaps filled, a create slot after the highest", () => {
  const ws = [{ id: 1, monitor: "DP-1" }, { id: 4, monitor: "DP-1" }]
  assert.deepEqual(G.shelfIds("DP-1", ws, 1, 0), { ids: [1, 2, 3, 4, 5], create: 5 })
  assert.deepEqual(G.sequenceIds("DP-1", ws, 1, 0), { ids: [1, 4, 5], create: 5 })
  assert.deepEqual(G.wallIds("DP-1", ws, 1, 0).ids, [1, 2, 3, 4, 5, 6])
})

test("each monitor shows its own block of ten, labelled by slot", () => {
  // Omarchy: DP-1 owns 1-10, HDMI-A-2 owns 11-20.
  const ws = [{ id: 1, monitor: "DP-1" }, { id: 3, monitor: "DP-1" }, { id: 11, monitor: "HDMI-A-2" }, { id: 13, monitor: "HDMI-A-2" }]
  assert.deepEqual(G.shelfIds("HDMI-A-2", ws, 11, 1), { ids: [11, 12, 13, 14], create: 14 })
  assert.deepEqual(G.sequenceIds("HDMI-A-2", ws, 11, 1), { ids: [11, 13, 14], create: 14 })
  assert.deepEqual(G.wallIds("HDMI-A-2", ws, 11, 1).ids, [11, 12, 13, 14, 15, 16])
  assert.ok(!G.shelfIds("HDMI-A-2", ws, 11, 1).ids.some(id => id < 11))
  assert.equal(G.slotOf(13), 3)
  assert.equal(G.blockOf(13), 1)
})

test("workspaces from another block sitting on a monitor come after its own", () => {
  // DP-1's monitor was unplugged: its workspace 2 now sits on HDMI-A-2.
  const ws = [{ id: 2, monitor: "HDMI-A-2" }, { id: 11, monitor: "HDMI-A-2" }]
  assert.deepEqual(G.sequenceIds("HDMI-A-2", ws, 11, 1), { ids: [11, 12, 2], create: 12 })
})

test("a full block has no create slot", () => {
  const ws = Array.from({ length: 10 }, (_, i) => ({ id: i + 1, monitor: "DP-1" }))
  assert.equal(G.shelfIds("DP-1", ws, 1, 0).create, -1)
})

test("stage frame matches hypr-radiant at 1920x1080", () => {
  const f = G.stageFrame(1920, 1080, 3, 0)
  assert.ok(near(f.cardH, 156.6) && near(f.cardW, 278.4))
  assert.ok(near(f.stage.x, 63.36) && near(f.stage.y, 249.72) && near(f.stage.w, 1793.28) && near(f.stage.h, 760.08))
  assert.ok(f.collapsed.h > f.stage.h)
  assert.equal(f.overflowLeft || f.overflowRight, false)
  const many = G.stageFrame(1920, 1080, 12, 11)
  assert.ok(many.overflowLeft && !many.overflowRight)
})

const wins = Array.from({ length: 5 }, (_, i) => ({ key: "k" + i, stableId: String(18000000 + i), appClass: i % 2 ? "foot" : "firefox", workspace: 1, x: i * 300, y: (i % 2) * 400, w: 1200, h: 800 }))
const stage = { x: 60, y: 250, w: 1800, h: 760 }

for (const mode of ["spatial", "grouped", "deck", "uniform"]) {
  test(mode + " keeps windows apart, inside the stage, at their aspect, stable", () => {
    const a = G.arrange(mode, wins, stage, 1920, 1080)
    assert.deepEqual(a, G.arrange(mode, wins.slice().reverse(), stage, 1920, 1080))
    const rects = Object.values(a)
    assert.equal(rects.length, 5)
    for (let i = 0; i < rects.length; i++) {
      const r = rects[i]
      assert.ok(r.x >= stage.x - 0.5 && r.y >= stage.y - 0.5 && r.x + r.w <= stage.x + stage.w + 0.5 && r.y + r.h <= stage.y + stage.h + 0.5, mode + JSON.stringify(r))
      assert.ok(near(r.w / r.h, 1.5, 0.02))
      for (let j = i + 1; j < rects.length; j++) assert.ok(!overlaps(r, rects[j]), mode)
    }
  })
}

test("remap letterboxes and the pill stays inside", () => {
  const r = G.remap({ x: 100, y: 100, w: 100, h: 100 }, { x: 0, y: 0, w: 1000, h: 500 }, { x: 0, y: 0, w: 500, h: 500 })
  assert.deepEqual(r, { x: 50, y: 175, w: 50, h: 50 })
  const p = G.titlePill({ x: 0, y: 0, w: 100, h: 100 }, { x: 10, y: 0, w: 800, h: 110 }, 10)
  assert.ok(p.x >= 10 && p.y + p.h <= 110 && near(p.w, 166))
  assert.equal(G.closeSpot({ x: 0, y: 0, w: 90, h: 200 }), null)
})

test("wall, carousel and ribbon match the worked examples", () => {
  const w = G.wall(1920, 1080, [1, 2, 3, 4, 5, 6], 1)
  assert.ok(near(w.cards[1].w, 549.33, 0.5) && near(w.cards[1].h, 309, 0.5))
  const inside = G.wallWindows(w.cards[1], wins.slice(0, 3), 10, 22)
  assert.equal(Object.keys(inside).length, 3)
  const c = G.carousel(1920, 1080, [1, 2, 3, 4], 2)
  assert.ok(near(c.cards[2].w, 1113.6) && near(c.cards[2].x, 403.2) && near(c.cards[1].w, 288, 0.5))
  const r = G.ribbon(1920, 1080, [1, 2, 3], 2)
  assert.ok(near(r.cards[2].w, 768) && near(r.cards[2].x, 576) && near(r.cards[1].w, 108) && near(r.cards[3].x, 576 + 768 + 8))
})

test("panels at 1080p", () => {
  const s = G.searchPanel(1920, 1080, 10)
  assert.equal(s.panel.w, 680)
  assert.equal(s.capacity, 4)
  const p = G.prefsPanel(1920, 1080, 7)
  assert.equal(p.panel.h, 542)
  assert.equal(p.rows.length, 7)
})

test("navigation picks the nearest and wraps", () => {
  const rects = { 1: { x: 0, y: 0, w: 10, h: 10 }, 2: { x: 20, y: 0, w: 10, h: 10 }, 3: { x: 40, y: 0, w: 10, h: 10 } }
  assert.equal(G.nearest(rects, "1", 1, 0, true), "2")
  assert.equal(G.nearest(rects, "3", 1, 0, true), "1")
  assert.equal(G.nearest(rects, "3", 1, 0, false), null)
  assert.equal(G.spatialMove({ a: { x: 0, y: 0, w: 10, h: 10 }, b: { x: 30, y: 0, w: 10, h: 10 }, c: { x: 12, y: 30, w: 10, h: 10 } }, "a", 1, 0), "b")
})

test("drag card lifts to a readable size and lands within 46%", () => {
  const d = G.dragCard({ x: 0, y: 0, w: 1200, h: 800 }, 500, 500, 1)
  assert.equal(d.w, 320)
  const l = G.landing(d, { x: 0, y: 0, w: 200, h: 100 })
  assert.ok(l.w <= 92.01 && l.h <= 46.01)
})

test("theme colours, curves and glyphs", () => {
  const bg = T.rgba("#111c18")
  const s = T.surface(bg, 0.5, 0.7)
  assert.ok(s.r > bg.r && s.a === 0.7)
  assert.ok(T.surface(T.rgba("#ffffff"), 0.5).r < 1)
  assert.equal(T.curve("config", 0.5, true), 0.5)
  assert.equal(T.curve("glitch", 1, true), 1)
  assert.equal(T.duration("silk", 180), 369)
  assert.equal(T.duration("config", 400, "ribbon"), 160)
  assert.equal(T.appGlyph("Alacritty"), "")
  assert.equal(T.appLabel("org.gnome.Nautilus"), "Nautilus")
  assert.equal(T.themeName("tokyo-night"), "Tokyo Night")
  assert.deepEqual(Object.keys(T.parseColorsToml('accent = "#509475"\nbackground="#111c18"\nforeground = "#C1C497"\ncolor0 = "#000000"')).sort(), ["accent", "background", "foreground"])
  assert.equal(T.chrome("flat", -1, -1, "auto").rounding, 0)
  assert.equal(T.chrome("radiant", 8, -1, "off").effects, false)
})

test("preferences round-trip and fall back", () => {
  const p = P.parsePrefs("workspace_view = carousel\nmotion = tron\nshelf = bogus\nnative_theme = ../etc")
  assert.equal(p.workspace_view, "carousel")
  assert.equal(p.motion, "lightcycle")
  assert.equal(p.shelf, "config")
  assert.equal(p.native_theme, "auto")
  assert.deepEqual(P.parsePrefs(P.serializePrefs(p)), p)
  const c = P.parseConfig("opacity = 5\nlayout = ribbon\nvim_keys = 1\nfont_family = $(rm -rf)")
  assert.equal(c.opacity, 1)
  assert.equal(c.font_family, "JetBrainsMono Nerd Font")
  const e = P.effective(P.parsePrefs(""), c)
  assert.equal(e.layout, "ribbon")
  assert.equal(P.visibleRows("ribbon").length, 8)
  assert.equal(P.step(P.ROWS[0], "config", 1, "ribbon"), "stage")
})

test("saving a preference keeps the rest of the file as it was", () => {
  const before = "# mine\nlayout = stage  # first pick\nfuture_key = 7\nmotion = quattro\n"
  const after = P.mergePrefs(before, { layout: "carousel" })
  assert.equal(after, "# mine\nlayout = carousel  # first pick\nfuture_key = 7\nmotion = quattro\n")
  assert.equal(P.mergePrefs("", { layout: "ribbon" }), "# hypr-radiant preferences\nlayout = ribbon\n")
  assert.equal(P.mergePrefs("layout = a\nlayout = b\n", { layout: "c" }), "layout = c\n")
})

test("default shortcut respects existing Super bindings and can be disabled", () => {
  const S = load("Shortcut.js", ["choose", "binding"])
  const choose = (...keys) => S.choose(JSON.stringify(keys.map(key => ({ modmask: 64, key }))))
  assert.equal(P.parseConfig("").shortcut_enabled, 1)
  assert.equal(P.parseConfig("shortcut_enabled = 0").shortcut_enabled, 0)
  assert.equal(choose(), "Super_L")
  assert.equal(choose("A", "R"), "Super_L")
  assert.equal(choose("super_l"), "R")
  assert.equal(choose("SUPER"), "R")
  assert.equal(choose("Super_L", "R"), "")
  assert.equal(choose("code:133", "code:27"), "")
  assert.equal(S.choose('[{"keycode":133,"modmask":0}]'), "R")
  assert.equal(S.choose('[{"key":"Super_L","modmask":0},{"key":"R","modmask":0}]'), "R")
  assert.equal(S.choose('[{"key":"Super_L","modmask":65}]'), "Super_L")
  assert.match(S.binding("Super_L"), /Super_L.*release = true/)
  assert.doesNotMatch(S.binding("R"), /release = true/)
  assert.equal(S.choose("invalid"), "")
  assert.equal(S.choose("[null]"), "")
  assert.match(S.binding("R"), /hl.bind\("SUPER \+ R"/)
  assert.doesNotMatch(S.binding(""), /hl\.(un)?bind\(/)
  assert.equal(S.binding('A"); unexpected()'), S.binding(""))
})

test("font size presets share hypr-radiant percentages and Config follows fractional scales", () => {
  const config = P.parseConfig("font_scale = 1.15")
  for (const layout of ["stage", "carousel", "ribbon", "workspace_wall"]) {
    const row = P.visibleRows(layout).find(r => r.key === "font_percent")
    assert.deepEqual(row.values, ["0", "75", "100", "125", "150", "175", "200"])
    assert.equal(P.step(row, "200", 1), "0")
    assert.equal(P.step(row, "0", -1), "200")
    for (const percent of row.values) {
      const prefs = P.parsePrefs(P.mergePrefs("motion = snap\n", { font_percent: percent }))
      assert.equal(prefs.font_percent, percent)
      assert.equal(P.effective(prefs, config).fontScale, Number(percent) / 100 || 1.15)
      assert.deepEqual(P.parsePrefs(P.serializePrefs(prefs)), prefs)
    }
  }
  for (const invalid of ["", "config", "110", "1.5", "300", "-100"])
    assert.equal(P.parsePrefs("font_percent = " + invalid).font_percent, "0")
  for (const [input, expected] of [["", 1], ["Infinity", 1], ["-1", 0.75], ["2.4", 2]])
    assert.equal(P.parseConfig("font_scale = " + input).font_scale, expected)
})

test("scaled panels fit each screen and keep controls separate", () => {
  for (const [w, h] of [[800, 480], [1280, 720], [1920, 1080], [2560, 1440]]) {
    for (const scale of [0.75, 1, 1.15, 1.5, 2]) {
      const p = G.prefsPanel(w, h, P.visibleRows("stage").length, scale)
      assert.ok(p.panel.w <= w - 56 && p.panel.h <= h - 56)
      assert.ok(p.rows.every((r, i) => r.h > 0 && !overlaps(r, p.rows[i + 1] || p.app)))
      assert.ok(p.app.y + p.app.h <= p.panel.y + p.panel.h)
      const s = G.searchPanel(w, h, 20, scale)
      assert.ok(s.capacity >= 1 && s.panel.w <= w - 48)
      assert.ok(s.resultsY + s.capacity * s.rowH + (s.capacity - 1) * s.rowGap <= s.panel.y + s.panel.h)
    }
  }
  const bounds = { x: 0, y: 0, w: 640, h: 400 }
  const pill = G.titlePill(bounds, bounds, 150, 2)
  assert.equal(pill.h, 52)
  assert.ok(pill.x + pill.w <= bounds.w && pill.y + pill.h <= bounds.h)
})

test("quick look enlarges inside the screen, keeps the aspect, never past real size", () => {
  const big = G.quickLook({ w: 2536, h: 1390 }, 2560, 1440, 1)
  assert.ok(big.x >= 0 && big.y >= 0 && big.x + big.w <= 2560 && big.y + big.h + 38 <= 1440)
  assert.ok(near(big.w / big.h, 2536 / 1390, 0.01))
  assert.ok(near(big.x + big.w / 2, 1280))
  const small = G.quickLook({ w: 400, h: 300 }, 2560, 1440, 1)
  assert.deepEqual([small.w, small.h], [400, 300])
  const tall = G.quickLook({ w: 800, h: 4000 }, 1920, 1080, 2)
  assert.ok(tall.h <= 1080 - 2 * 64.8 - 76 + 0.01 && near(tall.w / tall.h, 0.2, 0.001))
})

test("all workspaces: one group per workspace in shelf order, windows inside their own cell", () => {
  const stage = { x: 72, y: 280, w: 2416, h: 1060 }
  const win = (key, workspace, x = 0, y = 0) => ({ key, workspace, x, y, w: 1200, h: 800, stableId: key })
  const list = [win("g", 3), win("b2", 12, 900), win("b1", 12, 0), win("a", 11), win("c", 14)]
  // Monitor two owns 11-20; workspace 3 is a guest from an unplugged monitor.
  const order = [11, 12, 13, 14, 3]
  assert.deepEqual(G.byWorkspace(list, order).map(w => w.key), ["a", "b1", "b2", "c", "g"])
  const out = G.workspaceGroups(list, stage, 2560, 1, order)
  assert.deepEqual(out.cells.map(c => c.ws), [11, 12, 14, 3])
  const inside = (r, c) => r.x >= c.x - 0.01 && r.y >= c.y - 0.01 && r.x + r.w <= c.x + c.w + 0.01 && r.y + r.h <= c.y + c.h + 0.01
  for (const w of list) {
    const r = out.rects[w.key]
    const cell = out.cells.find(c => c.ws === w.workspace)
    assert.ok(r && inside(r, cell.rect) && inside(cell.rect, stage))
    // Below the header, with room for the title pill underneath.
    assert.ok(r.y >= cell.header.y + cell.header.h && r.y + r.h + 34 <= cell.rect.y + cell.rect.h + 0.01)
  }
  const rects = Object.values(out.rects)
  assert.ok(rects.every((a, i) => rects.every((b, j) => i === j || !overlaps(a, b))))
  assert.deepEqual(G.workspaceGroups([], stage, 2560, 1, order), { rects: {}, cells: [] })
})

test("window scope is a strict preference, this workspace by default", () => {
  assert.equal(P.parsePrefs("").window_scope, "workspace")
  assert.equal(P.parsePrefs("window_scope = all").window_scope, "all")
  assert.equal(P.parsePrefs("window_scope = config").window_scope, "workspace")
  assert.equal(P.effective(P.parsePrefs("window_scope = all"), P.parseConfig("")).scope, "all")
  assert.equal(P.visibleRows("stage").length, 11)
})

test("live previews stay on the selected card unless set to all", () => {
  assert.equal(P.parsePrefs("").live_previews, "selected")
  assert.equal(P.parsePrefs("live_previews = all").live_previews, "all")
  assert.equal(P.parsePrefs("live_previews = config").live_previews, "selected")
  assert.equal(P.mergePrefs("motion = snap\n", { live_previews: "all" }), "motion = snap\nlive_previews = all\n")
})
