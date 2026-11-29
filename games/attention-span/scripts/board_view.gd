extends GridContainer
## Draws the 4x4 board from a state board array. Display only: it never decides
## rules. Every tile shows name + glyph + tier; noise tiles add pips and a number;
## focus tiles and the neighbours they pause get a heavy outline and the word "paused".
const Rules = preload("res://scripts/rules.gd")
const CELL_SIZE: Vector2 = Vector2(94, 112)
const GAP: int = 4
const INK: Color = Color("#1F2933")
const INK_WHITE: Color = Color("#FFFFFF")
const INK_MUTED: Color = Color("#4B5563")
const AURA_INK: Color = Color("#7A3E06")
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


## Small pip strip for the countdown. Drawn, not text, so it does not depend on glyph coverage.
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


func build() -> void:
	columns = Rules.SIZE
	add_theme_constant_override("h_separation", GAP)
	add_theme_constant_override("v_separation", GAP)
	cells.clear()
	for i in Rules.SIZE * Rules.SIZE:
		var cell := PanelContainer.new()
		cell.custom_minimum_size = CELL_SIZE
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
		_paint(cells[i], board[i], pace, aura.has(i))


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


func _label(text_value: String, color: Color, px: int = 16) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _box_style(bg: Color, edge: Color, width: int) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = edge
	shape.set_border_width_all(width)
	shape.set_corner_radius_all(12)
	shape.set_content_margin_all(2)
	return shape


func _paint(cell: PanelContainer, value: Variant, pace: String, aura: bool) -> void:
	var box: VBoxContainer = cell.get_child(0)
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()
	if value == null:
		cell.add_theme_stylebox_override("panel", _box_style(EMPTY_BG, EMPTY_BG, 1))
		cell.accessibility_name = "Empty square"
		box.add_child(_label("empty", INK_MUTED))
		return
	var tile: Dictionary = value
	var kind: String = str(tile["kind"])
	var tier: int = int(tile["tier"])
	if kind == "doom":
		cell.add_theme_stylebox_override("panel", _box_style(DOOM_BG, EDGE, 2))
		cell.accessibility_name = "Doomscroll, dead block"
		box.add_child(_label("Doomscroll", DOOM_INK))
		box.add_child(_label("× dead block", DOOM_INK))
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
	var name_text: String = Rules.tier_name(tier)
	var tier_line: String = "%s  tier %d" % [Rules.tier_glyph(tier), tier]
	cell.accessibility_name = "%s, tier %d%s" % [name_text, tier, ", paused" if aura else ""]
	box.add_child(_label(name_text, ink))
	box.add_child(_label(tier_line, ink))
	if tier <= Rules.NOISE_MAX:
		var pips := PipRow.new()
		pips.total = Rules.countdown(pace)
		pips.lit = int(tile["timer"])
		pips.ink = ink
		box.add_child(pips)
		var count_text: String = "%d left" % int(tile["timer"])
		if aura:
			count_text += ", paused"
		box.add_child(_label(count_text, ink))
	elif tier == Rules.THREAD:
		box.add_child(_label("no countdown", ink))
	else:
		box.add_child(_label("focus: pauses neighbours", ink))
