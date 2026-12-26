extends Control
## The ladder on the hill. From the top: the goal board, a bare rung for every step still free, the
## current word on four large tiles, and a plank for each word already climbed, START at the foot.
signal tile_pressed(index: int)

const Look = preload("res://scripts/look.gd")
const Rules = preload("res://scripts/rules.gd")
const GOAL_H := Vector2(46, 56)      ## least and most height, by the room there is
const CURRENT_H := Vector2(62, 78)
const PITCH := Vector2(20, 50)
const PITCH_WANTED := 36.0
const TIGHT := preload("res://theme/serif_tight.tres")
const Display = preload("res://scripts/display.gd")
const GAP := 8.0
const WIDE := 352.0

var level: Dictionary = {}
var path: Array = []
var solved := false
var tiles: Array[Button] = []
var goal_board: PanelContainer
var goal_plates: Array[PanelContainer] = []
var planks: Array = []          ## one PanelContainer for each climbed word below the current one, START first
var current_row: Control
var free_rungs := 0
var _flag: Control
var _pitch := 40.0
var _goal_h := 56.0
var _current_h := 78.0
var _bars: PackedFloat32Array = []
var _ends := Vector2.ZERO       ## top and foot of the rails
var _selected := -1
var _letters := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout_direction = Control.LAYOUT_DIRECTION_LTR   # the words are English in every language
	goal_board = PanelContainer.new()
	goal_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(goal_board)
	var row := _columns(goal_board)
	for i in 4:
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(Look.glyph("", 26, Look.SURFACE))
		row.add_child(box)
		goal_plates.append(box)
	_flag = Control.new()
	_flag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flag.draw.connect(_draw_flag)
	goal_board.add_child(_flag)
	current_row = Control.new()
	current_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(current_row)
	for i in 4:
		var tile := Button.new()
		tile.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		tile.add_theme_font_override("font", Look.SERIF)
		tile.add_theme_font_size_override("font_size", 36)
		tile.pressed.connect(func() -> void: tile_pressed.emit(i))
		var mark := Control.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mark.draw.connect(_draw_mark.bind(mark, i))
		tile.add_child(mark)
		current_row.add_child(tile)
		tiles.append(tile)
	resized.connect(_layout)


## Four equal letter columns; the same on every plank, so a change is easy to compare.
func _columns(parent: PanelContainer) -> HBoxContainer:
	var inset := MarginContainer.new()
	for side in ["margin_left", "margin_right"]:
		inset.add_theme_constant_override(side, 32)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(inset)
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", int(GAP))
	inset.add_child(row)
	return row


func show_ladder(new_level: Dictionary, new_path: Array) -> void:
	level = new_level
	path = new_path
	solved = Rules.complete(level, path)
	_selected = -1
	_letters = Rules.current(level, path)
	free_rungs = int(level["limit"]) - path.size()
	for plank in planks:
		remove_child(plank)
		plank.queue_free()
	planks.clear()
	var words: Array = [level["start"]] + path
	for i in path.size():
		planks.append(_plank(words[i], words[i - 1] if i > 0 else "", i))
	_paint_goal()
	_paint_tiles()
	_layout()


func _plank(word: String, before: String, step: int) -> PanelContainer:
	var plank := PanelContainer.new()
	plank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	plank.add_theme_stylebox_override("panel", Look.plate(Look.SIGN, 5, 2, Look.ACCENT if solved else Look.RAIL))
	var row := _columns(plank)
	for i in 4:
		var box := PanelContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var changed := before != "" and before[i] != word[i]
		box.add_theme_stylebox_override("panel", Look.plate(Look.CHANGED, 4, 1, Look.SURFACE) if changed else StyleBoxEmpty.new())
		var glyph := Look.glyph(word[i], 21, Look.SURFACE)
		glyph.add_theme_font_override("font", TIGHT)
		glyph.clip_text = true
		box.add_child(glyph)
		row.add_child(box)
	plank.accessibility_name = tr("START: %s") % word if step == 0 else tr("Step %d: %s") % [step, word]
	add_child(plank)
	return plank


## Chooses a tile (-1: none) and shows `letter` on it while the wheel turns.
func choose(index: int, letter := "") -> void:
	_selected = index
	var word := Rules.current(level, path)
	_letters = word
	if index >= 0 and letter != "":
		_letters = word.substr(0, index) + letter + word.substr(index + 1)
	_paint_goal()
	_paint_tiles()


func _paint_goal() -> void:
	goal_board.add_theme_stylebox_override("panel", Look.plate(Look.SIGN, 7, 4, Look.ACCENT if solved else Look.RAIL))
	var word: String = level["goal"]
	for i in 4:
		var match_here := _letters[i] == word[i]
		var glyph := goal_plates[i].get_child(0) as Label
		glyph.text = word[i]
		goal_plates[i].add_theme_stylebox_override("panel", Look.plate(Look.SURFACE, 5) if match_here else Look.plate(Look.SIGN, 5, 1, Color(Look.SURFACE, 0.35)))
		glyph.add_theme_color_override("font_color", Look.INK if match_here else Look.SURFACE)
		glyph.remove_meta(&"_display_colors")
	goal_board.accessibility_name = tr("Goal reached: %s") % word if solved else tr("GOAL: %s") % word
	_flag.queue_redraw()


func _paint_tiles() -> void:
	var word := Rules.current(level, path)
	var before := ""
	if not path.is_empty():
		before = level["start"] if path.size() == 1 else path[-2]
	for i in 4:
		var tile := tiles[i]
		var trying := _letters[i] != word[i]
		var red := trying or (before != "" and _selected != i and before[i] != word[i])
		var fill := Look.CHANGED if red else Look.SURFACE
		var edge := Look.ACCENT if i == _selected or solved else (Look.SURFACE if red else Look.RAIL)
		var box := Look.plate(fill, 9, 5 if i == _selected else (4 if solved else 2), edge)
		box.shadow_size = 5 if i == _selected else 2
		box.shadow_color = Color(0, 0, 0, 0.4)
		box.shadow_offset = Vector2(0, 3)
		Look.faces(tile, box, box, box, Look.ACCENT, 9)
		Look.ink(tile, Look.SURFACE if red else Look.INK, Look.SURFACE if red else Look.INK)
		tile.remove_meta(&"_display_colors")
		tile.text = _letters[i]
		tile.disabled = solved
		tile.accessibility_name = tr("Letter %d of 4: %s") % [i + 1, _letters[i]]
		tile.accessibility_description = tr("Chosen. Turn the wheel to change it.") if i == _selected else ""
		tile.get_child(0).queue_redraw()


## The height at which the ladder is comfortable; the wheel gives way until it has that.
func wanted_height(limit: int) -> float:
	return GOAL_H.y + CURRENT_H.y + 14.0 + limit * PITCH_WANTED


func _layout() -> void:
	if level.is_empty() or size.y <= 0.0:
		return
	var wide := minf(WIDE, size.x - 20.0)
	var left := (size.x - wide) / 2.0
	var limit := int(level["limit"])
	_goal_h = clampf(size.y * 0.15, GOAL_H.x, GOAL_H.y)
	_current_h = clampf(size.y * 0.2, CURRENT_H.x, CURRENT_H.y)
	_pitch = clampf((size.y - _goal_h - _current_h - 14.0) / limit, PITCH.x, PITCH.y)
	var y := size.y - 6.0
	_ends.y = size.y
	_bars.clear()
	var plank_h := minf(_pitch - (3.0 if _pitch < 30.0 else 5.0), 38.0)
	_fit_plank_letters(plank_h)
	for step in limit + 1:
		if step < path.size():
			y -= _pitch
			var plank: Control = planks[step]
			plank.size = Vector2(wide, plank_h)
			plank.position = Vector2(left, y + (_pitch - plank_h) / 2.0)
		elif step == path.size():
			y -= _current_h
			current_row.position = Vector2(left, y)
			current_row.size = Vector2(wide, _current_h)
		else:
			y -= _pitch
			_bars.append(y + _pitch / 2.0)
	y -= _goal_h + 4.0
	goal_board.size = Vector2(wide, _goal_h)
	goal_board.position = Vector2(left, y)
	_ends.x = y + _goal_h / 2.0
	var tile_w := (wide - 40.0 - 3.0 * GAP) / 4.0
	for i in 4:
		tiles[i].size = Vector2(tile_w, _current_h - 8.0)
		tiles[i].position = Vector2(20.0 + i * (tile_w + GAP), 4.0)
		tiles[i].custom_minimum_size = Vector2.ZERO
	queue_redraw()


## Letters on planks and the goal board follow the room; Larger text then asks for more, never too much.
func _fit_plank_letters(plank_h: float) -> void:
	var grow := Display.LARGE_SCALE if Display.large_text else 1.0
	var boxes: Array = []
	for plank in planks:
		boxes.append_array((plank as Control).find_children("*", "Label", true, false))
	for item in boxes:
		_letter_px(item, minf(21.0 * grow, plank_h - 7.0), grow)
	for plate in goal_plates:
		_letter_px(plate.get_child(0) as Label, minf(26.0 * grow, _goal_h - 22.0), grow)
	for tile in tiles:
		_letter_px(tile, minf(36.0 * grow, _current_h - 26.0), grow)


func _letter_px(item: Control, px: float, grow: float) -> void:
	var base := floori(px / grow + 0.01)   # display.gd multiplies this for Larger text
	item.set_meta(&"_display_px", base)
	item.add_theme_font_size_override("font_size", roundi(base * grow))


## Space above the goal board, for the picture behind it.
func goal_top() -> float:
	return goal_board.position.y


func pitch() -> float:
	return _pitch


func _draw() -> void:
	if level.is_empty():
		return
	var wide := minf(WIDE, size.x - 20.0)
	var left := (size.x - wide) / 2.0
	for x in [left + 9.0, left + wide - 9.0]:
		draw_line(Vector2(x, _ends.x), Vector2(x, _ends.y), Look.RAIL_DARK, 16.0)
		draw_line(Vector2(x - 1.0, _ends.x), Vector2(x - 1.0, _ends.y), Look.ACCENT if solved else Look.RAIL, 11.0)
	for y in _bars:
		draw_line(Vector2(left + 4.0, y + 2.0), Vector2(left + wide - 4.0, y + 2.0), Look.RAIL_DARK, 10.0)
		draw_line(Vector2(left + 4.0, y), Vector2(left + wide - 4.0, y), Look.RAIL, 8.0)


## A flag on the goal board; a tick once it is reached.
func _draw_flag() -> void:
	var middle := _flag.size.y / 2.0
	if solved:
		_flag.draw_polyline(PackedVector2Array([Vector2(9, middle), Vector2(15, middle + 7), Vector2(26, middle - 8)]), Look.ACCENT, 4.0, true)
	else:
		_flag.draw_line(Vector2(11, middle - 13), Vector2(11, middle + 14), Look.SURFACE, 3.0, true)
		_flag.draw_colored_polygon(PackedVector2Array([Vector2(12, middle - 13), Vector2(27, middle - 6), Vector2(12, middle + 1)]), Look.ACCENT)


## The pointer under the chosen tile.
func _draw_mark(mark: Control, index: int) -> void:
	if index != _selected:
		return
	var foot := Vector2(mark.size.x / 2.0, mark.size.y - 5.0)
	mark.draw_colored_polygon(PackedVector2Array([foot + Vector2(-9, 0), foot + Vector2(9, 0), foot + Vector2(0, -9)]), Look.ACCENT)
