// lib/Labels.js (jump labels) under node: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const load = (file, names) => new Function(
  readFileSync(new URL("../lib/" + file, import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "") +
  "\nreturn {" + names.join(",") + "}")()
const L = load("Labels.js", ["alphabet", "assign", "resolve", "readingOrder"])
const P = load("Prefs.js", ["parseConfig"])

const keys = n => Array.from({ length: n }, (_, i) => "0x" + (i + 1).toString(16))

test("a few windows get one home-row letter each", () => {
  assert.deepEqual(L.assign(keys(4), false), { "0x1": "a", "0x2": "s", "0x3": "d", "0x4": "f" })
})

test("with vim keys on, labels never use h j k l", () => {
  const labels = Object.values(L.assign(keys(40), true))
  assert.equal(L.alphabet(true).length, 22)
  assert.ok(labels.every(l => !/[hjkl]/.test(l)))
  assert.deepEqual(Object.values(L.assign(keys(6), true)), ["a", "s", "d", "f", "g", "q"])
})

test("many windows get two letters each, unique and none the start of another", () => {
  for (const vim of [false, true]) {
    const labels = Object.values(L.assign(keys(200), vim))
    assert.equal(labels.length, 200)
    assert.equal(new Set(labels).size, 200)
    assert.ok(labels.every(l => l.length === 2))
    assert.ok(labels.every(a => labels.every(b => a === b || !b.startsWith(a))))
  }
  // Exactly as many windows as letters still fit in one letter.
  assert.ok(Object.values(L.assign(keys(26), false)).every(l => l.length === 1))
})

test("typing resolves a whole label, keeps a partial one, ignores a miss", () => {
  const labels = { "0xa": "as", "0xb": "ad", "0xc": "sa" }
  assert.deepEqual(L.resolve(labels, "ad"), { key: "0xb", any: true })
  assert.deepEqual(L.resolve(labels, "a"), { key: "", any: true })
  assert.deepEqual(L.resolve(labels, "z"), { key: "", any: false })
  assert.deepEqual(L.resolve(labels, ""), { key: "", any: false })
})

test("labels go in reading order: rows top to bottom, then left to right", () => {
  const r = (x, y, w = 300, h = 200) => ({ x, y, w, h })
  const order = L.readingOrder([
    { key: "c", rect: r(900, 140) },  // first row, a little lower
    { key: "a", rect: r(100, 100) },
    { key: "b", rect: r(500, 120) },
    { key: "d", rect: r(100, 500) },
    { key: "x", rect: null }
  ])
  assert.deepEqual(order, ["a", "b", "c", "d"])
})

test("label_key takes punctuation only", () => {
  assert.equal(P.parseConfig("").label_key, ";")
  assert.equal(P.parseConfig("label_key = '").label_key, "'")
  assert.equal(P.parseConfig("label_key = \\").label_key, "\\")
  assert.equal(P.parseConfig("label_key = a").label_key, ";")
  assert.equal(P.parseConfig("label_key = /").label_key, ";")
  assert.equal(P.parseConfig("label_key = 1").label_key, ";")
})
