.pragma library

// Hyprland can report the modifier itself with or without the Super mask.
// Also recognise physical XKB keycodes for left Super and R.
function choose(json) {
  var binds
  try { binds = JSON.parse(json) } catch (e) { return "" }
  if (!Array.isArray(binds)) return ""
  var tap = true, r = true
  for (var i = 0; i < binds.length; i++) {
    var b = binds[i]
    if (!b || typeof b.modmask !== "number") return ""
    if (b.modmask !== 64 && b.modmask !== 0) continue
    var key = String(b.key || "").toUpperCase()
    var code = Number(b.keycode || key.replace(/^CODE:/, ""))
    if (key === "SUPER" || key === "SUPER_L" || key === "META_L" || code === 133) tap = false
    if (b.modmask !== 64) continue
    if (key === "R" || code === 27) r = false
  }
  return tap ? "Super_L" : r ? "R" : ""
}

// Keep the handle in Hyprland's Lua state. Never unbind by chord, which
// could delete a user's replacement binding after a reload.
function binding(key) {
  var body = 'local b = omarchy_radiant_bind; if b and tostring(b) ~= "HL.Keybind(expired)" then b:remove() end; omarchy_radiant_bind = nil;'
  // A modifier-only release binding lets Hyprland cancel the tap when
  // another key is pressed while Super is held.
  if (key === "Super_L" || key === "R") {
    var chord = key === "Super_L" ? "Super_L" : "SUPER + R"
    var release = key === "Super_L" ? "release = true, " : ""
    body += ' omarchy_radiant_bind = hl.bind("' + chord + '", hl.dsp.global("omarchy-radiant:toggle"), { ' + release + 'description = "Radiant overview" });'
  }
  return "function() " + body + " end"
}
