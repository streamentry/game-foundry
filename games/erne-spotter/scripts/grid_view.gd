extends Control
## The corner on screen: one button a square, sized to the room there is.

signal square_pressed(cell: Vector2i)

const MarkButton = preload("res://scripts/mark_button.gd")
const Palette = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

const MAX_CELL := 68.0
const GAP := 2.0

var pal: Dictionary = {}
var font: Font
var buttons := {}  # Vector2i -> MarkButton
var corner  # corner.gd
var cell_size := 0.0


func _ready() -> void:
	resized.connect(_place)


## Builds the squares of a new corner.
func open(next_corner, tokens: Dictionary, letter_font: Font) -> void:
	corner = next_corner
	pal = tokens
	font = letter_font
	for b in buttons.values():
		remove_child(b)
		b.queue_free()
	buttons.clear()
	var keys: Array = corner.cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.y < b.y or (a.y == b.y and a.x < b.x))
	for cell in keys:
		var b := MarkButton.new()
		b.name = "Cell_%d_%d" % [cell.x, cell.y]
		b.focus_mode = Control.FOCUS_ALL
		b.clip_text = true
		b.pressed.connect(func() -> void: square_pressed.emit(cell))
		add_child(b)
		buttons[cell] = b
	_place()
	refresh()


func _place() -> void:
	if corner == null or corner.size.x <= 0 or corner.size.y <= 0:
		return
	var room := size
	cell_size = floorf(minf((room.x - GAP * (corner.size.x - 1)) / corner.size.x,
		(room.y - GAP * (corner.size.y - 1)) / corner.size.y))
	cell_size = clampf(cell_size, 24.0, MAX_CELL)
	var whole := Vector2(corner.size) * (cell_size + GAP) - Vector2(GAP, GAP)
	var origin := ((room - whole) / 2.0).floor()
	for cell in buttons:
		var b: Button = buttons[cell]
		b.position = origin + Vector2(cell) * (cell_size + GAP)
		b.size = Vector2(cell_size, cell_size)
	refresh()


## Redraws every square from the corner's state.
func refresh() -> void:
	if corner == null or buttons.is_empty():
		return
	var word: Dictionary = corner.word()
	var wrong: bool = corner.shows_wrong()
	var px := int(clampf(cell_size * 0.56, 16.0, 38.0))
	for cell in buttons:
		var e: Dictionary = corner.cells[cell]
		var b = buttons[cell]
		var in_word: bool = (word["cells"] as Array).has(cell)
		var at_cursor: bool = cell == corner.cursor and not word["found"]
		var found: bool = corner.words_at(cell).any(func(i: int) -> bool: return corner.words[i]["found"])
		var fill: Color = pal["cell"]
		var ink: Color = pal["ink"]
		if found:
			fill = pal["found"]
		if in_word and not word["found"]:
			fill = pal["word"]
		if at_cursor:
			fill = pal["cursor"]
			ink = Palette.DARK_ON_CURSOR
		var mark := ""
		if wrong and in_word and not e["locked"]:
			mark = "wrong"
		elif e["peeked"]:
			mark = "peeked"
		elif found:
			mark = "found"
		_undress(b)
		b.text = e["typed"]
		Look.dress(b, {"normal": Look.box(fill, 6, pal["edge"], 1, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
			"hover": Look.box(fill, 6, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
			"pressed": Look.box(fill, 6, pal["ink"], 2, Color(0, 0, 0, 0), 0, Vector2.ZERO, Vector4.ZERO),
			"focus": Look.focus_ring(pal["ink"], 6)}, font, px)
		for item in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
			b.add_theme_color_override(item, ink)
		b.set_mark(mark, ink, at_cursor)
		b.accessibility_name = _spoken(cell, e, in_word)
		Display.apply(b)


## High contrast remembers a control's old colours; forget them before restyling it.
func _undress(b: Control) -> void:
	for key in [&"_display_colors", &"_display_boxes", &"_display_px"]:
		if b.has_meta(key):
			b.remove_meta(key)


func _spoken(cell: Vector2i, e: Dictionary, in_word: bool) -> String:
	var parts: Array = [I18n.t("Row %d, column %d") % [cell.y + 1, cell.x + 1]]
	parts.append(e["typed"] if e["typed"] != "" else I18n.t("empty"))
	if e["peeked"]:
		parts.append(I18n.t("Shown by a peek"))
	elif e["locked"]:
		parts.append(I18n.t("Found"))
	if in_word:
		parts.append(I18n.t("in the word being typed"))
	return ", ".join(PackedStringArray(parts))
