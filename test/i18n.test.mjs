// Every string the plugin shows has an English text: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync, readdirSync } from "node:fs"

const read = file => readFileSync(new URL("../" + file, import.meta.url), "utf8")
const en = JSON.parse(read("i18n/en.json"))
const qml = ["Radiant.qml", ...readdirSync(new URL("../components", import.meta.url)).filter(f => f.endsWith(".qml")).map(f => "components/" + f)]
  .map(read).join("\n")
const { ROWS } = new Function(read("lib/Prefs.js").replace(/^\.pragma library\s*$/m, "") + "\nreturn { ROWS }")()

// The arguments of a call, so both keys of rad.t(a ? "x" : "y") are found.
const keysIn = name => [...qml.matchAll(new RegExp("\\brad\\." + name + "\\(([^()]*)\\)", "g"))]
  .flatMap(m => [...m[1].matchAll(/"([^"]+)"/g)].map(k => k[1]))
const plain = keysIn("t").filter(key => key !== "prefs.row.")
const plural = keysIn("tn")
const rows = ROWS.map(row => "prefs.row." + row.key)

test("i18n: every rad.t key in the QML is in en.json", () => {
  assert.ok(plain.length > 30)
  for (const key of plain) assert.equal(typeof en[key], "string", key)
})

test("i18n: every rad.tn key is a plural with one and other", () => {
  assert.ok(plural.length >= 1)
  for (const key of plural) {
    assert.equal(typeof en[key]?.one, "string", key)
    assert.equal(typeof en[key]?.other, "string", key)
  }
})

test("i18n: every preferences row, whose key is built at run time, is in en.json", () => {
  assert.ok(qml.includes('rad.t("prefs.row." + '))
  for (const key of rows) assert.equal(typeof en[key], "string", key)
})

test("i18n: no unused strings", () => {
  const used = new Set([...plain, ...plural, ...rows])
  assert.deepEqual(Object.keys(en).filter(key => !used.has(key)), [])
})
