extends RefCounted
## Content of the "?" help sheet. sheets.gd opens it as a bottom sheet and calls fill():
## how to play in three drawn steps, a key for every mark the board can show, and "Why?"
## for the last hint. The icons are drawn with the board's own colours and shapes, so each
## matches what the play screen shows. Static only; holds no state.

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const NO_WHY := "Press Hint and the pit worth playing gets a pale ring."
const STEPS := [
	["lift", "Tap a pit to lift its stones."],
	["sow", "They drop one by one, to the right."],
	["store", "Last stone in your store: go again."],
]
## Key rows: icon kind, accessible icon name, and the line beside it.
const KEYS := [
	["preview", "Sun ring icon", "Sun ring: where the last stone lands. Tap again to sow."],
	["hint", "Pale ring icon", "Pale ring: the hint"],
	["lifted", "Broken ring icon", "Broken ring: where the computer lifted"],
	["landed", "Diamond icon", "Diamond: where its last stone landed"],
	["capture", "Triple ring icon", "Triple ring: stones just captured"],
]
const ART := Vector2(56, 48)


## A tiny drawn icon: a sand pit with the mark (or step) it explains.
class Icon extends Control:
	var kind := ""

	func _init(k: String = "") -> void:
		kind = k
		custom_minimum_size = Vector2(56, 48)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _ready() -> void:
		queue_redraw()

	func _pit(c: Vector2, r: float, stones: int = 0) -> void:
		draw_circle(c, r + 2.0, P.SAND_EDGE)
		draw_circle(c, r, P.SAND)
		for k in stones:
			var a := TAU * float(k) / float(maxi(stones, 1))
			var pos := c + Vector2(cos(a), sin(a)) * r * 0.42
			draw_circle(pos, 3.6, P.GLASS[k % P.GLASS.size()])

	func _draw() -> void:
		var c := Vector2(28, 24)
		match kind:
			"lift":
				_pit(c + Vector2(0, 6), 14.0, 3)
				draw_line(c + Vector2(0, -8), c + Vector2(0, -20), P.SHELL, 3.0)
				draw_line(c + Vector2(0, -20), c + Vector2(-5, -14), P.SHELL, 3.0)
				draw_line(c + Vector2(0, -20), c + Vector2(5, -14), P.SHELL, 3.0)
			"sow":
				for i in 3:
					_pit(Vector2(10 + i * 18, 26), 7.5, 1 if i > 0 else 0)
				draw_dashed_line(Vector2(6, 10), Vector2(46, 10), P.SUN, 2.0, 5.0)
				draw_circle(Vector2(46, 10), 3.5, P.SUN)
			"store":
				_pit(Vector2(14, 24), 10.0, 1)
				var store := Rect2(34, 6, 18, 36)
				draw_rect(store, P.SAND)
				draw_rect(store, P.SUN, false, 3.0)
				draw_dashed_line(Vector2(22, 24), Vector2(34, 24), P.SUN, 2.0, 4.0)
			"preview":
				_pit(c, 14.0)
				draw_arc(c, 17.0, 0.0, TAU, 40, P.SUN, 3.0)
			"hint":
				_pit(c, 14.0)
				draw_arc(c, 20.0, 0.0, TAU, 40, P.FOAM, 3.0)
			"lifted":
				_pit(c, 14.0)
				for k in 3:
					var a0 := TAU * float(k) / 3.0
					draw_arc(c, 18.0, a0, a0 + PI / 3.0, 12, P.FOAM, 2.5)
			"landed":
				_pit(c, 14.0)
				var pts := PackedVector2Array([c + Vector2(0, -8), c + Vector2(8, 0), c + Vector2(0, 8), c + Vector2(-8, 0), c + Vector2(0, -8)])
				draw_polyline(pts, P.BARK, 2.5)
			"capture":
				_pit(c, 14.0)
				draw_arc(c, 16.5, 0.0, TAU, 40, P.BARK, 1.5)
				draw_arc(c, 19.0, 0.0, TAU, 40, P.SUN, 3.0)
				draw_arc(c, 21.5, 0.0, TAU, 40, P.BARK, 1.5)


static func fill(inner: VBoxContainer, g: Control, why: String) -> void:
	Look.label(inner, "How to play", g.f_display, 28, P.SHELL)
	for k in STEPS.size():
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		row.accessibility_name = String(STEPS[k][1])
		inner.add_child(row)
		var icon := Icon.new(String(STEPS[k][0]))
		icon.accessibility_name = "Step %d illustration" % (k + 1)
		row.add_child(icon)
		Look.label(row, String(STEPS[k][1]), g.f_ui, 17, P.SHELL)
	_caps(inner, g, "On the board")
	for key in KEYS:
		inner.add_child(_key_row(g, key))
	_caps(inner, g, "Why?")
	var line := Look.label(inner, why if why != "" else NO_WHY, g.f_ui, 17, P.SHELL)
	line.name = "WhyLabel"


static func _caps(inner: VBoxContainer, g: Control, text: String) -> void:
	var l := Look.label(inner, text, g.f_ui_bold, 16, P.FOAM)
	l.uppercase = true


static func _key_row(g: Control, key: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = String(key[2])
	var icon := Icon.new(String(key[0]))
	icon.accessibility_name = String(key[1])
	row.add_child(icon)
	Look.label(row, String(key[2]), g.f_ui, 17, P.SHELL)
	return row
