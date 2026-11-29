extends GridContainer
## Draws the 4x4 board from a state board array. Display only: it never decides
## rules. Every tile shows a drawn shape + name + tier number; noise tiles add pips and
## a count; focus tiles and the noise they pause get a heavy outline and the word "paused".
## Shapes are drawn, not typed, so no tile depends on glyph coverage in the font.
const Rules = preload("res://scripts/rules.gd")
const CELL_SIZE: Vector2 = Vector2(90, 94)
const TILE_PX_MAX: int = 22
## Hand-split lines for every tile. Engine word wrap is never used inside a tile:
## each entry below is one Label with autowrap off. Index is the tier (0 = Doomscroll).
const NAME_LINES: Array = [["Doom-", "scroll"], ["Clip"], ["Meme"], ["Hot", "Take"],
	["Thread"], ["Essay"], ["Book"], ["Long", "Read"], ["Deep", "Focus"]]
const THREAD_LINES: Array = ["no", "count-", "down"]
const FOCUS_LINES: Array = ["pauses", "nearby"]
const GAP: int = 4
const INK: Color = Color("#1F2933")
const INK_WHITE: Color = Color("#FFFFFF")
const INK_MUTED: Color = Color("#4B5563")
const AURA_EDGE: Color = Color("#9A4A07")
const EDGE: Color = Color("#8A8170")
const EMPTY_BG: Color = Color("#ECE7DB")
const DOOM_BG: Color = Color("#BDB6A8")
const DOOM_INK: Color = Color("#2F2A24")
const THREAD_BG: Color = Color("#DCEBE6")
const NOISE_BG: Array = [Color("#FBF1D2"), Color("#F7DCC4"), Color("#F1C7C0")]
## Focus tiers 5 to 8 (index tier - 5). Ink flips to white where the fill is dark.
const FOCUS_BG: Array = [Color("#9FD3C6"), Color("#5FA89A"), Color("#2A7568"), Color("#0F5E58")]
const FOCUS_INK: Array = [INK, INK, INK_WHITE, INK_WHITE]

var cells: Array = []
var reduced_motion: bool = false
## Text scale from the Text size control (1.0, 1.25 or 1.5). Set before build().
var font_scale: float = 1.0


## Small pip strip for the countdown. Drawn, not text.
class PipRow extends Control:
	var total: int = 4
	var lit: int = 4
	var ink: Color = Color.BLACK

	func _init() -> void:
		custom_minimum_size = Vector2(66, 14)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in total:
			var center: Vector2 = Vector2(5 + i * 11, 7)
			if i < lit:
				draw_circle(center, 4.5, ink)
			else:
				draw_arc(center, 4.0, 0.0, TAU, 16, ink, 1.5)


## One drawn mark per tier: 0 cross (Doomscroll), 1 square, 2 diamond, 3 triangle,
## 4 ring (Thread), 5 two bars (Essay), 6 book, 7 three bars (Long Read), 8 sun.
class TierMark extends Control:
	var tier: int = 1
	var ink: Color = Color.BLACK

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size / 2.0
		var r: float = minf(size.x, size.y) * 0.36
		var w: float = maxf(2.0, r * 0.4)
		match tier:
			0:
				draw_line(c + Vector2(-r, -r), c + Vector2(r, r), ink, w)
				draw_line(c + Vector2(r, -r), c + Vector2(-r, r), ink, w)
			1:
				draw_rect(Rect2(c - Vector2(r, r), Vector2(2.0 * r, 2.0 * r)), ink)
			2:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0),
					c + Vector2(0, r), c + Vector2(-r, 0)]), ink)
			3:
				draw_colored_polygon(PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, r),
					c + Vector2(-r, r)]), ink)
			4:
				draw_arc(c, r, 0.0, TAU, 24, ink, w)
			5:
				draw_line(c + Vector2(-r, -r * 0.5), c + Vector2(r, -r * 0.5), ink, w)
				draw_line(c + Vector2(-r, r * 0.5), c + Vector2(r, r * 0.5), ink, w)
			6:
				draw_rect(Rect2(c - Vector2(r, r), Vector2(2.0 * r, 2.0 * r)), ink, false, w)
				draw_line(c + Vector2(-r * 0.4, -r), c + Vector2(-r * 0.4, r), ink, w)
			7:
				for k in 3:
					var y: float = (k - 1) * r * 0.8
					draw_line(c + Vector2(-r, y), c + Vector2(r, y), ink, w)
			_:
				draw_circle(c, r * 0.55, ink)
				for k in 8:
					var a: float = TAU * k / 8.0
					draw_line(c + Vector2(cos(a), sin(a)) * r * 0.8,
						c + Vector2(cos(a), sin(a)) * r, ink, w)


func build() -> void:
	columns = Rules.SIZE
	add_theme_constant_override("h_separation", GAP)
	add_theme_constant_override("v_separation", GAP)
	cells.clear()
	for i in Rules.SIZE * Rules.SIZE:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = Vector2(CELL_SIZE.x, CELL_SIZE.y * font_scale)
		cell.pivot_offset = CELL_SIZE / 2.0
		cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.add_theme_constant_override("separation", 2)
		cell.add_child(box)
		add_child(cell)
		cells.append(cell)


func show_board(board: Array, pace: String) -> void:
	var aura: Array = Rules.aura_cells(board)
	for i in cells.size():
		_paint(cells[i], board[i], pace, aura.has(i), i)


## Short scale pop on changed cells. Skipped entirely under reduced motion.
func pulse(indices: Array) -> void:
	if reduced_motion:
		return
	for i in indices:
		var cell: Control = cells[int(i)]
		cell.pivot_offset = cell.size / 2.0
		var tw := cell.create_tween()
		cell.scale = Vector2(1.07, 1.07)
		tw.tween_property(cell, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK) \
			.set_ease(Tween.EASE_OUT)


func _px(base: int) -> int:
	return roundi(base * font_scale)


## One line of tile text. Autowrap is off: the caller has already split the text.
func _line(text_value: String, color: Color) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	## Tile text grows with the text size but stops at TILE_PX_MAX, so a 90 px cell still
	## holds "paused" with spare width. Every other label in the app scales in full.
	item.add_theme_font_size_override("font_size", mini(_px(16), TILE_PX_MAX))
	item.add_theme_color_override("font_color", color)
	return item


func _add_lines(box: VBoxContainer, lines: Array, color: Color) -> void:
	for line in lines:
		box.add_child(_line(str(line), color))


## Line for a row that sits beside a mark: it takes the rest of the row width.
func _row_label(text_value: String, color: Color) -> Label:
	var item := _line(text_value, color)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


func _mark(tier: int, color: Color) -> TierMark:
	var mark := TierMark.new()
	## Fixed size, so a word such as "block" still fits beside the mark at 150% text.
	var side: float = 16.0
	mark.custom_minimum_size = Vector2(side, side)
	mark.tier = tier
	mark.ink = color
	return mark


func _tier_row(tier: int, color: Color) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 6)
	row.add_child(_mark(tier, color))
	row.add_child(_row_label("tier %d" % tier, color))
	return row


func _box_style(bg: Color, edge: Color, width: int) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = edge
	shape.set_border_width_all(width)
	shape.set_corner_radius_all(12)
	shape.set_content_margin_all(2)
	return shape


## Spoken name for one cell, with its 1-based row and column.
static func cell_name(index: int, value: Variant, pace: String, aura: bool) -> String:
	var where: String = "Row %d, column %d: " % [index / Rules.SIZE + 1, index % Rules.SIZE + 1]
	if value == null:
		return where + "empty"
	var tile: Dictionary = value
	if str(tile["kind"]) == "doom":
		return where + "Doomscroll, blocked"
	var tier: int = int(tile["tier"])
	var text: String = "%s, tier %d" % [Rules.tier_name(tier), tier]
	if tier <= Rules.NOISE_MAX:
		var left: int = int(tile["timer"])
		text += ", rots in %d move%s" % [left, "" if left == 1 else "s"]
	elif tier == Rules.THREAD:
		text += ", no countdown"
	else:
		text += ", focus, pauses the noise beside it"
	if aura:
		text += ", paused by focus"
	return where + text


func _paint(cell: PanelContainer, value: Variant, pace: String, aura: bool, index: int) -> void:
	var box: VBoxContainer = cell.get_child(0)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	cell.accessibility_name = cell_name(index, value, pace, aura)
	if value == null:
		cell.add_theme_stylebox_override("panel", _box_style(EMPTY_BG, EMPTY_BG, 1))
		_add_lines(box, ["empty"], INK_MUTED)
		return
	var tile: Dictionary = value
	var kind: String = str(tile["kind"])
	var tier: int = int(tile["tier"])
	if kind == "doom":
		cell.add_theme_stylebox_override("panel", _box_style(DOOM_BG, EDGE, 2))
		_add_lines(box, NAME_LINES[0], DOOM_INK)
		var dead := HBoxContainer.new()
		dead.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dead.add_theme_constant_override("separation", 6)
		dead.add_child(_mark(0, DOOM_INK))
		dead.add_child(_row_label("dead", DOOM_INK))
		box.add_child(dead)
		_add_lines(box, ["block"], DOOM_INK)
		return
	var ink: Color = INK
	var bg: Color = THREAD_BG
	var edge: Color = EDGE
	var width: int = 1
	if tier <= Rules.NOISE_MAX:
		bg = NOISE_BG[tier - 1]
	elif tier >= Rules.FOCUS_MIN:
		bg = FOCUS_BG[tier - Rules.FOCUS_MIN]
		ink = FOCUS_INK[tier - Rules.FOCUS_MIN]
	if aura and tier <= Rules.NOISE_MAX:
		edge = AURA_EDGE
		width = 4
	cell.add_theme_stylebox_override("panel", _box_style(bg, edge, width))
	_add_lines(box, NAME_LINES[tier], ink)
	box.add_child(_tier_row(tier, ink))
	if tier <= Rules.NOISE_MAX:
		var pips := PipRow.new()
		pips.total = Rules.countdown(pace)
		pips.lit = int(tile["timer"])
		pips.ink = ink
		box.add_child(pips)
		var count_lines: Array = ["%d left" % int(tile["timer"])]
		if aura:
			count_lines.append("paused")
		_add_lines(box, count_lines, ink)
	elif tier == Rules.THREAD:
		_add_lines(box, THREAD_LINES, ink)
	else:
		_add_lines(box, FOCUS_LINES, ink)
