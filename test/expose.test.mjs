// Runs lib/Expose.js (a QML .pragma library) under node: node --test test/
import { test } from "node:test"
import assert from "node:assert/strict"
import { readFileSync } from "node:fs"

const source = readFileSync(new URL("../lib/Expose.js", import.meta.url), "utf8").replace(/^\.pragma library\s*$/m, "")
const E = new Function(source + "\nreturn { parseClients, parseWorkspaces, suggestions, focusLua, closeLua, moveLua, workspaceLua, monitorFocusLua, workspaceToMonitorLua, slotFocusLua, parseBlocks }")()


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
  assert.deepEqual(E.parseClients(JSON.parse(json)), c)
  assert.deepEqual(E.parseClients("nope"), [])
  assert.deepEqual(E.parseClients(null), [])
})

test("dispatch lua refuses anything but a hex address and a plain workspace", () => {
  assert.equal(E.focusLua("0x1f"), 'hl.dsp.focus({ window = "address:0x1f" })')
  assert.equal(E.moveLua("0x1f", 3), 'hl.dsp.window.move({ workspace = "3", follow = false, window = "address:0x1f" })')
  assert.throws(() => E.closeLua('0x1" }) os.exit() --'))
  assert.throws(() => E.moveLua("0x1f", "1\"})"))
  assert.throws(() => E.workspaceLua(0))
})

test("workspaces are parsed, special ones dropped", () => {
  const list = [{ id: 1, name: "1", monitor: "DP-1" }, { id: -98, name: "special:x", monitor: "DP-1" }, { id: 4, name: "web", monitor: "HDMI-A-2" }]
  const ws = E.parseWorkspaces(JSON.stringify(list))
  assert.deepEqual(ws, [{ id: 1, name: "1", monitor: "DP-1" }, { id: 4, name: "web", monitor: "HDMI-A-2" }])
  assert.deepEqual(E.parseWorkspaces(list), ws)
  assert.deepEqual(E.parseWorkspaces(null), [])
})

test("suggestions list apps, then windows, then workspaces", () => {
  const label = c => c.charAt(0).toUpperCase() + c.slice(1)
  const wins = [
    { appClass: "foot", title: "notes", workspace: 1 },
    { appClass: "firefox", title: "Mail", workspace: 2 },
    { appClass: "foot", title: "", workspace: 2 }
  ]
  const all = E.suggestions(wins, [{ id: 1, name: "1" }, { id: 2, name: "2" }], "", label)
  assert.deepEqual(all.map(s => s.kind), ["app", "app", "window", "window", "window", "workspace", "workspace"])
  assert.equal(all.find(s => s.label === "Foot" && s.kind === "app").count, 2)
  assert.deepEqual(E.suggestions(wins, [], "FOO", label).map(s => s.kind + ":" + s.label), ["app:Foot", "window:Foot", "window:notes"])
  assert.equal(E.suggestions(wins, [{ id: 7, name: "7" }], "7", label)[0].label, "Workspace 7")
})

test("monitor lua refuses odd names", () => {
  assert.equal(E.monitorFocusLua("DP-1"), 'hl.dsp.focus({ monitor = "DP-1" })')
  assert.throws(() => E.monitorFocusLua('x" })'))
  assert.throws(() => E.workspaceToMonitorLua(3, "a b"))
})

test("slot focus uses Omarchy's per-monitor command, checked", () => {
  assert.equal(E.slotFocusLua(3, "HDMI-A-2"), 'o.workspaces.focus(3, "HDMI-A-2")')
  assert.throws(() => E.slotFocusLua(11, "DP-1"))
  assert.throws(() => E.slotFocusLua(1, 'DP-1") os.exit("'))
  assert.equal(E.workspaceLua(123), 'hl.dsp.focus({ workspace = "123" })')
  assert.deepEqual(E.parseBlocks("0\tDP-1\tDell A\n1\tHDMI-A-2\tDell B\n1\tbad name\tx\n"), { "DP-1": 0, "HDMI-A-2": 1 })
  const named = E.suggestions([], [{ id: 13, name: "13", monitor: "HDMI-A-2" }], "")
  assert.equal(named.find(r => r.kind === "workspace").label, "Workspace 3")
})

test("search by local slot keeps the monitor and global dispatch target", () => {
  const [result] = E.suggestions([], [{ id: 20, name: "20", monitor: "HDMI-A-1" }], "10")
  assert.equal(result.label, "Workspace 10")
  assert.equal(result.monitor, "HDMI-A-1")
  assert.equal(result.workspace, 20)
})
