import QtQuick
import qs.Commons
import "../lib/Geometry.js" as Geo
import "../lib/Theme.js" as Theme
import "../lib/Stub.js" as Stub

// One monitor of the overview: its backdrop, Stage (or Wall, Carousel,
// Ribbon), shelf, hint dock, and the search and preferences panels when the
// selection is here. Pointer input is hit-tested against the same rects that
// are drawn, as hypr-radiant does, instead of one MouseArea per card.
Item {
  id: fr

  property var radiant: null
  property string monitorName: ""

  readonly property var rad: radiant || Stub.radiant
  readonly property var mon: rad ? rad.monitorByName(monitorName) : null
  readonly property real fw: width
  readonly property real fh: height
  readonly property string layout: rad ? rad.layout : "stage"
  readonly property bool stageMode: layout === "stage"
  readonly property bool hasSelection: rad && rad.sel.monitor === monitorName
  readonly property int active: mon ? mon.active : -1
  readonly property int previewWs: rad ? rad.previewOf(monitorName) : -1
  readonly property var ent: rad ? rad.ent : Theme.entrance("config")

  // Windows on this monitor.
  readonly property var mine: rad && mon ? rad.windows.filter(function(w) { return w.monitor === mon.id }) : []
  function windowsOn(ws) { return mine.filter(function(w) { return w.workspace === ws }) }

  // Omarchy's block of ten workspaces for this monitor.
  readonly property int block: rad ? rad.blockFor(monitorName, active) : 0
  readonly property var idSet: !rad || !mon ? { ids: [], create: -1 }
    : stageMode ? Geo.shelfIds(monitorName, rad.workspaces, active, block)
    : layout === "workspace_wall" ? Geo.wallIds(monitorName, rad.workspaces, active, block)
    : Geo.sequenceIds(monitorName, rad.workspaces, active, block)
  readonly property var ids: idSet.ids
  readonly property int createId: idSet.create

  // ------------------------------------------------------------- Stage

  readonly property var geo: Geo.stageFrame(fw, fh, ids.length, Math.max(0, ids.indexOf(previewWs)))
  // All workspaces: every window on this monitor, grouped by workspace.
  readonly property bool allScope: !!rad && rad.scope === "all" && !rad.appFilter
  readonly property string arrangement: rad && rad.appFilter ? "uniform" : allScope ? "workspaces" : (rad ? rad.arrangement : "spatial")
  readonly property var stageList: !stageMode ? []
    : rad && rad.appFilter ? mine.filter(function(w) { return w.appClass === rad.appFilter })
    : allScope ? mine
    : windowsOn(previewWs)
  readonly property var groups: arrangement === "workspaces" ? Geo.workspaceGroups(stageList, geo.stage, fw, rad.expansion, ids) : null
  readonly property var rects: groups ? groups.rects : Geo.arrange(arrangement, stageList, geo.stage, fw, fh, rad.expansion)
  readonly property var listOrder: {
    if (stageMode) return arrangement === "grouped" || arrangement === "uniform" ? Geo.byClass(stageList)
      : arrangement === "workspaces" ? Geo.byWorkspace(stageList, ids) : Geo.stageOrder(stageList)
    var ws = rad ? rad.sel.ws : -1
    return windowsOn(ws).sort(function(a, b) { return String(a.stableId) < String(b.stableId) ? -1 : 1 })
  }

  readonly property real shelfP: shelfT.value
  readonly property real pushP: pushT.value
  readonly property real openP: rad ? rad.openP : 0
  readonly property real contentAlpha: openP * (rad && rad.searching && hasSelection ? (stageMode ? 0.16 : 0.07) : 1)
  readonly property var displayed: Geo.lerpRect(geo.collapsed, geo.stage, shelfP)
  readonly property var pushed: {
    var r = Geo.scaled(displayed, Geo.lerp(ent.stageScale, 1, pushP), 0)
    r.x += (1 - pushP) * (ent.stageAltH ? 0 : ent.stageH)
    r.y += (1 - pushP) * ent.stageV
    return r
  }
  readonly property real railOffset: -(1 - shelfP) * (geo.rail.y + geo.rail.h + 14) - (1 - openP) * 18
  readonly property real railAlpha: contentAlpha * Math.max(0, Math.min(1, 1.8 * shelfP))

  function show(r) { return Geo.remap(r, geo.stage, pushed) }

  // A stage window's drawn rect, with every modifier.
  function cardRect(w, index) {
    var base = rects[w.key]
    if (!base) return null
    var r = show(base)
    if (ent.stageAltH) r.x += (Number(w.stableId) % 2 === 0 ? -72 : 72) * (1 - pushP)
    var selected = rad.sel.kind === "window" && rad.sel.key === w.key && hasSelection
    if (selected) r = Geo.scaled(r, Geo.lerp(0.995, 1.014, rad.selP), -3 * rad.selP)
    if (pressKey === w.key && !rad.dragKey) r = Geo.scaled(r, Geo.lerp(1, 0.975, pressT.value), 1.5 * pressT.value)
    if (rad.dragKey === w.key) r = Geo.scaled(r, Geo.lerp(1, 0.93, rad.liftP), 0)
    if (rad.closingKey === w.key) r = Geo.scaled(r, Geo.lerp(0.84, 1, rad.closeP), 5 * (1 - rad.closeP))
    return r
  }

  // A window's drawn rect in any layout (its card, or its slot in a tile).
  function windowRect(key) {
    var w = rad.windowByKey(key)
    if (!w) return null
    if (stageMode) return cardRect(w, 0)
    var card = tileBase(w.workspace)
    return card ? (tileWindows(w.workspace, card)[key] || null) : null
  }

  // The window cards on this monitor, for jump labels: { key, rect }. A
  // Ribbon blade shows one window, and only that one gets a label.
  function labelItems() {
    var out = []
    if (stageMode) {
      for (var i = 0; i < stageList.length; i++) out.push({ key: stageList[i].key, rect: rects[stageList[i].key] || null })
      return out
    }
    for (var n = 0; n < ids.length; n++) {
      var id = ids[n]
      var card = tileBase(id)
      if (!card) continue
      var inside = tileWindows(id, card)
      var list = windowsOn(id).sort(function(a, b) { return String(a.stableId) < String(b.stableId) ? -1 : 1 })
      if (layout === "ribbon" && id !== tileLayout.hero) list = list.slice(0, 1)
      for (var j = 0; j < list.length; j++) out.push({ key: list[j].key, rect: inside[list[j].key] || card })
    }
    return out
  }

  function shelfCardRect(i) {
    var c = geo.cards[i]
    if (!c) return null
    return { x: c.x, y: c.y + railOffset, w: c.w, h: c.h }
  }

  // ------------------------------------------------- Wall, Carousel, Ribbon

  readonly property var tileLayout: {
    if (stageMode) return { cards: {}, hero: -1 }
    if (layout === "workspace_wall") return Geo.wall(fw, fh, ids, rad ? rad.config.spacing : 1)
    var hero = ids.indexOf(previewWs) !== -1 ? previewWs : (ids.indexOf(active) !== -1 ? active : ids[0])
    return layout === "carousel" ? Geo.carousel(fw, fh, ids, hero) : Geo.ribbon(fw, fh, ids, hero)
  }
  property var prevTiles: ({})

  // A tile's drawn rect at entrance progress `e`, before selection effects.
  function tileBase(id) {
    var to = tileLayout.cards[id]
    if (!to) return null
    var from = prevTiles[id]
    return from && pushP < 1 ? Geo.lerpRect(from, to, Theme.smoothstep(pushP)) : to
  }

  // Window rects inside a tile, in screen coordinates.
  function tileWindows(id, card) {
    var list = windowsOn(id)
    if (!list.length) return {}
    var wallCard = layout === "workspace_wall" ? card : Geo.wall(fw, fh, [id], rad ? rad.config.spacing : 1).cards[id]
    var inside = Geo.wallWindows(wallCard, list, 10 * (rad ? rad.config.spacing : 1), 22 * (rad ? rad.config.spacing : 1))
    if (layout === "workspace_wall") return inside
    var out = {}
    for (var k in inside) out[k] = Geo.remapRect(inside[k], wallCard, card)
    return out
  }

  // ------------------------------------------------------------- tweens

  Tween { id: shelfT; motion: rad ? rad.motion : "config" }
  Tween { id: pushT; motion: rad ? rad.motion : "config"; t: 1; from: 1; to: 1 }
  Tween { id: dockT; motion: rad ? rad.motion : "config" }
  Tween { id: revealT; motion: rad ? rad.motion : "config" }
  Tween { id: hotT; motion: rad ? rad.motion : "config" }
  Tween { id: pressT; motion: rad ? rad.motion : "config" }

  readonly property bool shelfWanted: rad ? rad.shelfShown(monitorName) && !(rad.prefsOpen && hasSelection) : false
  onShelfWantedChanged: shelfT.go(shelfWanted ? 1 : 0, rad.dur === 0 ? 0 : Math.max(90, Math.round(0.82 * rad.dur)))
  property bool dockWanted: false
  readonly property bool dockShown: (dockWanted || (rad && rad.prefsOpen && hasSelection)) && !(rad && rad.searching)
  onDockShownChanged: dockT.go(dockShown ? 1 : 0, rad.dur === 0 ? 0 : Math.max(90, Math.round(0.82 * rad.dur)))
  function showDock(v) { dockWanted = v }

  // Old stage windows while a push runs, drawn fading out.
  property var oldItems: []

  function replay(ms) {
    prevTiles = ({})
    oldItems = []
    pushT.replay(ms)
  }

  function beginPush() {
    if (pushT.running) return
    if (stageMode) {
      var items = []
      for (var i = 0; i < stageList.length; i++) {
        var r = cardRect(stageList[i], i)
        if (r) items.push({ window: stageList[i], rect: r })
      }
      oldItems = items
    } else {
      var prev = {}
      for (var k in tileLayout.cards) prev[k] = tileBase(Number(k))
      prevTiles = prev
    }
    pushT.replay(layout === "ribbon" ? Math.round(rad.dur * 0.68) : Math.round(rad.dur * 1.3))
  }

  Component.onCompleted: rad.registerFrame(monitorName, fr)
  Component.onDestruction: rad.unregisterFrame(monitorName, fr)
  onMonitorNameChanged: if (rad) rad.registerFrame(monitorName, fr)

  function takeKeys() { keys.forceActiveFocus() }

  // --------------------------------------------------------- navigation

  // Rects for nearest(): the shelf / tile cards by workspace id.
  function cardRects(onlyOccupied) {
    var out = {}
    var any = false
    for (var i = 0; i < ids.length; i++) {
      var id = ids[i]
      var r = stageMode ? geo.cards[i] : tileLayout.cards[id]
      if (!r) continue
      if (onlyOccupied && (id === createId || !windowsOn(id).length)) continue
      out[id] = r
      any = true
    }
    if (onlyOccupied && !any) return cardRects(false)
    if (onlyOccupied) {
      // The card we're on counts even when empty, so there's a "from".
      var at = ids.indexOf(rad.sel.ws)
      if (at !== -1 && !out[rad.sel.ws]) out[rad.sel.ws] = stageMode ? geo.cards[at] : tileLayout.cards[rad.sel.ws]
    }
    return out
  }

  function wsTarget(id) {
    return { monitor: monitorName, kind: id === createId ? "create" : "workspace", ws: id, key: "" }
  }

  function winTarget(w) {
    return { monitor: monitorName, kind: "window", ws: w.workspace, key: w.key }
  }

  function windowRects() {
    var out = {}
    if (stageMode) {
      for (var i = 0; i < stageList.length; i++) { var r = rects[stageList[i].key]; if (r) out[stageList[i].key] = r }
      return out
    }
    var card = tileLayout.cards[rad.sel.ws]
    return card ? tileWindows(rad.sel.ws, card) : {}
  }

  // hypr-radiant's moveSelection for this monitor.
  function moveFrom(s, dx, dy, spatial, allShelf) {
    var list = listOrder
    if (s.kind === "window") {
      var w = rad.windowByKey(s.key)
      if (spatial) {
        var to = Geo.spatialMove(windowRects(), s.key, dx, dy)
        if (to) return winTarget(rad.windowByKey(to))
        if (dy < 0) {
          var m = {}
          for (var k in rad.returnWindow) m[k] = rad.returnWindow[k]
          m[monitorName] = s.key
          rad.returnWindow = m
          return wsTarget(w ? w.workspace : previewWs)
        }
        if (dx === 0) return null
      } else if (dy !== 0) {
        var at = -1
        for (var i = 0; i < list.length; i++) if (list[i].key === s.key) at = i
        if (dy > 0) return at >= 0 && at < list.length - 1 ? winTarget(list[at + 1]) : null
        return at > 0 ? winTarget(list[at - 1]) : wsTarget(w ? w.workspace : previewWs)
      }
      // Left/Right from a window: as its workspace.
      s = wsTarget(w ? w.workspace : previewWs)
    }

    if (dy > 0) {
      // Down from a workspace: back to the remembered window, or the first.
      var back = rad.returnWindow[monitorName]
      if (spatial && back) {
        var bw = rad.windowByKey(back)
        if (bw && (stageMode ? stageList.indexOf(bw) !== -1 : bw.workspace === s.ws)) return winTarget(bw)
      }
      var first = stageMode ? list : windowsOn(s.ws).sort(function(a, b) { return String(a.stableId) < String(b.stableId) ? -1 : 1 })
      if (first.length) return winTarget(first[0])
      if (stageMode) return null
    }
    if (dy !== 0 && stageMode) return null

    if (!stageMode && layout !== "workspace_wall" && dx !== 0) {
      var at2 = ids.indexOf(s.ws)
      return wsTarget(ids[(at2 + dx + ids.length) % ids.length])
    }
    var rectsById = stageMode ? cardRects(!allShelf) : cardRects(false)
    var next = Geo.nearest(rectsById, String(s.ws), dx, dy, dx !== 0)
    return next === null ? null : wsTarget(Number(next))
  }

  // ---------------------------------------------------------- hit test

  // { kind: "close"|"window"|"workspace"|"create"|"stage", ws, key }
  function hit(x, y) {
    if (stageMode) {
      if (shelfP > 0.5) {
        for (var i = 0; i < ids.length; i++) {
          var c = shelfCardRect(i)
          if (c && Geo.contains(c, x, y)) return wsTarget(ids[i])
        }
      }
      var order = stageList.slice()
      for (var j = order.length - 1; j >= 0; j--) {
        var w = order[j]
        var base = rects[w.key]
        if (!base) continue
        var spot = Geo.closeSpot(base)
        if (spot && hoverKey === w.key) {
          var s = show(spot)
          if (Geo.contains(s, x, y)) return { monitor: monitorName, kind: "close", ws: w.workspace, key: w.key }
        }
        if (Geo.contains(show(base), x, y)) return winTarget(w)
      }
      if (Geo.contains(pushed, x, y)) return { monitor: monitorName, kind: "stage", ws: previewWs, key: "" }
      return null
    }
    for (var n = ids.length - 1; n >= 0; n--) {
      var id = ids[n]
      var card = tileBase(id)
      if (!card || !Geo.contains(card, x, y)) continue
      var isHero = id === tileLayout.hero
      if (layout === "workspace_wall" || (layout === "carousel") || isHero) {
        var inside = tileWindows(id, card)
        for (var key in inside) if (Geo.contains(inside[key], x, y)) return winTarget(rad.windowByKey(key))
      }
      return wsTarget(id)
    }
    return null
  }

  // ------------------------------------------------------------ pointer

  property string hoverKey: ""
  property string pressKey: ""
  property var pressTarget: null
  property real pressX: 0
  property real pressY: 0
  property bool dragging: false
  Connections {
    target: fr.rad
    ignoreUnknownSignals: true
    function onShownChanged() { if (!fr.rad.shown) { fr.dragging = false; fr.pressTarget = null; fr.pressKey = "" } }
  }
  property bool inShelfBand: false
  property bool inDockBand: false
  property real wheelSum: 0

  function sameTarget(a, b) {
    return a && b && a.kind === b.kind && a.ws === b.ws && a.key === b.key
  }

  function onPointer(x, y, pressed) {
    if (!rad.armed || !rad.opened || rad.quickKey) return
    if (!(rad.searching && hasSelection) && !(rad.prefsOpen && hasSelection)) {
      if (stageMode) {
        var band = y <= geo.rail.y + geo.rail.h + 20
        if (y <= 12) rad.setShelf(monitorName, true, true)
        else if (!pressed && inShelfBand && !band) rad.setShelf(monitorName, false, true)
        inShelfBand = band
      }
      var dband = y >= fh - 92
      if (y >= fh - 12) dockWanted = true
      else if (!pressed && inDockBand && !dband) dockWanted = false
      inDockBand = dband
    }
    if (rad.prefsOpen || rad.searching) return

    var h = hit(x, y)
    // Close button reveal: once on any card, kept card to card.
    var overCard = h && (h.kind === "window" || h.kind === "close") && stageMode && !rad.dragKey
    if (overCard) {
      if (hoverKey !== h.key) hoverKey = h.key
      revealT.go(1, 140)
    } else {
      revealT.go(0, 140)
      if (!rad.dragKey) hoverKey = ""
    }
    hotT.go(h && h.kind === "close" ? 1 : 0, 110)
    mouse.cursorShape = h && h.kind === "close" ? Qt.PointingHandCursor : Qt.ArrowCursor

    if (pressed) {
      if (!dragging && pressTarget && pressTarget.kind === "window" && Math.hypot(x - pressX, y - pressY) >= 8) startDrag(x, y)
      if (dragging) updateDrag(x, y, h)
      return
    }
    if (!h) return
    if (h.kind === "close") h = winTarget(rad.windowByKey(h.key))
    if (h.kind === "stage") h = wsTarget(previewWs)
    if (!sameTarget(h, rad.sel) || rad.sel.monitor !== monitorName) rad.select(h)
  }

  function startDrag(x, y) {
    var w = rad.windowByKey(pressTarget.key)
    if (!w) return
    var src = windowRect(w.key)
    if (!src) return
    dragging = true
    pressT.go(0, Math.round(0.22 * rad.dur))
    rad.dragKey = w.key
    rad.dragSource = { monitor: monitorName, rect: src, ws: w.workspace }
    rad.dragX = x
    rad.dragY = y
    rad.settle = null
    liftTween().go(1, Math.round(0.62 * rad.dur))
  }

  function liftTween() { return rad.liftTweenRef }

  function updateDrag(x, y, h) {
    rad.dragX = x
    rad.dragY = y
    var w = rad.windowByKey(rad.dragKey)
    var target = null
    if (h && w) {
      var ws = h.ws
      if (h.kind === "create") target = h
      else if (ws > 0 && ws !== w.workspace && h.kind !== "stage") target = wsTarget(ws)
    }
    var before = rad.dropTarget
    if (!sameTarget(target, before)) {
      rad.dropTarget = target
      if (target) { rad.dropTweenRef.replay(Math.round(0.78 * rad.dur)); rad.sel = target }
      else rad.dropTweenRef.go(0, Math.round(0.30 * rad.dur))
    }
  }

  function endDrag() {
    var target = rad.dropTarget
    var key = rad.dragKey
    var from = Geo.dragCard(rad.dragSource.rect, rad.dragX, rad.dragY, rad.liftP)
    var to
    if (target) {
      var card = stageMode ? shelfCardRect(ids.indexOf(target.ws)) : tileBase(target.ws)
      to = card ? Geo.landing(from, card) : from
      rad.sendWindow(key, target)
    } else {
      to = layout === "workspace_wall" ? rad.dragSource.rect : Geo.scaled(from, 0.86, 0)
    }
    rad.settle = { monitor: monitorName, from: from, to: to, window: rad.windowByKey(key), back: !target }
    rad.settleTweenRef.set(1)
    rad.settleTweenRef.go(0, Math.round((target ? 0.78 : 0.56) * rad.dur))
    rad.dragKey = ""
    rad.dropTarget = null
    rad.dropTweenRef.set(0)
    rad.liftTweenRef.set(0)
    dragging = false
    settleEnd.interval = Math.max(1, Math.round((target ? 0.78 : 0.56) * rad.dur))
    settleEnd.restart()
  }

  Timer { id: settleEnd; onTriggered: rad.settle = null }

  // ------------------------------------------------------------ drawing

  // Backdrop glass.
  Rectangle {
    anchors.fill: parent
    color: fr.stageMode ? rad.surf(0.055, 0.70) : rad.surf(0.055, 0.40, 0.08)
    opacity: fr.openP * rad.config.opacity
  }

  // Faint accent grid behind the stage.
  Item {
    anchors.fill: parent
    visible: fr.stageMode
    opacity: fr.contentAlpha
    Repeater {
      model: Math.ceil(fr.fw / 192) + 1
      Rectangle {
        required property int index
        x: index * 192; y: fr.displayed.y - 24
        width: 1; height: fr.displayed.h + 30
        color: rad.accent(0.018)
      }
    }
    Repeater {
      model: Math.max(0, Math.ceil(fr.displayed.h / 120))
      Rectangle {
        required property int index
        x: 0; y: fr.displayed.y + index * 120
        width: fr.fw; height: 1
        color: rad.accent(0.018)
      }
    }
  }

  // ---- Stage: the outgoing workspace during a push
  Repeater {
    model: fr.stageMode && fr.pushP < 1 ? fr.oldItems : []
    Item {
      required property var modelData
      readonly property var r: Geo.scaled(modelData.rect, Geo.lerp(1, 0.92, fr.pushP), 0)
      readonly property real a: fr.contentAlpha * (1 - fr.pushP)
      x: r.x; y: r.y; width: r.w; height: r.h
      Rectangle { x: 7; y: 10; width: parent.width; height: parent.height; radius: rad.radius(16); color: rad.shadow(0.72 * parent.a); visible: rad.effects }
      Rectangle { anchors.fill: parent; radius: rad.radius(14); color: rad.surf(0.12, parent.a) }
      Preview {
        anchors.fill: parent; anchors.margins: 2
        radius: rad.radius(14)
        window: modelData.window
        opacity: parent.a
      }
    }
  }

  // ---- Stage windows
  Repeater {
    model: fr.stageMode ? fr.stageList : []
    StageCard {
      required property var modelData
      required property int index
      radiant: fr.rad
      frame: fr
      window: modelData
      rect: fr.cardRect(modelData, index) || ({ x: 0, y: 0, w: 0, h: 0 })
      layoutRect: fr.rects[modelData.key] || null
      selected: fr.hasSelection && rad.sel.kind === "window" && rad.sel.key === modelData.key
      dragged: rad.dragKey === modelData.key
      closing: rad.closingKey === modelData.key
      hovered: fr.hoverKey === modelData.key && !rad.dragKey && !rad.searching && !rad.prefsOpen
      reveal: revealT.value
      hot: hotT.value
      cardAlpha: fr.contentAlpha * fr.pushP * (closing ? rad.closeP : 1)
      z: selected ? 2 : 1
    }
  }

  // ---- All workspaces: a header over each workspace's group
  Repeater {
    model: fr.groups ? fr.groups.cells : []
    Item {
      id: group
      required property var modelData
      readonly property var r: fr.show(modelData.header)
      readonly property bool current: modelData.ws === fr.active
      readonly property bool owns: fr.hasSelection && rad.sel.ws === modelData.ws
      x: r.x; y: r.y; width: r.w; height: r.h
      opacity: fr.contentAlpha * fr.pushP
      Text {
        x: 4; anchors.verticalCenter: parent.verticalCenter
        width: parent.width - 8
        elide: Text.ElideRight
        textFormat: Text.PlainText
        // Its slot in this monitor's ten, as on the bar; a visitor keeps its number.
        readonly property int shown: Geo.blockOf(group.modelData.ws) === fr.block ? Geo.slotOf(group.modelData.ws) : group.modelData.ws
        text: (shown < 10 ? "0" : "") + shown
        color: group.current || group.owns ? rad.accentLit(1) : rad.fg(0.82)
        font.family: rad.font
        font.pixelSize: rad.fontPx(13)
      }
      Rectangle {
        x: 4; y: parent.height - 3; width: parent.width - 8; height: 1
        color: group.current || group.owns ? rad.accent(0.42) : rad.fg(0.10)
      }
    }
  }

  Text {
    visible: fr.stageMode && fr.stageList.length === 0
    x: fr.pushed.x + (fr.pushed.w - width) / 2
    y: fr.pushed.y + (fr.pushed.h - height) / 2
    width: 180 * rad.expansion; height: 24 * rad.expansion
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    text: fr.allScope ? rad.t("stage.noWindows") : rad.t("stage.empty")
    color: rad.fg(0.42)
    opacity: fr.contentAlpha * fr.pushP
    font.family: rad.font
    font.pixelSize: rad.fontPx(12)
  }

  // ---- Stage shelf
  Item {
    anchors.fill: parent
    visible: fr.stageMode && fr.shelfP > 0.001
    z: 5

    Repeater {
      model: fr.stageMode && fr.shelfP > 0 ? fr.ids : []
      ShelfCard {
        required property int modelData
        required property int index
        radiant: fr.rad
        monitor: fr.mon
        ws: modelData
        isNew: modelData === fr.createId
        windows: fr.windowsOn(modelData)
        base: fr.shelfCardRect(index) || ({ x: 0, y: 0, w: 0, h: 0 })
        selected: fr.hasSelection && rad.sel.ws === modelData
        cardSelected: fr.hasSelection && rad.sel.ws === modelData && rad.sel.kind !== "window"
        current: modelData === fr.active
        drop: rad.dropTarget && rad.dropTarget.monitor === fr.monitorName && rad.dropTarget.ws === modelData ? rad.dropP : 0
        railAlpha: fr.railAlpha
        slideMs: Math.round(rad.dur * 1.3)
      }
    }

    Text {
      visible: fr.geo.overflowLeft
      x: fr.geo.rail.x + 5; y: fr.geo.rail.y + fr.railOffset + (fr.geo.rail.h - height) / 2
      textFormat: Text.PlainText; text: "‹"
      color: rad.fg(0.72); opacity: fr.railAlpha
      font.family: rad.font; font.pixelSize: rad.fontPx(18)
    }
    Text {
      visible: fr.geo.overflowRight
      x: fr.geo.rail.x + fr.geo.rail.w - 20; y: fr.geo.rail.y + fr.railOffset + (fr.geo.rail.h - height) / 2
      textFormat: Text.PlainText; text: "›"
      color: rad.fg(0.72); opacity: fr.railAlpha
      font.family: rad.font; font.pixelSize: rad.fontPx(18)
    }
  }

  // ---- Wall, Carousel, Ribbon
  Text {
    visible: fr.layout === "workspace_wall"
    readonly property var first: fr.ids.length ? fr.tileLayout.cards[fr.ids[0]] : null
    x: Math.max(38, first ? first.x : 38)
    y: Math.max(30, (first ? first.y : 88) - 58) + 10 * (1 - fr.pushP)
    textFormat: Text.PlainText
    text: rad.t("wall.title")
    color: rad.accentLit(1)
    opacity: fr.contentAlpha * Theme.smoothstep((fr.openP - 0.08) / 0.72)
    font.family: rad.font
    font.pixelSize: rad.fontPx(18)
  }

  Repeater {
    model: fr.stageMode ? [] : fr.ids
    Tile {
      required property int modelData
      required property int index
      radiant: fr.rad
      frame: fr
      ws: modelData
      order: index
      count: fr.ids.length
      isCreate: modelData === fr.createId
      z: modelData === fr.tileLayout.hero ? 3 : (fr.hasSelection && rad.sel.ws === modelData ? 2 : 1)
    }
  }

  // ---- The dragged card, and its landing
  DragCard {
    radiant: fr.rad
    frame: fr
    z: 20
  }

  // ---- Pointer
  MouseArea {
    id: mouse
    anchors.fill: parent
    z: 30
    enabled: rad.shown && !rad.closing
    hoverEnabled: true
    acceptedButtons: Qt.AllButtons

    onPositionChanged: function(event) { fr.onPointer(event.x, event.y, pressed) }
    onPressed: function(event) {
      if (event.button !== Qt.LeftButton || !rad.armed) return
      var h = fr.hit(event.x, event.y)
      fr.pressTarget = h
      fr.pressX = event.x
      fr.pressY = event.y
      fr.pressKey = h && h.kind === "window" ? h.key : ""
      if (fr.pressKey) pressT.go(1, Math.round(0.30 * rad.dur))
    }
    // Taken away mid-press (the overlay closed, a grab): drop the drag.
    onCanceled: { fr.pressTarget = null; fr.pressKey = ""; fr.dragging = false; pressT.go(0, 0) }
    onReleased: function(event) {
      if (event.button !== Qt.LeftButton) return
      var pressed = fr.pressTarget
      fr.pressTarget = null
      fr.pressKey = ""
      pressT.go(0, Math.round(0.22 * rad.dur))
      if (fr.dragging) { fr.endDrag(); return }
      if (!rad.armed || !pressed) return
      var h = fr.hit(event.x, event.y)
      if (!fr.sameTarget(h, pressed)) return
      if (h.kind === "close") rad.closeWindow(h.key)
      else if (h.kind === "stage") rad.activate(fr.wsTarget(fr.previewWs))
      else rad.activate(h)
    }
    onWheel: function(event) {
      if (!rad.armed || rad.prefsOpen || rad.searching) return
      var ctrl = (event.modifiers & Qt.ControlModifier) !== 0
      var wheel = event.pixelDelta.y === 0 && event.angleDelta.y !== 0
      if (ctrl && wheel) {
        if (!fr.hasSelection) rad.select(fr.wsTarget(fr.previewWs))
        rad.move(event.angleDelta.y > 0 ? -1 : 1, 0)
        return
      }
      fr.wheelSum += wheel ? event.angleDelta.y / 120 : event.pixelDelta.y / 10
      if (Math.abs(fr.wheelSum) >= 1) {
        if (fr.stageMode) rad.setShelf(fr.monitorName, fr.wheelSum > 0, true)
        fr.wheelSum = 0
      }
    }
  }

  // ---- Hint dock
  HintDock {
    radiant: fr.rad
    frameW: fr.fw
    frameH: fr.fh
    progress: dockT.value
    z: 40
  }

  // ---- Quick Look
  QuickLook {
    anchors.fill: parent
    radiant: fr.rad
    frame: fr
    z: 45
  }

  // ---- Search
  SearchPanel {
    anchors.fill: parent
    radiant: fr.rad
    visible: rad.searching && fr.hasSelection
    z: 50
  }

  // ---- Preferences
  PrefsPanel {
    anchors.fill: parent
    radiant: fr.rad
    visible: rad.prefsOpen && fr.hasSelection
    z: 60
  }

  Item {
    id: keys
    focus: true
    Keys.onPressed: function(event) { rad.handleKey(event) }
    Keys.onReleased: function(event) { rad.handleRelease(event) }
  }
}
