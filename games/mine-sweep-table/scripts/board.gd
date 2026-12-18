extends RefCounted
## The grid of squares. Cells are persistent Buttons laid out by hand inside `root`, so they can
## animate; they are rebuilt only when the board size changes. Cells are never smaller than 44 px
## at phone widths of 372 pt and up (see DESIGN.md for the limit below that).

const R = preload("res://scripts/rules.gd")
const Pal = preload("res://scripts/palette.gd")
const Cell = preload("res://scripts/cell.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const PAD := 3.0
const MIN_CELL := 38.0
const MAX_CELL := 66.0
const TOUCH := 44.0

var host = null
var root: Control = null
var frame: Panel = null
var cells: Array = []
var cols := 0
var rows := 0
var cs := TOUCH


func _init(h) -> void:
	host = h


func make_root() -> Control:
	root = Control.new()
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Pal.DUG
	sb.border_color = Pal.DUG_EDGE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.shadow_color = Pal.SHADOW
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	frame.add_theme_stylebox_override("panel", sb)
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	root.resized.connect(layout)
	return root


func rebuild(w: int, h: int) -> void:
	for c in cells:
		root.remove_child(c)
		c.queue_free()
	cells.clear()
	cols = w
	rows = h
	for i in w * h:
		var c := Cell.new()
		c.setup(host.f_num)
		c.tapped.connect(host.tap_cell.bind(i))
		c.held.connect(host.hold_cell.bind(i))
		root.add_child(c)
		cells.append(c)
	root.custom_minimum_size.y = rows * TOUCH + PAD * 2.0
	layout()


func layout() -> void:
	if cols == 0 or root == null:
		return
	var aw := root.size.x - PAD * 2.0
	var ah := root.size.y - PAD * 2.0
	cs = clampf(floorf(minf(aw / cols, ah / rows)), MIN_CELL, MAX_CELL)
	var bw := cs * cols
	var bh := cs * rows
	var x0 := floorf((root.size.x - bw) / 2.0)
	var y0 := floorf(maxf(PAD, (root.size.y - bh) / 2.0))
	frame.position = Vector2(x0 - PAD, y0 - PAD)
	frame.size = Vector2(bw + PAD * 2.0, bh + PAD * 2.0)
	for i in cells.size():
		var c: Control = cells[i]
		c.custom_minimum_size = Vector2(cs, cs)
		c.position = Vector2(x0 + (i % cols) * cs, y0 + (i / cols) * cs)
		c.size = Vector2(cs, cs)


func cell(i: int) -> Control:
	return cells[i] if i >= 0 and i < cells.size() else null


## Distance rank for reveal animations: how far each square is from `origin` on the grid.
func by_distance(list: Array, origin: int) -> Array:
	var ox := origin % cols
	var oy := origin / cols
	var out := list.duplicate()
	out.sort_custom(func(a: int, b: int) -> bool:
		var da := maxi(absi(a % cols - ox), absi(a / cols - oy))
		var db := maxi(absi(b % cols - ox), absi(b / cols - oy))
		return da < db if da != db else a < b)
	return out


func kind_of(st: Dictionary, i: int, cnt: Array, mine_at: Dictionary) -> String:
	var v: int = st["cells"][i]
	var lost: bool = st["phase"] == "lost"
	var mine := mine_at.has(i)
	if v == R.OPEN:
		if mine:
			return "boom"
		return "num" if int(cnt[i]) > 0 else "open"
	if v == R.FLAG:
		return ("wrong" if not mine else "flag") if lost else "flag"
	return "mine" if lost and mine else "hidden"


func describe(kind: String, n: int, i: int) -> String:
	var row := i / cols + 1
	var col := i % cols + 1
	match kind:
		"hidden":
			return I18n.t("Row %d, column %d, hidden square") % [row, col]
		"flag":
			return I18n.t("Row %d, column %d, flag") % [row, col]
		"num":
			if n == 1:
				return I18n.t("Row %d, column %d, 1 mine nearby") % [row, col]
			return I18n.t("Row %d, column %d, %d mines nearby") % [row, col, n]
		"open":
			return I18n.t("Row %d, column %d, empty, no mines nearby") % [row, col]
		"mine":
			return I18n.t("Row %d, column %d, mine") % [row, col]
		"cleared":
			return I18n.t("Row %d, column %d, mine, cleared") % [row, col]
		"boom":
			return I18n.t("Row %d, column %d, mine you dug") % [row, col]
	return I18n.t("Row %d, column %d, flag on a square with no mine") % [row, col]


func update(st: Dictionary, hint_cell: int, anchors: Array) -> void:
	if cells.size() != R.size(st):
		return
	var cnt := R.counts(st)
	var mine_at := {}
	for m in st["mines"]:
		mine_at[m] = true
	for i in cells.size():
		var c: Control = cells[i]
		var k := kind_of(st, i, cnt, mine_at)
		var n: int = maxi(0, int(cnt[i]))
		# A mine on a won board is a cleared mine: it blooms (state-derived, so a new board clears it).
		var bloomed: bool = st["phase"] == "won" and mine_at.has(i)
		c.kind = k
		c.num = n if k == "num" else 0
		c.lit = i == hint_cell
		c.clue = anchors.has(i)
		c.high_contrast = Display.high_contrast
		c.bloom = bloomed
		c.accessibility_name = describe("cleared" if bloomed else k, n, i)
		c.tooltip_text = ""
