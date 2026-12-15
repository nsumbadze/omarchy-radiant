// lib/Corners.js (hot corner) and monitor parsing under node: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const load = (file, names) => new Function(
  readFileSync(new URL("../lib/" + file, import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "") +
  "\nreturn {" + names.join(",") + "}")()
const C = load("Corners.js", ["CORNERS", "SIZE", "DWELL", "REARM", "isCorner", "anchors", "zone", "decide", "splitJson"])
const E = load("Expose.js", ["parseMonitors"])
const P = load("Prefs.js", ["parsePrefs"])

// Two monitors side by side, the right one scaled 2x (2560x1440 pixels).
const mons = E.parseMonitors(JSON.stringify([
  { id: 0, name: "DP-1", x: 0, y: 0, width: 2560, height: 1440, scale: 1, transform: 0, activeWorkspace: { id: 1 }, focused: true },
  { id: 1, name: "HDMI-A-2", x: 2560, y: 0, width: 2560, height: 1440, scale: 2, transform: 0, activeWorkspace: { id: 11 } },
  { id: 2, name: "OFF-1", disabled: true, width: 10, height: 10 }
]))

test("monitors are parsed in logical pixels, disabled ones dropped", () => {
  assert.deepEqual(mons.map(m => [m.name, m.x, m.y, m.w, m.h]), [["DP-1", 0, 0, 2560, 1440], ["HDMI-A-2", 2560, 0, 1280, 720]])
  const turned = E.parseMonitors([{ id: 0, name: "eDP-1", width: 1920, height: 1080, scale: 1, transform: 1 }])
  assert.deepEqual([turned[0].w, turned[0].h], [1080, 1920])
  assert.deepEqual(E.parseMonitors("nope"), [])
})

test("each corner anchors to its own two edges", () => {
  assert.deepEqual(C.anchors("top_left"), { top: true, bottom: false, left: true, right: false })
  assert.deepEqual(C.anchors("bottom_right"), { top: false, bottom: true, left: false, right: true })
  assert.ok(!C.isCorner("off") && C.CORNERS.every(C.isCorner))
})

test("corner zones sit in each monitor's own corner", () => {
  assert.deepEqual(C.zone(mons[0], "top_left", 2), { x: 0, y: 0, w: 2, h: 2 })
  assert.deepEqual(C.zone(mons[1], "bottom_right", 2), { x: 3838, y: 718, w: 2, h: 2 })
  assert.deepEqual(C.zone(mons[1], "top_left", 6), { x: 2560, y: 0, w: 6, h: 6 })
})

test("the pointer fires a corner only when it is in it and nothing fullscreen has focus", () => {
  const at = (x, y) => ({ x, y })
  assert.equal(C.decide(at(0, 0), {}, mons, "top_left", C.DWELL), "fire")
  assert.equal(C.decide(at(5, 3), {}, mons, "top_left", C.DWELL), "fire")
  assert.equal(C.decide(at(6, 0), {}, mons, "top_left", C.DWELL), "away")
  // The left edge of the second monitor is its own top-left corner, not the first's top-right.
  assert.equal(C.decide(at(2560, 0), {}, mons, "top_left", C.DWELL), "fire")
  assert.equal(C.decide(at(2559, 0), {}, mons, "top_left", C.DWELL), "away")
  assert.equal(C.decide(at(3839, 719), {}, mons, "bottom_right", C.DWELL), "fire")
  assert.equal(C.decide(at(2559, 1439), {}, mons, "bottom_right", C.DWELL), "fire")
  // Maximized (1) still fires; fullscreen (2) and both (3) do not.
  assert.equal(C.decide(at(0, 0), { fullscreen: 1 }, mons, "top_left", C.DWELL), "fire")
  assert.equal(C.decide(at(0, 0), { fullscreen: 2 }, mons, "top_left", C.DWELL), "hold")
  assert.equal(C.decide(at(0, 0), { fullscreen: 3 }, mons, "top_left", C.DWELL), "hold")
  assert.equal(C.decide(null, {}, mons, "top_left", C.DWELL), "away")
  assert.equal(C.decide(at(0, 0), {}, mons, "off", C.DWELL), "away")
  assert.equal(C.decide(at(-5, 0), {}, mons, "top_left", C.DWELL), "away")
  // Re-arming waits for the pointer to leave the wider zone.
  assert.equal(C.decide(at(20, 20), {}, mons, "top_left", C.REARM), "fire")
  assert.equal(C.decide(at(40, 0), {}, mons, "top_left", C.REARM), "away")
})

test("batched hyprctl output splits into its values, braces in strings and all", () => {
  const text = '{\n    "x": 2631,\n    "y": 920\n}\n\n\n{\n  "title": "a } [ \\" {",\n  "fullscreen": 2\n}\n\n\n[{"name": "DP-1"}]\n'
  const parts = C.splitJson(text)
  assert.equal(parts.length, 3)
  assert.deepEqual(parts[0], { x: 2631, y: 920 })
  assert.equal(parts[1].fullscreen, 2)
  assert.deepEqual(parts[2], [{ name: "DP-1" }])
  assert.deepEqual(C.splitJson("{}\n\n\n{\"x\": }"), [{}, null])
  assert.deepEqual(C.splitJson(""), [])
})

test("hot corner is off unless a corner is chosen", () => {
  assert.equal(P.parsePrefs("").hot_corner, "off")
  assert.equal(P.parsePrefs("hot_corner = bottom_right").hot_corner, "bottom_right")
  assert.equal(P.parsePrefs("hot_corner = config").hot_corner, "off")
  assert.equal(P.parsePrefs("hot_corner = middle").hot_corner, "off")
})
