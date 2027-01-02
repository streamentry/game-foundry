extends RefCounted
## The "?" sheet: how to play in three steps, what each mark means, and the last hint.

const Look = preload("res://scripts/kit/skin.gd")

const PLUM := Color("#3F2342")
const BLUSH := Color("#EBC9C0")
const MUTED := Color("#6E5A6C")

const STEPS := [
	"1. Answer a clue. Its letters fly into the note.",
	"2. Guess a word in the note. Tap a letter there and type.",
	"3. The first letters of the answers spell a hidden title.",
]
## [mark, what it means].
const KEY := [
	["tag", "The small letter says which clue fills the space."],
	["picked", "Pink: the clue you are on."],
	["here", "Framed: your next letter goes here."],
	["bad", "Thick line: Check found a wrong letter."],
]
const NAMES := {"tag": "A letter over a space", "picked": "Pink space",
	"here": "Framed space", "bad": "Thick underline"}


static func fill(v: VBoxContainer, fonts: Dictionary, last_hint: String, height: float) -> void:
	Look.label(v, "How to play", fonts["serif_bold"], 28, PLUM)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, minf(height * 0.6, 420))
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 10)
	sc.add_child(inner)
	for step in STEPS:
		Look.label(inner, step, fonts["ui"], 18, PLUM)
	for entry in KEY:
		var row := HBoxContainer.new()
		row.name = "Key_" + entry[0]
		row.add_theme_constant_override("separation", 12)
		inner.add_child(row)
		row.add_child(_mark(entry[0], fonts["ui_bold"]))
		var text := Look.label(row, entry[1], fonts["ui"], 17, PLUM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Look.label(inner, "Why the last hint?", fonts["ui_bold"], 17, MUTED)
	var why := "No hint used on this note yet." if last_hint == "" \
		else last_hint + " A hint writes the right letter at your place."
	var label := Look.label(inner, why, fonts["ui"], 17, PLUM)
	label.name = "Why"


static func _mark(kind: String, font: Font) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(28, 40)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.accessibility_name = NAMES[kind]
	c.draw.connect(func() -> void:
		var box := Rect2(3, 4, 22, 32)
		if kind == "picked" or kind == "here":
			c.draw_rect(box, BLUSH)
		if kind == "here":
			c.draw_rect(box, PLUM, false, 2.0)
		else:
			var line := 4.0 if kind == "bad" else 2.0
			c.draw_rect(Rect2(box.position.x, box.end.y - line, box.size.x, line), PLUM)
		if kind == "tag":
			c.draw_string(font, Vector2(box.position.x, 20), "C", HORIZONTAL_ALIGNMENT_CENTER, box.size.x, 16, PLUM))
	return c
