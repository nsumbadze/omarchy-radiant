.pragma library

// hypr-radiant's two settings layers:
//   ~/.config/hypr-radiant/preferences.conf  the panel's choices (Ctrl+,),
//     same file and format as the compositor plugin, so choices carry over
//   ~/.config/hypr-radiant/shell.conf        what the plugin took from
//     plugin:radiant:* in hyprland.conf ("config" in the panel means these)

var ROWS = [
  { key: "workspace_view", label: "WORKSPACE", values: ["stage", "workspace_wall", "carousel", "ribbon"], names: ["STAGE", "WALL", "CAROUSEL", "RIBBON"], noConfig: true },
  { key: "window_view", label: "WINDOWS", values: ["spatial", "grouped", "deck"], names: ["SPATIAL", "GROUPED", "DECK"], stageOnly: true, fallback: "spatial" },
  { key: "window_scope", label: "Show windows", values: ["workspace", "all"], names: ["THIS WORKSPACE", "ALL WORKSPACES"], stageOnly: true, strict: true },
  { key: "shelf", label: "Workspace bar", values: ["config", "auto", "always", "hidden"], names: ["CONFIG", "AUTO", "ALWAYS", "HIDDEN"], stageOnly: true },
  { key: "window_navigation", label: "Arrow-key behavior", values: ["config", "list", "spatial"], names: ["CONFIG", "LIST", "SPATIAL"] },
  { key: "motion", label: "MOTION", values: ["config", "snap", "glitch", "lightcycle", "silk", "reduced", "off"], names: ["DEFAULT", "SNAP", "GLITCH", "LIGHT", "SILK", "REDUCED", "OFF"] },
  { key: "font_percent", label: "Font size", values: ["0", "75", "100", "125", "150", "175", "200"], names: ["CONFIG", "75%", "100%", "125%", "150%", "175%", "200%"] },
  { key: "chrome", label: "Appearance", values: ["config", "radiant", "native", "flat"], names: ["CONFIG", "Radiant", "Match desktop", "Square"] },
  { key: "live_previews", label: "Live previews", values: ["selected", "all"], names: ["SELECTED", "ALL"], strict: true },
  { key: "hot_corner", label: "Hot corner", values: ["off", "top_left", "top_right", "bottom_left", "bottom_right"], names: ["OFF", "TOP LEFT", "TOP RIGHT", "BOTTOM LEFT", "BOTTOM RIGHT"], strict: true },
  { key: "native_theme", label: "THEME", theme: true }
]

var PREF_DEFAULTS = {
  workspace_view: "config", window_view: "spatial", shelf: "config",
  window_navigation: "config", motion: "config", font_percent: "0", chrome: "config", native_theme: "auto",
  window_scope: "workspace", hot_corner: "off", live_previews: "selected"
}

var LEGACY = { quattro: "snap", cyberpunk: "glitch", tron: "lightcycle", elegant: "silk" }

var CONFIG_DEFAULTS = {
  opacity: 0.94, animation_duration: 180, layout: "stage", font_family: "JetBrainsMono Nerd Font", font_scale: 1,
  chrome: "radiant", rounding: -1, border_size: -1, border_color: "auto", effects: "auto",
  spacing: 1.0, shelf: "auto", window_navigation: "list", shelf_navigation: "occupied",
  shortcut_enabled: 1, vim_keys: 0, tab_cycles_windows: 0, label_key: ";"
}

var CONFIG_RULES = {
  font_scale: [0.75, 2], opacity: [0, 1], animation_duration: [0, 2000], rounding: [-1, 40], border_size: [-1, 12], spacing: [0.5, 2],
  shortcut_enabled: [0, 1], vim_keys: [0, 1], tab_cycles_windows: [0, 1],
  layout: ["stage", "workspace_wall", "carousel", "ribbon"], chrome: ["radiant", "native", "flat"],
  effects: ["auto", "on", "off"], shelf: ["auto", "always", "hidden"], window_navigation: ["list", "spatial"],
  shelf_navigation: ["occupied", "all"],
  // Jump labels: punctuation only, so no letter, digit or / is taken.
  label_key: [";", "'", ",", ".", "[", "]", "\\", "-", "="]
}

function lines(text) {
  var out = {}
  var list = String(text || "").split(/\r?\n/)
  for (var i = 0; i < list.length && i < 200; i++) {
    var line = list[i].replace(/#.*$/, "").trim()
    var m = /^([a-z_]+)\s*=\s*(.*)$/.exec(line)
    if (m) out[m[1]] = m[2].trim().slice(0, 120)
  }
  return out
}

function parsePrefs(text) {
  var raw = lines(text)
  var out = {}
  for (var k in PREF_DEFAULTS) out[k] = PREF_DEFAULTS[k]
  for (var i = 0; i < ROWS.length; i++) {
    var row = ROWS[i]
    var v = raw[row.key]
    if (v === undefined) continue
    v = LEGACY[v] || v
    if (row.theme) { if (/^(auto|[a-z0-9][a-z0-9._-]{0,63})$/i.test(v)) out[row.key] = v }
    // A strict row takes only its own values; the others also take "config".
    else if ((v === "config" && row.key !== "font_percent" && !row.strict) || row.values.indexOf(v) !== -1) out[row.key] = v
  }
  if (out.window_view === "config") out.window_view = "spatial"
  return out
}

function serializePrefs(p) {
  var s = "# hypr-radiant preferences\n"
  for (var i = 0; i < ROWS.length; i++) s += ROWS[i].key + " = " + (p[ROWS[i].key] || PREF_DEFAULTS[ROWS[i].key]) + "\n"
  return s
}

// The file as it was, with only the keys in `changes` rewritten in place
// (or added at the end). Comments, unknown keys and their order stay.
function mergePrefs(text, changes) {
  var lines = String(text || "").split("\n")
  if (lines.length && lines[lines.length - 1] === "") lines.pop()
  if (!lines.length) lines = ["# hypr-radiant preferences"]
  var done = {}
  for (var i = 0; i < lines.length; i++) {
    var m = /^(\s*)([a-z_]+)(\s*=\s*)([^#]*?)(\s*#.*)?$/.exec(lines[i])
    if (!m || !Object.prototype.hasOwnProperty.call(changes, m[2])) continue
    if (done[m[2]]) { lines.splice(i--, 1); continue }
    lines[i] = m[1] + m[2] + m[3] + changes[m[2]] + (m[5] || "")
    done[m[2]] = true
  }
  for (var k in changes) if (!done[k] && /^[a-z_]+$/.test(k)) lines.push(k + " = " + changes[k])
  return lines.join("\n") + "\n"
}

function parseConfig(text) {
  var raw = lines(text)
  var out = {}
  for (var k in CONFIG_DEFAULTS) out[k] = CONFIG_DEFAULTS[k]
  for (var key in raw) {
    if (!(key in CONFIG_DEFAULTS)) continue
    var rule = CONFIG_RULES[key], v = raw[key]
    if (Array.isArray(rule) && typeof rule[0] === "number") {
      if (!v) continue
      var n = Number(v)
      if (isFinite(n)) out[key] = Math.max(rule[0], Math.min(rule[1], n))
    } else if (Array.isArray(rule)) {
      if (rule.indexOf(v) !== -1) out[key] = v
    } else if (key === "border_color") {
      if (v === "auto" || /^#?[0-9a-f]{6}([0-9a-f]{2})?$/i.test(v)) out[key] = v
    } else if (key === "font_family") {
      if (/^[\w .-]{1,64}$/.test(v)) out[key] = v
    }
  }
  return out
}

// What's in effect: a panel choice unless it says "config".
function effective(prefs, config) {
  var layout = prefs.workspace_view === "config" ? config.layout : prefs.workspace_view
  return {
    layout: layout,
    windows: prefs.window_view || "spatial",
    shelf: prefs.shelf === "config" ? config.shelf : prefs.shelf,
    navigation: prefs.window_navigation === "config" ? config.window_navigation : prefs.window_navigation,
    motion: prefs.motion,
    fontScale: Number(prefs.font_percent) / 100 || config.font_scale,
    chrome: prefs.chrome === "config" ? config.chrome : prefs.chrome,
    theme: prefs.native_theme,
    scope: prefs.window_scope === "all" ? "all" : "workspace"
  }
}

function visibleRows(layout) {
  return ROWS.filter(function(r) { return !r.stageOnly || layout === "stage" })
}

// Left/Right on a row: the next value, wrapping. The WORKSPACE row has no
// CONFIG; from config it steps from the effective layout.
function step(row, current, delta, effectiveValue) {
  var values = row.values
  var at = values.indexOf(current)
  if (at === -1) at = Math.max(0, values.indexOf(effectiveValue))
  return values[(at + delta + values.length) % values.length]
}
