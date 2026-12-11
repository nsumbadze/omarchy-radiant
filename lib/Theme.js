.pragma library

// Colours, glyphs and motion, as hypr-radiant's renderer has them
// (src/render/Theme.cpp, ChromeStyle.cpp, FadeAnimation.cpp). Colours here are
// plain { r, g, b, a } in 0..1 so node can test them; Radiant.qml turns them
// into Qt colours.

// "#rrggbb" / "#rrggbbaa" / Qt color-ish { r, g, b, a } -> { r, g, b, a }.
function rgba(c) {
  if (c && typeof c === "object") return { r: Number(c.r) || 0, g: Number(c.g) || 0, b: Number(c.b) || 0, a: c.a === undefined ? 1 : Number(c.a) }
  var m = /^#?([0-9a-f]{6})([0-9a-f]{2})?$/i.exec(String(c || "").trim())
  if (!m) return null
  var n = parseInt(m[1], 16)
  return { r: (n >> 16 & 255) / 255, g: (n >> 8 & 255) / 255, b: (n & 255) / 255, a: m[2] ? parseInt(m[2], 16) / 255 : 1 }
}

function withAlpha(c, a) {
  return { r: c.r, g: c.g, b: c.b, a: c.a * a }
}

// RGB toward `t` by `amount`, alpha kept.
function tint(c, t, amount) {
  var k = Math.max(0, Math.min(1, amount))
  return { r: c.r + (t.r - c.r) * k, g: c.g + (t.g - c.g) * k, b: c.b + (t.b - c.b) * k, a: c.a }
}

function isLight(bg) {
  return 0.2126 * bg.r + 0.7152 * bg.g + 0.0722 * bg.b > 0.5
}

// Every card, panel and pill: the background moved toward white (dark
// themes) or black (light themes) by `lift`.
function surface(bg, lift, alpha) {
  var target = isLight(bg) ? 0 : 1
  var k = Math.max(0, Math.min(1, lift))
  return {
    r: bg.r + (target - bg.r) * k,
    g: bg.g + (target - bg.g) * k,
    b: bg.b + (target - bg.b) * k,
    a: alpha === undefined ? 1 : alpha
  }
}

function lerpColor(a, b, t) {
  return { r: a.r + (b.r - a.r) * t, g: a.g + (b.g - a.g) * t, b: a.b + (b.b - a.b) * t, a: a.a + (b.a - a.a) * t }
}

var SHADOW = { r: 0, g: 0, b: 0, a: 0.45 }

// colors.toml -> { background, foreground, accent } (others ignored).
function parseColorsToml(text) {
  var out = {}
  var lines = String(text || "").split(/\r?\n/)
  for (var i = 0; i < lines.length && i < 400; i++) {
    var m = /^\s*(background|foreground|accent)\s*=\s*["']?(#?[0-9a-fA-F]{6,8})["']?\s*(#.*)?$/.exec(lines[i])
    if (m && !out[m[1]]) {
      var c = rgba(m[2])
      if (c) out[m[1]] = c
    }
  }
  return out.background && out.foreground && out.accent ? out : null
}

// "tokyo-night" -> "Tokyo Night".
function themeName(slug) {
  return String(slug).split("-").map(function(w) { return w ? w.charAt(0).toUpperCase() + w.slice(1) : w }).join(" ")
}

// App glyph by window class, first hit wins.
var GLYPHS = [
  [["firefox", "zen"], "\u{F0239}"],
  [["chrom", "browser"], "\u{F02AF}"],
  [["code", "editor", "opencode"], "\u{F0A1E}"],
  [["foot", "kitty", "ghostty", "alacritty", "term"], ""],
  [["discord", "slack", "chat"], "\u{F066F}"],
  [["nautilus", "thunar", "file"], "\u{F024B}"],
  [["spotify", "music"], "\u{F0386}"]
]

function appGlyph(cls) {
  var c = String(cls || "").toLowerCase()
  for (var i = 0; i < GLYPHS.length; i++) {
    for (var j = 0; j < GLYPHS[i][0].length; j++) if (c.indexOf(GLYPHS[i][0][j]) !== -1) return GLYPHS[i][1]
  }
  return "\u{F08C6}"
}

// "org.gnome.Nautilus" -> "Nautilus", "google-chrome" -> "Google chrome".
function appLabel(cls) {
  var c = String(cls || "")
  var last = c.slice(c.lastIndexOf(".") + 1).replace(/[-_]/g, " ")
  if (!last) return "Application"
  return last.charAt(0).toUpperCase() + last.slice(1)
}

// UTF-8 length, for the pill width.
function byteLength(text) {
  var s = String(text || ""), n = 0
  for (var i = 0; i < s.length; i++) {
    var c = s.charCodeAt(i)
    if (c < 0x80) n += 1
    else if (c < 0x800) n += 2
    else if (c >= 0xd800 && c <= 0xdbff) { n += 4; i++ }
    else n += 3
  }
  return Math.min(n, 256)
}

function windowLabel(w) {
  return (w && (w.title || w.appClass)) || "Window"
}

// ---------------------------------------------------------------- motion

// Motion profiles: duration factor and curve. D0 = animation_duration.
var MOTIONS = ["config", "snap", "glitch", "lightcycle", "silk", "reduced", "off"]

function duration(motion, d0, layout) {
  var d = Math.max(0, Math.min(2000, Number(d0)))
  var out
  if (motion === "snap") out = Math.min(2000, Math.round(d * 0.82))
  else if (motion === "glitch") out = Math.min(2000, Math.round(d * 1.22))
  else if (motion === "lightcycle") out = Math.min(2000, Math.round(d * 1.65))
  else if (motion === "silk") out = Math.min(2000, Math.round(d * 2.05))
  else if (motion === "reduced") out = Math.min(d, 90)
  else if (motion === "off") out = 0
  else out = d
  return layout === "ribbon" ? Math.min(out, 160) : out
}

function smoothstep(t) {
  t = Math.max(0, Math.min(1, t))
  return t * t * (3 - 2 * t)
}

// The eased value of linear progress `t` for a motion, `forward` when the
// value is rising.
function curve(motion, t, forward) {
  t = Math.max(0, Math.min(1, t))
  if (motion === "snap") return forward ? 1 - Math.pow(1 - t, 3) : t * t * t
  if (motion === "glitch") return t >= 1 ? 1 : Math.floor(t * 7) / 7 * 0.72 + t * 0.28
  if (motion === "lightcycle") return forward ? 1 - (1 - t) * (1 - t) : t * t
  if (motion === "silk") return t * t * t * (t * (6 * t - 15) + 10)
  return smoothstep(t)
}

// Per-profile entrance: card start scale, travels, stagger, and the stage
// push (stageStartScale, stage travel).
function entrance(motion) {
  switch (motion) {
  case "snap": return { startScale: 0.78, carouselV: 0, wallV: 0, h: 0, stagger: 0.045, stageScale: 1.20, stageV: 0, stageH: 0, altH: false, sweep: false, stageAltH: false }
  case "glitch": return { startScale: 1.0, carouselV: 8, wallV: 8, h: 64, stagger: 0.025, stageScale: 1.0, stageV: 0, stageH: 72, altH: true, sweep: false, stageAltH: true }
  case "lightcycle": return { startScale: 0.97, carouselV: 10, wallV: 10, h: 220, stagger: 0.09, stageScale: 1.0, stageV: 10, stageH: 220, altH: false, sweep: true, stageAltH: false }
  case "silk": return { startScale: 0.88, carouselV: 54, wallV: 54, h: 0, stagger: 0.18, stageScale: 0.90, stageV: 54, stageH: 0, altH: false, sweep: false, stageAltH: false }
  case "off": return { startScale: 1.0, carouselV: 0, wallV: 0, h: 0, stagger: 0, stageScale: 1.0, stageV: 0, stageH: 0, altH: false, sweep: false, stageAltH: false }
  default: return { startScale: 0.94, carouselV: 12, wallV: 28, h: 0, stagger: 0.13, stageScale: 1.08, stageV: 0, stageH: 0, altH: false, sweep: false, stageAltH: false, wallExtra: true }
  }
}

// ---------------------------------------------------------------- chrome

// Resolved chrome: rounding (-1 = each element's own radius), border size
// (-1 = element default), effects on/off.
function chrome(preset, rounding, borderSize, effects, desktop) {
  var out = { preset: preset, rounding: -1, border: -1, effects: true, desktop: false }
  if (preset === "native") {
    if (desktop && desktop.rounding >= 0) {
      out.rounding = Math.max(0, Math.min(40, desktop.rounding))
      out.border = Math.max(0, Math.min(12, desktop.border))
      out.desktop = true
    } else {
      out.rounding = 0
      out.border = 2
    }
    out.effects = false
  } else if (preset === "flat") {
    out.rounding = 0
    out.border = 2
    out.effects = false
  }
  if (rounding >= 0) out.rounding = Math.min(40, rounding)
  if (borderSize >= 0) out.border = Math.min(12, borderSize)
  if (effects === "on") out.effects = true
  else if (effects === "off") out.effects = false
  return out
}

// An element's radius under a chrome: its own Radiant radius unless the
// chrome sets one.
function radius(ch, own) {
  return ch && ch.rounding >= 0 ? ch.rounding : own
}

function border(ch, own) {
  return ch && ch.border >= 0 ? ch.border : own
}
