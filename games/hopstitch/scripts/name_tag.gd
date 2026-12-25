extends PanelContainer
## A sewn-in name label beside each point. The side to move has a bold edge and a mark.

const Sewn = preload("res://scripts/sewn.gd")
const Look = preload("res://scripts/kit/skin.gd")
const R = preload("res://scripts/rules.gd")

var host = null
var side := 0
var name_label: Label
var face: Control


class Face:
	extends Control
	var kind := 0

	func _draw() -> void:
		Sewn.button(self, size / 2.0, minf(size.x, size.y) * 0.44, kind)


func setup(h, which: int) -> void:
	host = h
	side = which
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 5)
	add_child(row)
	var f := Face.new()
	f.kind = R.start_of(host.st, side)
	f.custom_minimum_size = Vector2(24, 24)
	f.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	f.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(f)
	face = f
	name_label = Look.label(row, host.side_name(side), host.f_ui_bold, 16, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	name_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	refresh()


func refresh() -> void:
	var pal: Dictionary = host.pal
	var active: bool = host.st["turn"] == side and not R.is_over(host.st) or host.st["winner"] == side
	var tall: bool = host.get_viewport_rect().size.y >= 780.0
	face.custom_minimum_size = Vector2(32, 32) if tall else Vector2(24, 24)
	var w := 3 if active else 1
	var pad := 7.0 - w
	add_theme_stylebox_override("panel", Look.box(pal["panel"], 6, pal["ink"] if active else pal["guide"], w,
		Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4(pad, pad - 4.0, pad + 2.0, pad - 4.0)))
	name_label.text = host.side_name(side)
	accessibility_name = "%s: %d / 10" % [name_label.text, R.home_count(host.st, side)]
