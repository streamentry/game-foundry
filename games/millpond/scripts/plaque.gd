extends PanelContainer
## One side: its pebble, its name, its phase (placing, moving or flying) and nine pips for
## its stones. A heavy border marks whose turn it is.

const Board = preload("res://scripts/board.gd")
const Look = preload("res://scripts/kit/skin.gd")
const R = preload("res://scripts/rules.gd")

var host = null
var side := 0
var name_label: Label
var phase_label: Label
var pips: Control


class Swatch:
	extends Control
	var side := 0
	var pal: Dictionary = {}

	func _draw() -> void:
		Board.paint_stone(self, size / 2.0, minf(size.x, size.y) / 2.0 - 3.0, side, pal)


## Nine pips: a full pebble is on the board, a ring is still in the hand, a dash is lost.
class Pips:
	extends Control
	var side := 0
	var host = null

	func _draw() -> void:
		var st: Dictionary = host.st
		var pal: Dictionary = host.pal
		var on_board: int = R.count(st, side)
		var in_hand: int = st["hand"][side]
		var gap := minf(18.0, size.x / R.STONES)
		var r := minf(6.0, gap / 2.0 - 1.5)
		var rtl := is_layout_rtl()
		for i in R.STONES:
			var x := (i + 0.5) * gap
			var c := Vector2(size.x - x if rtl else x, size.y / 2.0)
			if i < on_board:
				draw_circle(c, r, pal["lime"] if side == 0 else pal["basalt"], true, -1.0, true)
				draw_arc(c, r, 0.0, TAU, 20, pal["lime_mark"] if side == 0 else pal["basalt_mark"], 1.5, true)
				if side == 1:
					draw_circle(c, r * 0.35, pal["basalt_mark"], true, -1.0, true)
				else:
					draw_line(c - Vector2(r * 0.7, 0), c + Vector2(r * 0.7, 0), pal["lime_mark"], 1.5, true)
			elif i < on_board + in_hand:
				draw_arc(c, r - 0.5, 0.0, TAU, 20, pal["ink"], 2.0, true)
			else:
				draw_line(c - Vector2(r * 0.6, 0), c + Vector2(r * 0.6, 0), pal["soft"], 2.0, true)


func setup(h, which: int) -> void:
	host = h
	side = which
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	add_child(col)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	col.add_child(row)
	var s := Swatch.new()
	s.side = side
	s.pal = host.pal
	s.custom_minimum_size = Vector2(38, 38)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(s)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", -3)
	words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(words)
	name_label = Look.label(words, "", host.f_ui_bold, 18, host.pal["ink"])
	phase_label = Look.label(words, "", host.f_ui, 16, host.pal["soft"])
	var p := Pips.new()
	p.side = side
	p.host = host
	p.custom_minimum_size = Vector2(9 * 12.0, 16)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(p)
	pips = p


func refresh() -> void:
	var st: Dictionary = host.st
	var active: bool = st["turn"] == side and not R.is_over(st)
	var pal: Dictionary = host.pal
	# The width is kept in the padding, so a turn change never moves the text.
	var w := 3 if active else 1
	var pad := 10.0 - w
	add_theme_stylebox_override("panel", Look.box(pal["panel"], 12, pal["ink"] if active else pal["guide"], w,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(pad, pad - 4.0, pad, pad - 3.0)))
	name_label.text = host.side_name(side)
	phase_label.text = host.phase_text(side)
	pips.queue_redraw()
	accessibility_name = "%s. %s. %s" % [name_label.text, phase_label.text,
		tr("On the board: %d. In the hand: %d. Lost: %d.") % [R.count(st, side), st["hand"][side], R.STONES - R.total(st, side)]]
