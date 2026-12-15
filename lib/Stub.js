.pragma library

// What components see for the controller in the moment before their
// `radiant` property is set: harmless values, so no binding throws.
function none() { return "transparent" }
var radiant = {
  sel: { monitor: "", kind: "", ws: -1, key: "" },
  config: { opacity: 0, spacing: 1, shelf_navigation: "occupied" },
  ent: { startScale: 1, carouselV: 0, wallV: 0, h: 0, stagger: 0, stageScale: 1, stageV: 0, stageH: 0, altH: false, sweep: false, stageAltH: false },
  pal: { background: { r: 0, g: 0, b: 0, a: 0 }, foreground: { r: 0, g: 0, b: 0, a: 0 }, accent: { r: 0, g: 0, b: 0, a: 0 } },
  ch: { rounding: -1, border: -1, effects: false, desktop: false },
  eff: { layout: "stage", chrome: "radiant" },
  prefs: {}, previews: {}, shelfOn: {}, shelfByKeys: {}, returnWindow: {}, frameMap: {},
  windows: [], workspaces: [], monitors: [], results: [], prefRows: [], themes: [],
  expansion: 1, fontPx: function(base) { return base },
  layout: "stage", motion: "config", dur: 0, d0: 0, font: "monospace", effects: false,
  opened: false, shown: false, closing: false, armed: false, searching: false, prefsOpen: false,
  query: "", searchIndex: 0, prefsFocus: 0, dragKey: "", dragSource: null, dropTarget: null, settle: null, closingKey: "",
  appFilter: "", arrangement: "spatial", scope: "workspace", liveAll: false, vim: false, tabCycles: false,
  labels: {}, labelPrefix: "", labelP: 0, labeling: false, labelKey: ";",
  quickKey: "", quickMonitor: "", quickFrom: null, quickP: 0,
  openP: 0, selP: 0, liftP: 0, dropP: 0, closeP: 0, settleP: 0,
  q: none, surf: none, accent: none, accentLit: none, fg: none, bg: none, shadow: none, selBorder: none,
  radius: function() { return 0 }, border: function() { return 0 },
  t: function() { return "" }, tn: function() { return "" },
  monitorByName: function() { return null }, windowByKey: function() { return null },
  previewOf: function() { return -1 }, shelfShown: function() { return false },
  registerFrame: function() {}, unregisterFrame: function() {},
  activate: function() {}, endQuickLook: function() {}
}
