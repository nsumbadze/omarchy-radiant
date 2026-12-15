.pragma library

// Jump labels: a short letter label on every window card; typing one goes
// to that window. Tested under node (test/labels.test.mjs).

// Home row first, then the rows above and below.
var LETTERS = "asdfghjklqwertyuiopzxcvbnm"
var VIM = "hjkl"

// The letters labels use; without h j k l when they move the selection.
function alphabet(vim) {
  return LETTERS.split("").filter(function(c) { return !vim || VIM.indexOf(c) === -1 })
}

// keys (in reading order) -> { key: label }. One letter each while there are
// enough letters, otherwise two letters each, so no label is the start of
// another and every label is typed with the same number of keys.
function assign(keys, vim) {
  var letters = alphabet(vim)
  var n = letters.length
  var out = {}
  var two = keys.length > n
  for (var i = 0; i < keys.length && i < n * n; i++) {
    out[keys[i]] = two ? letters[Math.floor(i / n)] + letters[i % n] : letters[i]
  }
  return out
}

// What a typed prefix picks: { key } when it is a whole label, and whether
// any label still starts with it.
function resolve(labels, prefix) {
  var p = String(prefix || "")
  var any = false
  for (var k in labels) {
    if (labels[k] === p) return { key: k, any: true }
    if (p && labels[k].indexOf(p) === 0) any = true
  }
  return { key: "", any: any }
}

// items: [{ key, rect }] -> keys in reading order: rows top to bottom (cards
// whose middles are within half a card's height share a row), then left to
// right.
function readingOrder(items) {
  var list = items.filter(function(it) { return it && it.rect }).map(function(it) {
    return { key: it.key, x: it.rect.x, cy: it.rect.y + it.rect.h / 2, h: Math.max(1, it.rect.h) }
  })
  list.sort(function(a, b) { return a.cy - b.cy || a.x - b.x })
  var rows = []
  for (var i = 0; i < list.length; i++) {
    var row = rows[rows.length - 1]
    if (row && list[i].cy - row.cy <= Math.min(row.h, list[i].h) / 2) row.items.push(list[i])
    else rows.push({ cy: list[i].cy, h: list[i].h, items: [list[i]] })
  }
  var out = []
  for (var r = 0; r < rows.length; r++) {
    rows[r].items.sort(function(a, b) { return a.x - b.x })
    for (var j = 0; j < rows[r].items.length; j++) out.push(rows[r].items[j].key)
  }
  return out
}

