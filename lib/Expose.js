.pragma library

// Hyprland data in and dispatches out, checked, plus the search list.
// Tested under node (test/expose.test.mjs).

// `hyprctl clients -j` (text, or already parsed) -> the windows the overview shows, checked and bounded.
function parseClients(json) {
  var list = json
  if (typeof json === "string") { try { list = JSON.parse(json) } catch (e) { return [] } }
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
      focus: Number(c.focusHistoryID) || 0,
      stableId: String(c.stableId || address).slice(0, 32)
    })
  }
  return out
}

// `hyprctl monitors -j` (text, or already parsed) -> the enabled monitors in
// logical pixels: { id, name, x, y, w, h, active, focused }.
function parseMonitors(json) {
  var mons = json
  if (typeof json === "string") { try { mons = JSON.parse(json) } catch (e) { mons = [] } }
  if (!Array.isArray(mons)) return []
  var list = []
  for (var i = 0; i < mons.length && i < 16; i++) {
    var m = mons[i]
    if (!m || m.disabled) continue
    var scale = Number(m.scale) || 1
    var turned = (Number(m.transform) || 0) % 2 === 1
    list.push({
      id: Number(m.id), name: String(m.name),
      x: Number(m.x) || 0, y: Number(m.y) || 0,
      w: Math.round((turned ? m.height : m.width) / scale),
      h: Math.round((turned ? m.width : m.height) / scale),
      active: m.activeWorkspace ? Number(m.activeWorkspace.id) : -1,
      focused: !!m.focused
    })
  }
  return list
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
  if (!(ws >= 1 && ws <= 999 && Math.floor(ws) === ws)) throw new Error("bad workspace: " + workspace)
  return "hl.dsp.window.move({ workspace = \"" + ws + "\", follow = false, " + target(address) + " })"
}

function workspaceLua(workspace) {
  var ws = Number(workspace)
  if (!(ws >= 1 && ws <= 999 && Math.floor(ws) === ws)) throw new Error("bad workspace: " + workspace)
  return "hl.dsp.focus({ workspace = \"" + ws + "\" })"
}

// `hyprctl workspaces -j` (text, or already parsed) -> [{ id, name, monitor }], normal ones only.
function parseWorkspaces(json) {
  var list = json
  if (typeof json === "string") { try { list = JSON.parse(json) } catch (e) { return [] } }
  if (!Array.isArray(list)) return []
  var out = []
  for (var i = 0; i < list.length && out.length < 128; i++) {
    var w = list[i]
    var id = Number(w && w.id)
    if (!(id >= 1 && id <= 999)) continue
    out.push({ id: id, name: String(w.name || id).slice(0, 48), monitor: String(w.monitor || "") })
  }
  return out
}

// Search suggestions, as hypr-radiant lists them: applications, then
// windows, then workspaces. Case-insensitive substring; empty matches all.
//   { kind: "app"|"window"|"workspace", label, context, window?, workspace? }
function suggestions(windows, workspaces, query, appLabel) {
  var q = String(query || "").toLowerCase()
  function has(s) { return !q || String(s || "").toLowerCase().indexOf(q) !== -1 }
  var apps = [], seen = {}
  for (var i = 0; i < windows.length; i++) {
    var w = windows[i]
    var cls = String(w.appClass || "")
    var low = cls.toLowerCase()
    if (seen[low] !== undefined) { apps[seen[low]].count++; continue }
    seen[low] = apps.length
    apps.push({ kind: "app", label: appLabel(cls), cls: cls, window: w, count: 1 })
  }
  apps = apps.filter(function(a) { return has(a.label) || has(a.cls) })
  apps.sort(function(a, b) { return a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1 })
  var wins = windows.filter(function(w) { return has(w.title) || has(w.appClass) }).map(function(w) {
    return { kind: "window", label: w.title || appLabel(w.appClass), window: w, app: appLabel(w.appClass) }
  })
  wins.sort(function(a, b) { return a.label.toLowerCase() < b.label.toLowerCase() ? -1 : 1 })
  var wss = []
  workspaces.forEach(function(ws) {
    var slot = (ws.id - 1) % 10 + 1
    if (!has(ws.name) && !has(String(ws.id)) && !has(String(slot))) return
    var shown = ws.name && String(ws.name) !== String(ws.id) ? ws.name : slot
    wss.push({ kind: "workspace", label: "Workspace " + shown, workspace: ws.id, monitor: ws.monitor })
  })
  wss.sort(function(a, b) { return a.workspace - b.workspace })
  return apps.concat(wins).concat(wss)
}

// Omarchy's own "go to slot N of this monitor's workspaces", as Super + N.
function slotFocusLua(slot, monitor) {
  var n = Number(slot)
  if (!(n >= 1 && n <= 10 && Math.floor(n) === n)) throw new Error("bad slot: " + slot)
  if (!/^[A-Za-z0-9._-]{1,32}$/.test(String(monitor))) throw new Error("bad monitor: " + monitor)
  return "o.workspaces.focus(" + n + ", \"" + monitor + "\")"
}

// Omarchy's ~/.local/state/omarchy/monitors/workspaces: "block\tconnector\tidentity"
// per line -> { connector: block }.
function parseBlocks(text) {
  var out = {}
  var lines = String(text || "").split("\n")
  for (var i = 0; i < lines.length && i < 64; i++) {
    var f = lines[i].split("\t")
    var block = parseInt(f[0], 10)
    if (f.length >= 3 && /^[A-Za-z0-9._-]{1,32}$/.test(f[1]) && block >= 0 && block < 100) out[f[1]] = block
  }
  return out
}

function monitorFocusLua(name) {
  if (!/^[A-Za-z0-9._-]{1,32}$/.test(String(name))) throw new Error("bad monitor: " + name)
  return "hl.dsp.focus({ monitor = \"" + name + "\" })"
}

function workspaceToMonitorLua(workspace, monitor) {
  var ws = Number(workspace)
  if (!(ws >= 1 && ws <= 999 && Math.floor(ws) === ws)) throw new Error("bad workspace: " + workspace)
  if (!/^[A-Za-z0-9._-]{1,32}$/.test(String(monitor))) throw new Error("bad monitor: " + monitor)
  return "hl.dsp.workspace.move({ workspace = \"" + ws + "\", monitor = \"" + monitor + "\" })"
}
