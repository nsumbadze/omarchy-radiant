// Runs lib/Expose.js (a QML .pragma library) under node: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const source = readFileSync(new URL("../lib/Expose.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const E = new Function(source + "\nreturn { layout, neighbour, search, parseClients, focusLua, closeLua, moveLua, workspaceLua }")()

const overlaps = (a, b) => a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h

test("one window is centred and not blown up", () => {
  const r = E.layout([{ key: "a", x: 0, y: 0, w: 1000, h: 800 }], { w: 2000, h: 1200 })
  assert.ok(r.a.scale <= 0.85)
  assert.equal(r.a.x, Math.round((2000 - r.a.w) / 2))
})

test("many windows fit, never overlap, keep reading order", () => {
  const wins = Array.from({ length: 7 }, (_, i) => ({ key: "w" + i, x: (i % 3) * 800, y: Math.floor(i / 3) * 700, w: 780, h: 680 }))
  const area = { w: 2400, h: 1200 }
  const r = E.layout(wins, area)
  const rects = Object.values(r)
  assert.equal(rects.length, 7)
  for (const a of rects) {
    assert.ok(a.x >= 0 && a.y >= 0 && a.x + a.w <= area.w && a.y + a.h <= area.h, JSON.stringify(a))
    for (const b of rects) if (a !== b) assert.ok(!overlaps(a, b))
  }
  assert.ok(r.w0.y <= r.w6.y)
  assert.ok(r.w0.x < r.w1.x)
})

test("side by side windows stay side by side", () => {
  const r = E.layout([{ key: "l", x: 0, y: 0, w: 1270, h: 1400 }, { key: "r", x: 1290, y: 0, w: 1270, h: 1400 }], { w: 2560, h: 1300 })
  assert.equal(r.l.y, r.r.y)
  assert.ok(r.l.x < r.r.x)
})

test("empty input and zero area", () => {
  assert.deepEqual(E.layout([], { w: 100, h: 100 }), {})
  assert.deepEqual(E.layout([{ key: "a", x: 0, y: 0, w: 1, h: 1 }], { w: 0, h: 100 }), {})
})

test("arrow keys pick the neighbour that way", () => {
  const rects = { a: { x: 0, y: 0, w: 100, h: 100 }, b: { x: 200, y: 0, w: 100, h: 100 }, c: { x: 0, y: 200, w: 100, h: 100 }, d: { x: 200, y: 210, w: 100, h: 100 } }
  assert.equal(E.neighbour(rects, "a", 1, 0), "b")
  assert.equal(E.neighbour(rects, "a", 0, 1), "c")
  assert.equal(E.neighbour(rects, "b", 1, 0), "b")
  assert.equal(E.neighbour(rects, "c", 1, 0), "d")
})

test("search matches every word, app names first", () => {
  const wins = [
    { appClass: "Alacritty", title: "nvim firefox.lua" },
    { appClass: "firefox", title: "Docs" },
    { appClass: "chromium", title: "Firefox release notes" }
  ]
  assert.deepEqual(E.search(wins, "fire").map(w => w.appClass), ["firefox", "Alacritty", "chromium"])
  assert.deepEqual(E.search(wins, "fire notes").map(w => w.appClass), ["chromium"])
  assert.equal(E.search(wins, "").length, 3)
})

test("clients are parsed and bounded, special workspaces and bad addresses dropped", () => {
  const json = JSON.stringify([
    { address: "0x55df39fe1200", mapped: true, hidden: false, at: [10, 20], size: [300, 200], workspace: { id: 2 }, monitor: 0, class: "kitty", title: "<b>x</b>", focusHistoryID: 1 },
    { address: "0xabc", mapped: true, hidden: false, at: [0, 0], size: [1, 1], workspace: { id: -98 }, class: "scratch" },
    { address: "\"}) os.execute(\"", mapped: true, workspace: { id: 1 } },
    { address: "0xdef", mapped: false, workspace: { id: 1 } }
  ])
  const c = E.parseClients(json)
  assert.equal(c.length, 1)
  assert.deepEqual([c[0].x, c[0].y, c[0].w, c[0].h, c[0].workspace, c[0].title], [10, 20, 300, 200, 2, "<b>x</b>"])
  assert.deepEqual(E.parseClients("nope"), [])
})

test("dispatch lua refuses anything but a hex address and a plain workspace", () => {
  assert.equal(E.focusLua("0x1f"), 'hl.dsp.focus({ window = "address:0x1f" })')
  assert.equal(E.moveLua("0x1f", 3), 'hl.dsp.window.move({ workspace = "3", follow = false, window = "address:0x1f" })')
  assert.throws(() => E.closeLua('0x1" }) os.exit() --'))
  assert.throws(() => E.moveLua("0x1f", "1\"})"))
  assert.throws(() => E.workspaceLua(0))
})
