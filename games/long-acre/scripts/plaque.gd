extends PanelContainer
## One side's crop, name and field count. A heavy border marks whose turn it is.

const Field = preload("res://scripts/field.gd")
const Look = preload("res://scripts/kit/skin.gd")
const R = preload("res://scripts/rules.gd")
const Fit = preload("res://scripts/fit.gd")

var host = null
var side := 0
var name_label: Label
var count_label: Label
var swatch: Control


class Swatch:
	extends Control
	var owner_no := 1
	var pal: Dictionary = {}

	func _draw() -> void:
		Field.paint_crop(self, Rect2(Vector2.ZERO, size), owner_no, pal)


func setup(h, which: int) -> void:
	host = h
	side = which
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	add_child(row)
	var s := Swatch.new()
	s.owner_no = side + 1
	s.pal = host.pal
	s.custom_minimum_size = Vector2(34, 34)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(s)
	swatch = s
	name_label = Look.label(row, "", host.f_ui_bold, 18, host.pal["ink"])
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	count_label = Look.label(row, "0", host.f_num, 30, host.pal["ink"], HORIZONTAL_ALIGNMENT_RIGHT, false)
	count_label.size_flags_horizontal = Control.SIZE_SHRINK_END


func refresh() -> void:
	var view_h: float = host.get_viewport_rect().size.y
	var tall: bool = view_h >= 780.0
	var short := Fit.short(view_h)
	swatch.custom_minimum_size = Vector2(52, 52) if tall else Vector2(28, 28) if short else Vector2(34, 34)
	Fit.font_px(count_label, 26 if short else 30)
	var active: bool = host.st["turn"] == side and not R.is_over(host.st)
	var pal: Dictionary = host.pal
	# The width is kept in the padding, so a turn change never moves the text.
	var w := 3 if active else 1
	var pad := 11.0 - w
	var vpad := pad - (7.0 if short else 5.0)
	add_theme_stylebox_override("panel", Look.box(pal["panel"], 12, pal["ink"] if active else pal["guide"], w,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(pad, vpad, pad, vpad)))
	name_label.text = host.side_name(side)
	count_label.text = str(host.st["score"][side])
	accessibility_name = "%s: %d" % [name_label.text, host.st["score"][side]]
