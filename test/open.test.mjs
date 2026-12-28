// Radiant.qml's open(payload), from the summon to the first window read, with
// the functions taken from the QML and the rest of it stubbed:
// node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const read = file => readFileSync(new URL("../" + file, import.meta.url), "utf8")
const qml = read("Radiant.qml")
const lib = (file, names) => new Function(read("lib/" + file).replace(/^\.pragma library\s*$/m, "") + "\nreturn {" + names + "}")()
const Expose = lib("Expose.js", "parseClients, parseWorkspaces, parseMonitors")
const Geo = lib("Geometry.js", "blockOf")

const REAL = ["open", "loaded", "begin", "monitorByName", "payloadWorkspace", "blockFor", "shelfCommand"]
const STUBS = ["applyLayerRule", "dropLabels", "dropQuickLook", "focusKeys", "keepSelection", "loadSettings", "openApp", "preview",
  "replayAll", "setScope", "setShelf", "startSearch", "togglePrefs"]

function radiant(state = {}) {
  const calls = []
  const log = name => (...args) => { calls.push([name, ...args]) }
  const root = {
    opened: false, closing: false, shown: false, settledData: false, closeVerify: null,
    monitors: [], blocks: {}, prefs: { window_view: "grouped" }, eff: { scope: "workspace" }, layout: "stage", shelfMode: "auto", dur: 100,
    shelfShown: () => false,
    get focusedMonitor() { return (this.monitors.find(m => m.focused) || this.monitors[0] || { name: "" }).name },
    ...state
  }
  for (const name of STUBS) root[name] = log(name)
  const ids = {
    root, Expose, Geo, Qt: { callLater: f => f() }, reader: { start: log("read") },
    closeTimer: { stop() {} }, later: { stop() {} }, openT: { set() {}, go() {} }, selT: { replay() {} }
  }
  for (const name of REAL) {
    const m = new RegExp("^  function " + name + "\\(([^)]*)\\) \\{\\n([\\s\\S]*?)\\n  \\}$", "m").exec(qml)
    assert.ok(m, name + " is in Radiant.qml")
    root[name] = new Function(...Object.keys(ids), "return function(" + m[1] + ") {\n" + m[2] + "\n}")(...Object.values(ids))
  }
  // What a call was made with, for each time it was made.
  root.called = name => calls.filter(c => c[0] === name).map(c => c.slice(1))
  return root
}

// DP-1 shows workspace 2; HDMI-A-2, focused, shows 12 of the second ten.
const monitors = [
  { id: 0, name: "DP-1", width: 1920, height: 1080, activeWorkspace: { id: 2 } },
  { id: 1, name: "HDMI-A-2", width: 1920, height: 1080, activeWorkspace: { id: 12 }, focused: true }
]
function opened(payload, state) {
  const root = radiant(state)
  root.open(typeof payload === "string" ? payload : JSON.stringify(payload))
  root.loaded([], [], monitors)
  return root
}
const EXTRAS = ["openApp", "togglePrefs", "setShelf", "startSearch"]

test("open starts a read and shows nothing until it is in", () => {
  const root = radiant()
  root.open('{"app": true}')
  assert.deepEqual([root.opened, root.shown, root.called("read").length, root.called("openApp").length], [true, false, 1, 0])
  root.loaded([], [], monitors)
  assert.deepEqual([root.shown, root.called("openApp").length], [true, 1])
  // A later read does not apply the payload again.
  root.loaded([], [], monitors)
  assert.equal(root.called("openApp").length, 1)
})

test("an empty, missing or broken payload just opens", () => {
  for (const payload of ["{}", "", undefined, "null", "{nope", "5"]) {
    const root = radiant()
    root.open(payload)
    root.loaded([], [], monitors)
    assert.equal(root.shown, true, String(payload))
    assert.deepEqual(root.previews, { "DP-1": 2, "HDMI-A-2": 12 }, String(payload))
    assert.deepEqual([root.scope, root.arrangement], ["workspace", "grouped"], String(payload))
    for (const name of EXTRAS) assert.deepEqual(root.called(name), [], name + " " + payload)
  }
})

test("workspace: a slot of the focused monitor's ten, or an id", () => {
  const shows = (workspace, state) => opened({ workspace }, state).previews["HDMI-A-2"]
  assert.equal(shows(3), 13)
  assert.equal(shows("10"), 20)
  assert.equal(shows(25), 25)
  assert.equal(shows(3, { blocks: { "HDMI-A-2": 4 } }), 43)
  for (const bad of [0, -1, 1000, "x", null]) assert.equal(shows(bad), 12, String(bad))
  const root = opened({ workspace: 3 })
  assert.deepEqual(root.sel, { monitor: "HDMI-A-2", kind: "workspace", ws: 13, key: "" })
  assert.equal(root.previews["DP-1"], 2)
})

test("the other payload keys each do their one thing", () => {
  assert.equal(opened({ preferences: true }).called("togglePrefs").length, 1)
  assert.deepEqual(opened({ shelf: "show" }).called("setShelf"), [["HDMI-A-2", true, false]])
  assert.deepEqual(opened({ shelf: "hide" }).called("setShelf"), [["HDMI-A-2", false, false]])
  assert.deepEqual(opened({ shelf: "toggle" }).called("setShelf"), [["HDMI-A-2", true, false]])
  assert.equal(opened({ scope: "all" }).scope, "all")
  assert.equal(opened({ scope: "nope" }).scope, "workspace")
  assert.deepEqual(opened({ find: "fire" }).called("startSearch"), [["fire"]])
  assert.deepEqual(opened({ find: true }).called("startSearch"), [[""]])
  assert.deepEqual(opened({ find: false }).called("startSearch"), [])
})

test("already open: only the payload's extra, no second opening", () => {
  const root = opened({})
  root.open('{"workspace": 4, "app": true, "scope": "all", "find": "x"}')
  assert.equal(root.called("read").length, 1)
  assert.equal(root.settledData, true)
  assert.deepEqual(root.called("preview"), [["HDMI-A-2", 14]])
  assert.equal(root.called("openApp").length, 1)
  assert.deepEqual(root.called("setScope"), [["all"]])
  assert.deepEqual(root.called("startSearch"), [["x"]])
})

test("summoned while closing: opens again from the start", () => {
  const root = opened({})
  root.opened = false
  root.closing = true
  root.open('{"workspace": 4}')
  assert.deepEqual([root.opened, root.closing, root.settledData, root.called("read").length], [true, false, false, 2])
  root.loaded([], [], monitors)
  assert.equal(root.previews["HDMI-A-2"], 14)
})
