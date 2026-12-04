extends RefCounted
## My pictures (read-only): the journey boards solved on this device, drawn as small pictures.
## A board counts as solved when it sits below the highest unlocked board (solving a board is
## what unlocks the next one) or when its number is in the saved milestone list. Nothing here
## writes any save; main.gd builds the sheet and frees it when closed.

const Factory = preload("res://scripts/level_factory.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Milestones = preload("res://scripts/milestones.gd")
const PAPER := Color("#F7F0E1")
const SURFACE := Color("#FFFBF2")
const SOFT := Color("#EAE1CB")
const INK := Color("#27343D")
const INK_MUTED := Color("#5B6670")
const ACCENT := Color("#C4452F")
const BORDER := Color("#6F7A83")
## Picture square in px, its inner padding and the gap between its squares.
const PICTURE := 88
const PAD := 6
const GAP := 1
## Width of one thumb column: three columns plus gaps fit a 375 px phone with 16 px margins.
const COLUMN := 104


## Board indices (0-based) solved on this device, as {index: true}. Boards below the highest
## unlocked board are solved; so is every badge key that is a whole number in range.
static func solved_set(unlocked: int, badge_keys: Array, count: int) -> Dictionary:
	var out: Dictionary = {}
	var top: int = clampi(unlocked, 1, count)
	for i in range(top - 1):
		out[i] = true
	for key in badge_keys:
		var text := str(key)
		if not text.is_valid_int():
			continue
		var n := text.to_int()
		if n >= 0 and n < count:
			out[n] = true
	return out


## The keys of the solved-board list in user://milestones.json, or [] when missing or unreadable.
static func milestone_keys() -> Array:
	if not FileAccess.file_exists(Milestones.PATH):
		return []
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(Milestones.PATH)) != OK:
		return []
	var raw: Variant = json.data
	if typeof(raw) == TYPE_DICTIONARY and raw.get("solved") is Array:
		return raw["solved"]
	return []


static func page_count(count: int) -> int:
	return int(ceil(float(count) / float(Chapters.SIZE)))


## One picture with its caption. Solved boards show the reference picture and their name;
## unsolved boards show a question mark and their number.
static func build_thumb(index: int, solved: bool) -> Control:
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(COLUMN, 0)
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_picture(index, solved))
	var caption := Label.new()
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.add_theme_font_size_override("font_size", 16)
	caption.add_theme_color_override("font_color", INK)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if solved:
		var board_name := str(Factory.make(index)["name"])
		caption.text = board_name
		box.accessibility_name = _t("%s, solved") % board_name
	else:
		caption.text = _t("Board %d") % (index + 1)
		box.accessibility_name = _t("Board %d, not solved yet") % (index + 1)
	box.add_child(caption)
	return box


static func _picture(index: int, solved: bool) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(PICTURE, PICTURE)
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shape := StyleBoxFlat.new()
	shape.bg_color = SURFACE
	shape.border_color = BORDER
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(8)
	panel.add_theme_stylebox_override("panel", shape)
	if solved:
		panel.add_child(_solution(index))
	else:
		var mark := Label.new()
		mark.text = "?"
		mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		mark.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		mark.add_theme_font_size_override("font_size", 22)
		mark.add_theme_color_override("font_color", INK_MUTED)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(mark)
	return panel


## The reference picture as squares: ACCENT for filled, SURFACE for empty.
static func _solution(index: int) -> CenterContainer:
	var n := int(Factory.make(index)["size"])
	var mask: Array = Factory.reference_solution(index)
	var cell := floori(float(PICTURE - 2 * PAD - (n - 1) * GAP) / float(n))
	var grid := GridContainer.new()
	grid.columns = n
	grid.add_theme_constant_override("h_separation", GAP)
	grid.add_theme_constant_override("v_separation", GAP)
	grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for value in mask:
		var tile := ColorRect.new()
		tile.custom_minimum_size = Vector2(cell, cell)
		tile.color = ACCENT if int(value) == 1 else SOFT
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		grid.add_child(tile)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(grid)
	return center


## Translated through the game's string table; English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
