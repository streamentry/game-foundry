extends Control
## The "Big pyramid" play screen: 5 or 6 bottom stones, and the player writes on every stone
## that is not a clue. Built once with attach(); open(board) shows one board. Every change is
## saved at once, and undo keeps up to HISTORY_MAX steps.

const Look = preload("res://scripts/look.gd")
const Rules = preload("res://scripts/big_rules.gd")
const Factory = preload("res://scripts/big_factory.gd")
const Progress = preload("res://scripts/big_progress.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Display = preload("res://scripts/display.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const TouchScroll = preload("res://scripts/touch_scroll.gd")
const QuarryView = preload("res://scripts/quarry_view.gd")
const BACK_ICON = preload("res://assets/art/tool-back.svg")
const MAP_ICON = preload("res://assets/art/tool-map.svg")

const HISTORY_MAX := 200
const STONE_MAX_WIDTH := 84.0
const STONE_MIN_SIDE := 44.0
const STONE_MAX_HEIGHT := 72.0
## Room kept for the header and the cream sheet; the stones take what is left.
const HEADER_HEIGHT := 102.0
const SHEET_HEIGHT := 284.0
const CELEBRATE_COLORS := [Color("#F2BE45"), Color("#2F6349"), Color("#FFFFFF")]

signal closed
signal help_requested
signal solved(board: int)
signal map_requested

var motion
var board: int = -1
var level: Dictionary = {}
var state: Dictionary = {}
var entries: Array = []
var selected: int = -1
var history: Array = []
var stones: Array[Button] = []
var keypad: Control
var status: Label
var hint_button: Button
var undo_button: Button
var onward_button: Button
var why: String = ""
var _pyramid: VBoxContainer
var _title: Label
var _count: Label
var _back: Button
var _map: Button
var _help: Button
var _clues: Dictionary = {}
var _typing := false
var _note := ""
var _lit: Dictionary = {}
var _wrong: Dictionary = {}
var _tops: Dictionary = {}


## Adds the screen to `host`, hidden, and returns it. `motion_instance` is the game's Motion.
static func attach(host: Control, motion_instance) -> Control:
	var screen: Control = new()
	screen.motion = motion_instance
	host.add_child(screen)
	screen._build()
	return screen


func open(index: int = -1) -> void:
	state = Progress.load_saved()
	if index < 0:
		index = int(state.get("board", 0))
	board = clampi(index, 0, Factory.COUNT - 1)
	level = Factory.make(board)
	_clues = Rules.clues(level)
	entries = Progress.entries_for(state, board).duplicate()
	history.clear()
	_clear_marks()
	why = ""
	_typing = false
	selected = _first_empty()
	state["board"] = board
	Progress.save(state)
	_build_rows()
	visible = true
	_fit()
	_refresh()
	motion.stagger_in(stones)


func close() -> void:
	visible = false
	closed.emit()


func is_solved() -> bool:
	return not level.is_empty() and Rules.complete(level, entries)


## Writes one digit: the first digit after choosing a stone starts a number, later digits
## append while the stone stays chosen and has room for another digit.
func type_digit(digit: int) -> void:
	if selected < 0 or _clues.has(selected) or is_solved() or digit < 0 or digit > 9:
		return
	var current := int(entries[selected])
	var value := digit
	if _typing and str(current).length() < _max_digits(selected):
		value = current * 10 + digit
	elif digit == 0:
		motion.shake(stones[selected])
		return
	_write(selected, value, true)


func erase() -> void:
	if selected < 0 or _clues.has(selected) or is_solved() or int(entries[selected]) == 0:
		return
	_write(selected, 0, false)


func select(index: int) -> void:
	if index < 0 or index >= stones.size() or _clues.has(index):
		return
	selected = index
	_typing = false
	_note = ""
	motion.press(stones[index])
	_refresh()


func undo() -> void:
	if history.is_empty():
		return
	var before: Dictionary = history.pop_back()
	entries = (before["entries"] as Array).duplicate()
	selected = int(before["selected"])
	_typing = bool(before["typing"])
	_clear_marks()
	_persist()
	_refresh()


func restart() -> void:
	if entries == Rules.blank(level):
		return
	_push_history()   # Undo brings the stones back
	entries = Rules.blank(level)
	selected = _first_empty()
	_typing = false
	_clear_marks()
	_persist()
	_refresh()
	motion.stagger_in(stones)


## First press points at the stone (lit, selected, with the nudge text); the second fills it.
func hint() -> void:
	if level.is_empty() or is_solved():
		return
	var tip: Dictionary = Rules.hint(level, entries, Factory.reference_solution(board))
	why = str(tip.get("text", ""))   # the answer joins the reason only once it is on the board
	if HintLog.step("big-%d" % board, str(entries), tip) == "reveal":
		_write(int(tip["cells"][0]), int(tip["value"]), false)
		_note = str(tip["reveal_text"])
		why = str(tip["why"])
		_refresh()
		return
	var cells: Array = tip.get("cells", [])
	if not cells.is_empty():
		selected = int(cells[0])
		_typing = false
	_lit = {}
	for i in tip.get("area", []):
		_lit[int(i)] = true
		motion.pulse(stones[int(i)], 0.08)
	_note = str(tip.get("text", ""))
	_refresh()


## Redraws after a change to Larger text or High contrast.
func restyle() -> void:
	_fit()
	_refresh()
	Display.apply(self)


## Sets the code-made texts again after a language change.
func retranslate() -> void:
	_back.accessibility_name = Look.t("Back")
	_map.accessibility_name = Look.t("Quarry map")
	_help.accessibility_name = Look.t("Help")
	_refresh()


func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or focus_behavior_recursive == Control.FOCUS_BEHAVIOR_DISABLED or not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.is_action_pressed("ui_cancel"):
		close()
	elif key.keycode == KEY_BACKSPACE:
		erase()
	elif key.unicode >= 48 and key.unicode <= 57:
		type_digit(key.unicode - 48)
	else:
		return
	get_viewport().set_input_as_handled()


func _build() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	visible = false
	var backdrop := ColorRect.new()
	backdrop.color = Look.SKY
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var foot := ColorRect.new()   # the sheet's cream runs on to the bottom edge
	foot.color = Look.SHEET
	foot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(foot)
	foot.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	foot.anchor_top = 0.75
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	TouchScroll.attach(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", -26)  # the sheet overlaps the ledge
	scroll.add_child(page)
	page.add_child(_build_stage())
	page.add_child(_build_sheet())
	motion.watch_buttons(self)
	resized.connect(_fit)
	Display.apply(self)
	_fit()


func _build_stage() -> Control:
	var stage := PanelContainer.new()
	stage.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var view := QuarryView.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(view)
	var scene := MarginContainer.new()
	for kv in [["margin_left", 12], ["margin_right", 12], ["margin_top", 12], ["margin_bottom", 40]]:
		scene.add_theme_constant_override(kv[0], kv[1])
	stage.add_child(scene)
	var column := VBoxContainer.new()
	scene.add_child(column)
	column.add_child(_build_header())
	_pyramid = VBoxContainer.new()
	_pyramid.alignment = BoxContainer.ALIGNMENT_END
	_pyramid.layout_direction = Control.LAYOUT_DIRECTION_LTR   # numbers run left to right in every language
	_pyramid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(_pyramid)
	return stage


func _build_header() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_back = Look.round_button("", BACK_ICON, "Back", close)
	row.add_child(_back)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	_title = Look.title("", 22)
	_count = Look.label("", 16, Look.INK_MUTED)
	_count.text_direction = Control.TEXT_DIRECTION_LTR
	titles.add_child(_title)
	titles.add_child(_count)
	row.add_child(titles)
	_map = Look.round_button("", MAP_ICON, "Quarry map", func() -> void: map_requested.emit())
	row.add_child(_map)
	_help = Look.round_button("?", null, "Help", func() -> void: help_requested.emit())
	row.add_child(_help)
	return row


func _build_sheet() -> Control:
	var sheet := PanelContainer.new()
	var shape := StyleBoxFlat.new()
	shape.bg_color = Look.SHEET
	shape.corner_radius_top_left = 26
	shape.corner_radius_top_right = 26
	shape.shadow_color = Color(0.2, 0.15, 0.05, 0.18)
	shape.shadow_size = 10
	sheet.add_theme_stylebox_override("panel", shape)
	sheet.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var margin := MarginContainer.new()
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 14], ["margin_bottom", 24]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	sheet.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	status = Look.label("", 16)
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	column.add_child(status)
	column.add_child(_build_keys())
	onward_button = Look.button("", _onward, "primary")
	onward_button.custom_minimum_size.y = 64.0
	onward_button.add_theme_font_override("font", Look.BOLD)
	onward_button.add_theme_font_size_override("font_size", 20)
	onward_button.clip_text = true
	onward_button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	onward_button.visible = false
	column.add_child(onward_button)
	column.add_child(_build_tools())
	return sheet


## Digits 1 to 6, then 7 8 9 0 and Erase, which is twice as wide. Both rows span six units.
func _build_keys() -> Control:
	keypad = VBoxContainer.new()
	keypad.layout_direction = Control.LAYOUT_DIRECTION_LTR
	keypad.add_theme_constant_override("separation", 8)
	keypad.add_child(_key_row([1, 2, 3, 4, 5, 6]))
	keypad.add_child(_key_row([7, 8, 9, 0, -1]))
	return keypad


func _key_row(values: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for value in values:
		var key: Button
		if int(value) < 0:
			key = Look.button("Erase", erase, "tool")
			key.size_flags_stretch_ratio = 2.0
		else:
			key = Look.button(str(value), type_digit.bind(int(value)), "primary")
			key.size_flags_stretch_ratio = 1.0
			key.add_theme_font_override("font", Look.TITLE_FONT)
			key.add_theme_font_size_override("font_size", 24)
		key.custom_minimum_size.y = 50.0
		row.add_child(key)
	return row


func _build_tools() -> Control:
	var row := HFlowContainer.new()   # long words wrap onto a second row at Larger text
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	undo_button = Look.button("Undo", undo, "tool")
	hint_button = Look.button("Hint", hint, "tool")
	row.add_child(undo_button)
	row.add_child(hint_button)
	row.add_child(Look.button("Restart", restart, "tool"))
	return row


func _build_rows() -> void:
	for child in _pyramid.get_children():
		_pyramid.remove_child(child)
		child.queue_free()
	var n := int(level["size"])
	stones.clear()
	stones.resize(Rules.count(n))
	for row in range(n - 1, -1, -1):
		var line := HBoxContainer.new()
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		line.add_theme_constant_override("separation", 0)
		_pyramid.add_child(line)
		for place in range(n - row):
			var index := _row_start(n, row) + place
			var item := Look.stone(Vector2(STONE_MIN_SIDE, STONE_MIN_SIDE), 20, select.bind(index))
			line.add_child(item)
			stones[index] = item


## Stones fill the width, then the height takes what the header and sheet leave.
func _fit() -> void:
	if level.is_empty() or status == null:
		return
	var n := int(level["size"])
	var inset: Dictionary = SafeArea.insets(get_viewport())
	var magnify: float = Display.LARGE_SCALE if Display.large_text else 1.0
	var width := clampf(floorf((size.x - 24.0) / n), STONE_MIN_SIDE, STONE_MAX_WIDTH)
	var space := size.y - float(inset["top"]) - float(inset["bottom"])
	# Tall phones have room to spare: it goes to the keys, which are pressed most.
	var key_height := 60.0 if space >= 780.0 and not Display.large_text else 50.0
	for row in keypad.get_children():
		for key in row.get_children():
			(key as Control).custom_minimum_size.y = key_height
	var room := space - (HEADER_HEIGHT + SHEET_HEIGHT) * magnify - 2.0 * (key_height - 50.0) - _extra_status()
	var height := clampf(floorf(room / n), STONE_MIN_SIDE, STONE_MAX_HEIGHT)
	for item in stones:
		if item != null:
			item.custom_minimum_size = Vector2(width, height)
	# Room for two status lines, so the text never makes the sheet jump.
	status.custom_minimum_size.y = 2.0 * 16.0 * magnify * 1.5


## Height a status of three lines or more needs beyond the two that are always kept free.
func _extra_status() -> float:
	var font := status.get_theme_font("font")
	var px := status.get_theme_font_size("font_size")
	var needed := font.get_multiline_string_size(status.text, HORIZONTAL_ALIGNMENT_CENTER, size.x - 32.0, px).y
	return maxf(0.0, needed - status.custom_minimum_size.y)


func _refresh() -> void:
	if level.is_empty():
		return
	var done := is_solved()
	var complaints: Array = [] if done else _complaints()
	_wrong = {}
	_tops = {}
	for tri in complaints:
		for j in tri:
			_wrong[int(j)] = true
		_tops[int(tri[0])] = true
	for i in range(stones.size()):
		_paint(i, done)
	_title.text = Look.t("Big pyramid %d") % (board + 1)
	Look.fit_title(_title, size.x - 24.0 - 3.0 * 56.0)
	_count.text = "%d / %d" % [_placed(), Rules.count(int(level["size"]))]
	_count.accessibility_name = Look.t("%d of %d stones placed") % [_placed(), Rules.count(int(level["size"]))]
	_refresh_tools(done)
	_refresh_status(done, complaints)
	_fit()


func _paint(i: int, done: bool) -> void:
	var item: Button = stones[i]
	var n := int(level["size"])
	var row := _row_of(i)
	var place := i - _row_start(n, row) + 1
	var value := int(entries[i])
	var clue := _clues.has(i)
	var text := str(value) if value > 0 else "·"
	if _tops.has(i):
		text = "≠ %d" % value
	item.text = text
	item.disabled = clue
	_size_text(item, 18 if n == 6 and _digit_count(text) >= 3 else (20 if item.custom_minimum_size.y < 56.0 or n == 6 else 26))
	if done:
		Look.dress(item, "gold", false, false, false, clue)
	else:
		Look.dress(item, "clue" if clue else "plain", false, i == selected, _wrong.has(i), false)
		if _lit.has(i):
			Look.light(item, i == selected)
	item.accessibility_name = _stone_name(i, row + 1, place, value, clue)


## Display scales text from this base size, so the base is kept on the control too.
func _size_text(item: Control, px: int) -> void:
	item.set_meta(&"_display_px", px)
	var scaled := int(round(px * Display.LARGE_SCALE)) if Display.large_text else px
	item.add_theme_font_size_override("font_size", scaled)


func _stone_name(i: int, row_no: int, place: int, value: int, clue: bool) -> String:
	if clue:
		return Look.t("Row %d, stone %d, %d, carved") % [row_no, place, value]
	if _tops.has(i):
		return Look.t("Row %d, stone %d, %d, does not add up") % [row_no, place, value]
	var shown := str(value) if value > 0 else Look.t("empty")
	return Look.t("Row %d, stone %d, %s") % [row_no, place, shown]


func _refresh_tools(done: bool) -> void:
	keypad.visible = not done
	onward_button.visible = done
	hint_button.disabled = done
	undo_button.disabled = history.is_empty()
	if done:
		var nxt := Progress.next_open(state, board)
		var text := Look.t("Next: big pyramid %d") % (nxt + 1) if nxt >= 0 else Look.t("Back to the quarry map")
		onward_button.text = text
		onward_button.accessibility_name = text


func _refresh_status(done: bool, complaints: Array) -> void:
	if done:
		status.text = Look.t("Every sum is right.")
		status.add_theme_color_override("font_color", Look.SUCCESS)
		return
	var text := ""
	var color := Look.INK
	if _note != "":
		text = _note
	elif not complaints.is_empty():
		var tri: Array = complaints[0]
		var left := int(entries[tri[1]])
		var right := int(entries[tri[2]])
		text = Look.t("%d and %d make %d, not %d.") % [left, right, left + right, int(entries[tri[0]])]
		color = Look.ERROR
	elif selected >= 0 and int(entries[selected]) == 0:
		# Said until the first big pyramid is finished; after that the player knows.
		if (state.get("solved", []) as Array).is_empty():
			text = Look.t("Write the number that makes the sums work.")
	elif selected >= 0:
		text = Look.t("Type a new number to change this stone.")
	status.text = text
	status.add_theme_color_override("font_color", color)


func _onward() -> void:
	var nxt := Progress.next_open(state, board)
	if nxt < 0:
		map_requested.emit()
		return
	open(nxt)


func _write(index: int, value: int, typing_now: bool) -> void:
	var was_done := is_solved()
	_push_history()
	entries[index] = value
	selected = index
	_typing = typing_now
	_clear_marks()
	_persist()
	_refresh()
	motion.pop(stones[index])
	if not was_done and is_solved():
		_win()


func _win() -> void:
	motion.sweep(stones, Look.GLOW)
	motion.celebrate(self, _pyramid.get_global_rect().get_center(), CELEBRATE_COLORS)
	var focus_owner := get_viewport().gui_get_focus_owner()
	var keyboard := focus_owner != null and focus_owner.has_focus(true)
	onward_button.grab_focus.call_deferred(not keyboard)
	solved.emit(board)


func _push_history() -> void:
	history.append({"entries": entries.duplicate(), "selected": selected, "typing": _typing})
	if history.size() > HISTORY_MAX:
		history.pop_front()


func _persist() -> void:
	state = Progress.with_entries(state, board, entries.duplicate())
	state["board"] = board
	Progress.save(state)


func _clear_marks() -> void:
	_lit = {}
	_note = ""


## Triangles that are all filled and do not add up, minus one still being typed.
func _complaints() -> Array:
	var found: Array = []
	for tri in Rules.broken(level, entries):
		if not _hushed(tri):
			found.append(tri)
	return found


## While the number on the chosen stone could still grow into the right sum, the complaint waits.
func _hushed(tri: Array) -> bool:
	if not _typing or selected < 0 or not tri.has(selected):
		return false
	var value := int(entries[selected])
	if str(value).length() >= _max_digits(selected):
		return false
	var needed := _needed(tri, selected)
	return needed >= 0 and value * 10 <= needed


func _needed(tri: Array, stone: int) -> int:
	var top := int(tri[0])
	var left := int(tri[1])
	var right := int(tri[2])
	if stone == top:
		return int(entries[left]) + int(entries[right])
	if stone == left:
		return int(entries[top]) - int(entries[right])
	return int(entries[top]) - int(entries[left])


## One digit on the bottom row; two on the next rows; three where 9 * 2^row is over 99.
func _max_digits(index: int) -> int:
	var row := _row_of(index)
	if row == 0:
		return 1
	return 3 if 9 * (1 << row) > 99 else 2


func _row_start(n: int, row: int) -> int:
	var start := 0
	for r in range(row):
		start += n - r
	return start


## Row from the bottom, counted from 0.
func _row_of(index: int) -> int:
	var n := int(level["size"])
	var row := 0
	while _row_start(n, row + 1) <= index:
		row += 1
	return row


func _first_empty() -> int:
	for i in range(entries.size()):
		if int(entries[i]) == 0:
			return i
	return -1


func _placed() -> int:
	var count := 0
	for value in entries:
		if int(value) > 0:
			count += 1
	return count


func _digit_count(text: String) -> int:
	var count := 0
	for c in text:
		if c.is_valid_int():
			count += 1
	return count
