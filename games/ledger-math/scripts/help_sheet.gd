extends RefCounted
## The "?" help sheet content for Ledger: the rules in three drawn steps, a key to every
## mark on the page, and "Why?" for the last hint. Pure builders: sheets.gd owns the
## sheet card, this file only fills it. Icons are drawn with the same marks the page uses.
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

const ICON := Vector2(48, 48)
const NO_HINT := "Ask for a hint and its reason shows here."
## One entry per mark the page can show: [icon kind, key text]. Tests read this list.
const KEY := [
	["blank", "Empty square: tap it, then a tray number."],
	["written", "Your number: tap it to take it back."],
	["hatch", "Hatched square: nothing goes here."],
	["balanced", "Check mark: this line balances."],
	["unequal", "≠ and dashes: a finished line that does not balance."],
	["hint", "Tick in a corner: a hint wrote this number."],
	["struck", "Struck tray number: already written in."],
]
const STEPS := [
	["step_fill", "Every row and column is a sum. Fill each empty square from the tray."],
	["step_order", "× and ÷ are worked out before + and −."],
	["step_balance", "Every line must balance. Check shows any that do not."],
]


## Fills `v` (a VBoxContainer inside a sheet) with the help content.
## `why` is the last hint's sentence for this page ("" when none yet).
static func fill(v: Node, g: Control, why: String) -> void:
	Look.label(v, "How to play", g.f_serif_bold, 26, P.NAVY)
	for s in STEPS:
		_row(v, g, s[0], s[1])
	Look.label(v, "Key", g.f_serif_bold, 26, P.NAVY)
	for k in KEY:
		_row(v, g, k[0], k[1])
	Look.label(v, "Why?", g.f_serif_bold, 26, P.NAVY)
	var w := Look.label(v, why if why != "" else NO_HINT, g.f_ui, 18, P.NAVY)
	w.name = "WhyLabel"
	Look.label(v, "Saves on this device, plays offline, no timer.", g.f_ui, 16, P.GREY_INK)


static func _row(parent: Node, g: Control, kind: String, text: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var icon := Control.new()
	icon.custom_minimum_size = ICON
	icon.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.accessibility_name = text
	icon.set_meta("kind", kind)
	icon.draw.connect(_draw_icon.bind(icon, kind, g.f_serif_bold))
	row.add_child(icon)
	var l := Look.label(row, text, g.f_ui, 18, P.NAVY)
	l.name = "Text_" + kind


static func _draw_icon(c: Control, kind: String, f: Font) -> void:
	var s := ICON.x
	var box := Rect2(4, 4, s - 8, s - 8)
	match kind:
		"blank", "step_fill":
			c.draw_rect(box, P.SHEET)
			c.draw_rect(box, P.RULE, false, 2.0)
			if kind == "step_fill":
				_num(c, f, "7", box, P.NAVY)
		"written":
			c.draw_rect(box, P.SHEET)
			c.draw_rect(box, P.RULE, false, 2.0)
			_num(c, f, "6", box, P.NAVY)
		"hatch":
			c.draw_rect(box, P.PAPER)
			var k := -box.size.x
			while k < box.size.x:
				var x0 := maxf(0.0, -k)
				var x1 := minf(box.size.x, box.size.x - k)
				if x0 < x1:
					c.draw_line(box.position + Vector2(x0, x0 + k), box.position + Vector2(x1, x1 + k), P.HATCH, 1.0)
				k += 9.0
			c.draw_rect(box, P.RULE, false, 2.0)
		"balanced", "step_balance":
			c.draw_rect(box, P.SHEET)
			c.draw_rect(box, P.RULE, false, 2.0)
			c.draw_line(Vector2(8, s - 9), Vector2(s - 8, s - 9), P.LEDGER, 4.0)
			c.draw_polyline(PackedVector2Array([Vector2(s * 0.3, s * 0.5), Vector2(s * 0.45, s * 0.66),
				Vector2(s * 0.72, s * 0.3)]), P.LEDGER, 4.0)
		"unequal":
			c.draw_rect(box, P.SHEET)
			c.draw_rect(box, P.RULE, false, 2.0)
			_num(c, f, "≠", box, P.RED_INK)
			var x := 8.0
			while x < s - 8.0:
				c.draw_line(Vector2(x, s - 9), Vector2(minf(x + 7.0, s - 8.0), s - 9), P.RED_INK, 3.0)
				x += 11.0
		"hint":
			c.draw_rect(box, P.SHEET)
			c.draw_rect(box, P.RULE, false, 2.0)
			_num(c, f, "4", box, P.NAVY)
			c.draw_polyline(PackedVector2Array([Vector2(s * 0.66, s * 0.30), Vector2(s * 0.76, s * 0.42),
				Vector2(s * 0.90, s * 0.16)]), P.LEDGER, 3.0)
		"struck":
			c.draw_rect(box, P.PAPER)
			c.draw_rect(box, P.RULE, false, 2.0)
			_num(c, f, "9", box, P.GREY_INK)
			c.draw_line(Vector2(10, s * 0.5), Vector2(s - 10, s * 0.5), P.STRIKE, 3.0)
		"step_order":
			_num(c, f, "×÷", Rect2(0, 0, s, s * 0.55), P.NAVY)
			_num(c, f, "+−", Rect2(0, s * 0.45, s, s * 0.55), P.GREY_INK)


static func _num(c: Control, f: Font, text: String, r: Rect2, color: Color) -> void:
	var size := 22
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var asc := f.get_ascent(size)
	var h := f.get_height(size)
	c.draw_string(f, Vector2(r.position.x + (r.size.x - w) * 0.5, r.position.y + (r.size.y - h) * 0.5 + asc),
		text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)
