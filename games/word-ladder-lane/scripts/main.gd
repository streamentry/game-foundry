extends Control
## Word ladder. The current word stands on a rung; the player chooses one letter, turns the wheel to
## another and climbs. Any real word one letter away is a step (DESIGN.md section 0).
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Motion = preload("res://scripts/motion.gd")
const Hints = preload("res://scripts/hints.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Chapters = preload("res://scripts/chapters.gd")
const Recap = preload("res://scripts/recap.gd")
const Look = preload("res://scripts/look.gd")
const LaneView = preload("res://scripts/lane_view.gd")
const LadderView = preload("res://scripts/ladder_view.gd")
const LetterWheel = preload("res://scripts/letter_wheel.gd")
const Sheets = preload("res://scripts/sheets.gd")
const I18n = preload("res://scripts/i18n.gd")
const BestClimbs = preload("res://scripts/best_climbs.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const SETTINGS_PATH: String = "user://settings.json"
const TITLE: String = "Word Ladder Lane" # z4: not ui
## Raise with every store release (it follows the build number): the review request is made at most once for each.
const RELEASE: int = 11
const REVIEW_REST_SECONDS: float = 4.0
const HUB_MAX: float = 108.0
const HUB_MIN: float = 88.0
const TOOL_SIZE := Vector2(84, 58)
const WHEEL_MAX: float = 270.0
const CROWN: float = 44.0       ## what stands above the rim's middle line at the top: letter and pointer
const DOUBLE_TAP_MS := 600      ## the buttons after a win ignore the second tap on Climb
const WHEEL_ZONE_MIN: float = 208.0

var state: Dictionary = {}
## The journey while today's board is open (empty otherwise). It is never written meanwhile.
var journey_state: Dictionary = {}
var level: Dictionary = {}
## The climb a "Start again" threw away, so Undo can bring it back.
var before_restart: Array = []
var chosen: int = -1          ## the tile being changed, or -1
var trying: String = ""       ## the letter the wheel shows for it
var solve_note: String = ""
var language: String = ""     ## a locale of I18n.LANGS, or "" for the device's
var last_hint: Dictionary = {}   ## {"found", "path"} of the last Hint on this ladder
var daily_date: String = ""      ## the day today's board was opened; it stays that day's board past midnight
var _hints_before: int = 0       ## hints counted on this ladder before the climb being made
var _won_at: int = -DOUBLE_TAP_MS
var coach_done: bool = false
var motion := Motion.new()
## When the store may be asked to show its own review prompt. Tests replace it.
var review := ReviewBridge.new()

var lane: Control
var game: Control
var heading: Label
var help_button: Button
var menu_button: Button
var ladder: Control
var status_label: Label
var wheel: Control
var climb_button: Button
var undo_button: Button
var hint_button: Button
var solved_box: VBoxContainer
var solved_ways: BoxContainer   ## the two buttons after a win: one above the other, or side by side
var route_label: Label
var solve_label: Label
var onward_button: Button
var again_button: Button
var sheets: Control
var _solved_room := Rect2()   ## where the result after a win stands
var _review_rest := Timer.new()


func _ready() -> void:
	motion.watch_buttons(self)
	state = Progress.load_saved()
	review.load_state()
	_review_rest.one_shot = true
	_review_rest.wait_time = REVIEW_REST_SECONDS
	_review_rest.timeout.connect(_ask_for_review)
	add_child(_review_rest)
	_load_settings()
	_set_language()
	_build()
	_load_level()
	if DailyBoard.was_open(Daily.today()):
		_enter_daily()


# ---- screen --------------------------------------------------------------------------------

## The safe-area helper ties each page to the window for good; let go of pages about to be thrown away.
func _forget_window_links() -> void:
	var changed := get_viewport().size_changed
	for link in changed.get_connections():
		for bound in (link["callable"] as Callable).get_bound_arguments():
			if not is_instance_valid(bound) or (bound is Node and is_ancestor_of(bound)):
				changed.disconnect(link["callable"])
				break


## Fonts first: a language no font on this device can draw is shown in English, never as blanks.
func _set_language() -> void:
	I18n.apply(language)
	if not I18n.attach_fallbacks([I18n.BODY, Look.BOLD, Look.SERIF]):
		I18n.apply("en")


## Builds the whole screen again in another language. The climb and a letter being tried carry on.
func choose_language(code: String) -> void:
	language = code
	solve_note = ""   # it was put together in the old language
	_save_settings()
	_set_language()
	var tried := [chosen, trying]
	_forget_window_links()
	for child in get_children():
		if child != _review_rest:
			remove_child(child)
			child.queue_free()
	_build()
	_layout()
	_refresh()
	wheel.show_letter("A", false)
	if tried[0] >= 0:
		chosen = tried[0]
		trying = tried[1]
		ladder.choose(chosen, trying)
		wheel.show_letter(trying, false)
		_refresh_tools()
	_say(_rungs_line())
	_open_menu()



func _build() -> void:
	var ground := ColorRect.new()
	ground.color = Look.GROUND
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ground)
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lane = LaneView.new()
	lane.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(lane)
	var sky := ColorRect.new()   # what the title stands on, for the contrast check and high contrast
	sky.name = "Sky"
	sky.color = Look.SKY
	sky.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sky)
	game = Control.new()
	game.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(game)
	game.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(game)
	heading = Look.label("", 24, Look.INK, Look.SERIF)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	game.add_child(heading)
	menu_button = Look.round_button("", "Menu", _open_menu)
	menu_button.icon = preload("res://assets/art/tool-menu.svg")
	menu_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	game.add_child(menu_button)
	help_button = Look.round_button("?", "Help", _open_help)
	game.add_child(help_button)
	ladder = LadderView.new()
	ladder.tile_pressed.connect(select)
	game.add_child(ladder)
	status_label = Look.label("", 18, Look.SURFACE, Look.BOLD)
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	status_label.accessibility_live = AccessibilityServer.LIVE_POLITE
	game.add_child(status_label)
	wheel = LetterWheel.new()
	wheel.turned.connect(_on_wheel_turned)
	game.add_child(wheel)
	undo_button = _tool("Undo", undo, preload("res://assets/art/tool-undo.svg"))
	climb_button = Look.button("Climb", climb, "primary")
	climb_button.icon = preload("res://assets/art/tool-climb.svg")
	climb_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	climb_button.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	climb_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	climb_button.add_theme_constant_override("h_separation", 0)
	Look.faces(climb_button, _hub_face(Look.ACCENT), _hub_face(Look.ACCENT.darkened(0.12)), _hub_face(Look.ACCENT), Look.SURFACE, 80)
	game.add_child(climb_button)
	hint_button = _tool("Hint", hint, preload("res://assets/art/tool-hint.svg"))
	hint_button.accessibility_description = tr("The first press names the letter to change. The second press names the new one.")
	_build_solved()
	sheets = Sheets.new()
	sheets.closed.connect(func() -> void: game.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED)
	add_child(sheets)
	sheets.restart_button.pressed.connect(_from_menu.bind(restart))
	sheets.previous_button.pressed.connect(_from_menu.bind(_previous))
	sheets.next_button.pressed.connect(_from_menu.bind(_next))
	sheets.daily_button.pressed.connect(_from_menu.bind(_toggle_daily))
	sheets.share_button.pressed.connect(_from_menu.bind(_share))
	sheets.map_button.pressed.connect(_open_map)
	sheets.ladder_chosen.connect(_on_map_choice)
	sheets.language_chosen.connect(choose_language)
	sheets.current_language = language
	sheets.reduce_toggle.set_pressed_no_signal(motion.reduced_motion)
	sheets.reduce_toggle.toggled.connect(_set_reduced_motion)
	wheel.reduced_motion = motion.reduced_motion
	(func() -> void:
		Feedback.attach_toggles(self)
		var larger := find_child("DisplayLargeTextToggle", true, false) as BaseButton
		if larger != null:
			larger.toggled.connect(func(_on: bool) -> void: _layout.call_deferred())).call_deferred()
	if not resized.is_connected(_layout):
		resized.connect(_layout)
		get_viewport().size_changed.connect(_layout)


func _tool(text: String, action: Callable, icon: Texture2D) -> Button:
	var item := Look.button(text, action)
	item.icon = icon
	item.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	item.autowrap_mode = TextServer.AUTOWRAP_OFF
	item.add_theme_constant_override("icon_max_width", 20)
	item.add_theme_constant_override("h_separation", 0)
	item.add_theme_font_size_override("font_size", 17)
	game.add_child(item)
	return item


func _hub_face(color: Color) -> StyleBoxFlat:
	var face := Look.plate(color, 80, 5, Look.SIGN)
	face.anti_aliasing = true
	return face


func _build_solved() -> void:
	solved_box = VBoxContainer.new()
	solved_box.add_theme_constant_override("separation", 12)
	solved_box.alignment = BoxContainer.ALIGNMENT_CENTER
	game.add_child(solved_box)
	solved_box.minimum_size_changed.connect(_place_solved, CONNECT_DEFERRED)
	route_label = Look.label("", 22, Look.SURFACE, Look.SERIF)
	route_label.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	route_label.text_direction = Control.TEXT_DIRECTION_LTR
	solve_label = Look.label("", 18, Look.SURFACE_ALT)
	for line in [route_label, solve_label]:
		(line as Label).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		solved_box.add_child(line)
	solved_ways = BoxContainer.new()
	solved_ways.add_theme_constant_override("separation", 10)
	solved_box.add_child(solved_ways)
	onward_button = Look.button("Next ladder", _after_win.bind(_onward), "primary")
	onward_button.custom_minimum_size.y = 58
	again_button = Look.button("Climb it again", _after_win.bind(restart), "quiet")
	for way in [onward_button, again_button]:
		(way as Button).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		solved_ways.add_child(way)


## One fixed screen: title, hill with ladder, one line of status, wheel. A tall window shows half of the
## wheel with Climb as its hub; a short one keeps the arc of letters and lets the ladder have the rest.
func _layout() -> void:
	if ladder == null or level.is_empty() or not is_inside_tree():
		return
	var grow := Display.LARGE_SCALE if Display.large_text else 1.0
	var area := game.size
	var middle := area.x / 2.0
	var side := maxf(16.0, middle - 290.0)
	var head := clampf(area.y * 0.09, 56.0, 62.0)
	_layout_header(area, side, head)
	var radius := minf((middle - LetterWheel.PLATE / 2.0 - 2.0) / sin(LetterWheel.REACH * LetterWheel.STEP), WHEEL_MAX)
	var line_h := 50.0 * grow
	var full := CROWN + radius + HUB_MAX / 2.0 + 10.0
	var zone := clampf(area.y - head - line_h - ladder.wanted_height(int(level["limit"])), WHEEL_ZONE_MIN, full)
	var wheel_top := area.y - zone
	status_label.position = Vector2(side, wheel_top - line_h)
	status_label.size = Vector2(area.x - 2.0 * side, line_h)
	ladder.position = Vector2(0, head)
	ladder.size = Vector2(area.x, wheel_top - line_h - head)
	wheel.position = Vector2(0, wheel_top)
	wheel.size = Vector2(area.x, zone)
	wheel.fit(Vector2(middle, CROWN + radius), radius)
	_layout_tools(area, zone, wheel_top + CROWN + radius)
	solved_ways.vertical = zone >= 250.0 * grow
	solved_box.add_theme_constant_override("separation", 12 if solved_ways.vertical else 6)
	_solved_room = Rect2(side + 8.0, wheel_top - line_h + 6.0, area.x - 2.0 * side - 16.0, zone + line_h - 16.0)
	_place_solved()
	var foot := game.position.y + ladder.position.y + ladder.size.y
	lane.position = Vector2.ZERO
	lane.size = Vector2(size.x, foot + 4.0)
	lane.above = heading
	lane.queue_redraw()
	var sky := get_node("Sky") as ColorRect
	sky.position = Vector2.ZERO
	sky.size = Vector2(size.x, game.position.y + head)


## Title at the start of the line, Menu and "?" at its end; mirrored for right-to-left languages.
func _layout_header(area: Vector2, side: float, head: float) -> void:
	var top := (head - 50.0) / 2.0
	var ends := [area.x - side - 50.0, area.x - side - 110.0]
	var title_x := side
	if is_layout_rtl():
		ends = [side, side + 60.0]
		title_x = side + 118.0
	help_button.position = Vector2(ends[0], top)
	menu_button.position = Vector2(ends[1], top)
	heading.position = Vector2(title_x, 0)
	heading.size = Vector2(area.x - 2.0 * side - 118.0, head)


## Again whenever its text wraps anew: a box that once needed more height does not shrink by itself.
func _place_solved() -> void:
	solved_box.position = _solved_room.position
	solved_box.size = _solved_room.size


func _layout_tools(area: Vector2, zone: float, wheel_centre: float) -> void:
	var hub_px := clampf(zone * 0.42, HUB_MIN, HUB_MAX)
	var hub := Vector2(area.x / 2.0, minf(wheel_centre, area.y - hub_px / 2.0 - 8.0))
	climb_button.size = Vector2(hub_px, hub_px)
	climb_button.position = hub - climb_button.size / 2.0
	climb_button.add_theme_constant_override("icon_max_width", 26 if hub_px > 100.0 and not Display.large_text else 18)
	_fit_text(climb_button, 20, hub_px - 18.0)
	var room := minf(area.x / 2.0 - hub_px / 2.0 - 20.0, 124.0)
	var wide := TOOL_SIZE.x
	for tool in [undo_button, hint_button]:
		wide = maxf(wide, _fit_text(tool, 17, room - 12.0) + 14.0)
	for pair in [[undo_button, -1.0], [hint_button, 1.0]]:
		var tool := pair[0] as Button
		var tall := maxf(TOOL_SIZE.y, tool.get_combined_minimum_size().y)
		tool.size = Vector2(wide, tall)
		tool.position = Vector2(hub.x + pair[1] * (hub_px / 2.0 + 8.0 + wide / 2.0) - wide / 2.0, area.y - tall - 8.0)
		wheel.keep_clear(Rect2(tool.position - wheel.position, tool.size))


## Sets the largest size up to `px` (more with Larger text) at which the caption fits `room`, never
## under 16, and returns the caption's width.
func _fit_text(button: Button, px: int, room: float) -> float:
	var grow := Display.LARGE_SCALE if Display.large_text else 1.0
	var font := button.get_theme_font("font")
	var width := func(base: int) -> float:
		return font.get_string_size(tr(button.text), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(base * grow)).x
	while roundi((px - 1) * grow) >= 16 and width.call(px) > room:
		px -= 1
	button.set_meta(&"_display_px", px)   # display.gd multiplies this for Larger text
	button.add_theme_font_size_override("font_size", roundi(px * grow))
	return width.call(px)


func _refresh() -> void:
	var path: Array = state["path"]
	var solved := Rules.complete(level, path)
	heading.text = tr("Today's board") if _in_daily() else tr("Ladder %d") % (int(state["level"]) + 1)
	ladder.show_ladder(level, path)
	lane.show_evening(solved)
	for control in [wheel, climb_button, undo_button, hint_button, status_label]:
		(control as Control).visible = not solved
	solved_box.visible = solved
	if solved:
		_show_win(path)
	else:   # old text in the hidden box would still ask for room
		route_label.text = ""
		solve_label.text = ""
	_refresh_tools()
	_refresh_menu()


func _show_win(path: Array) -> void:
	route_label.text = Recap.route_text(level, path)
	route_label.accessibility_name = tr("Your climb: %s") % route_label.text
	var lines: PackedStringArray = [Recap.climb_text(level, path)]
	for line in [_hint_note(), solve_note]:
		if line != "":
			lines.append(line)
	solve_label.text = " ".join(lines)
	onward_button.text = "Next ladder"
	if _in_daily():
		onward_button.text = "Back to my boards"
	elif not Progress.can_advance(state):
		onward_button.text = "Today's board"
	onward_button.accessibility_name = tr(onward_button.text)


## Hints of this climb only; an earlier climb of the same ladder does not count.
func _hint_note() -> String:
	var used := HintLog.used(_level_key()) - _hints_before
	if used <= 0:
		return ""
	return tr("Solved with 1 hint.") if used == 1 else tr("Solved with %d hints.") % used


func _refresh_tools() -> void:
	undo_button.disabled = state["path"].is_empty() and not _changed() and before_restart.is_empty()
	climb_button.accessibility_name = tr("Climb to %s") % _attempt() if _changed() else tr("Climb")


func _refresh_menu() -> void:
	sheets.chapter_label.text = tr("Today's board") if _in_daily() else Chapters.line(int(state["level"]) + 1, Factory.COUNT)
	var lines: PackedStringArray = []
	for line in [Milestones.badges_text(Factory.COUNT), Milestones.next_text(Factory.COUNT)]:
		if line != "":
			lines.append(line)
	sheets.badge_label.text = "\n".join(lines)
	sheets.daily_label.text = Daily.status_text(Daily.today())
	sheets.daily_button.text = "Back to my boards" if _in_daily() else "Today's board"
	sheets.daily_button.accessibility_name = tr(sheets.daily_button.text)
	sheets.map_button.disabled = _in_daily()
	sheets.previous_button.disabled = _in_daily() or int(state["level"]) == 0
	sheets.next_button.disabled = _in_daily() or not Progress.can_advance(state)
	sheets.restart_button.disabled = state["path"].is_empty()


## One line under the ladder. An empty message falls back to the first-ladder guide.
func _say(message: String = "") -> void:
	status_label.text = message if message != "" else _coach_line()


func _coach_line() -> String:
	if coach_done or Rules.complete(level, state["path"]):
		return ""
	if not state["path"].is_empty():
		return tr("One letter a step, up to %s.") % level["goal"] if chosen < 0 else ""
	if chosen < 0:
		return tr("Tap the letter you want to change.")
	return tr("Press Climb.") if _changed() else tr("Turn the wheel to a new letter.")


# ---- play ----------------------------------------------------------------------------------

## Chooses the tile to change; the wheel starts from the letter that stands there.
func select(index: int) -> void:
	if Rules.complete(level, state["path"]) or index < 0 or index > 3:
		return
	Feedback.arm()
	Feedback.play("tap", self)
	chosen = index
	trying = Rules.current(level, state["path"])[index]
	ladder.choose(index, trying)
	wheel.show_letter(trying)
	motion.pulse(ladder.tiles[index])
	_refresh_tools()
	_say()


func _on_wheel_turned(letter: String) -> void:
	if chosen < 0:
		_say(tr("Tap the letter you want to change."))
		for tile in ladder.tiles:
			motion.pulse(tile)
		return
	trying = letter
	ladder.choose(chosen, letter)
	_refresh_tools()
	_say()


## The word on the rung, with the letter being tried.
func _attempt() -> String:
	var word := Rules.current(level, state["path"])
	return word if chosen < 0 else word.substr(0, chosen) + trying + word.substr(chosen + 1)


func _changed() -> bool:
	return _attempt() != Rules.current(level, state["path"])


func climb() -> void:
	var word := _attempt()
	var reason := Rules.check_step(level, state["path"], word)
	if reason == "done":
		return
	if reason != "":
		_refuse(reason, word)
		return
	Progress.climb(state, word)
	if _in_daily():
		state["unlocked"] = journey_state["unlocked"]   # today's board never unlocks a ladder
	before_restart = []
	var solved := Rules.complete(level, state["path"])
	if solved:
		_won_at = Time.get_ticks_msec()
		_on_solved()
	_drop_try()
	_save()
	_refresh()
	_say(_rungs_line())
	_animate_climb(solved)
	if solved:
		onward_button.grab_focus(true)


func _refuse(reason: String, word: String) -> void:
	var line := ""
	match reason:
		"same":
			line = tr("Tap the letter you want to change.") if chosen < 0 else tr("Turn the wheel to a new letter.")
		"unknown":
			line = tr("%s is not in this game's word list.") % word
		"used":
			line = tr("%s is already on this ladder.") % word
		"full":
			line = _rungs_line()
	motion.shake(ladder.current_row)
	_say(line)


## Said when the last rung is used and the goal is not reached.
func _rungs_line() -> String:
	if Rules.complete(level, state["path"]) or state["path"].size() < int(level["limit"]):
		return ""
	return tr("No rungs left. Undo a step, or tap Hint.")


func _drop_try() -> void:
	chosen = -1
	trying = ""


func _animate_climb(solved: bool) -> void:
	for tile in ladder.tiles:
		motion.pop(tile, 0.6)
	if not motion.reduced_motion:
		var row: Control = ladder.current_row
		row.offset_transform_enabled = true
		row.offset_transform_position = Vector2(0, ladder.pitch())
		create_tween().tween_property(row, "offset_transform_position", Vector2.ZERO, 0.22) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if solved:
		motion.sweep(ladder.planks + ladder.tiles + [ladder.goal_board], Look.ACCENT)
		motion.celebrate(self, ladder.goal_board.get_global_rect().get_center(), [Look.ACCENT, Look.CHANGED, Look.SURFACE])


## Records a win once: today's board toward the streak, a journey ladder toward the badges.
func _on_solved() -> void:
	solve_note = ""
	if not coach_done:
		coach_done = true
		_save_settings()
	if _in_daily():
		Daily.record_solve(daily_date)
	else:
		BestClimbs.record(int(state["level"]), state["path"].size())
		var board := int(state["level"]) + 1
		var parts: PackedStringArray = []
		if Chapters.is_last_in_chapter(board, Factory.COUNT):
			parts.append(tr("Chapter complete: %s.") % Chapters.name_of(board))
		var badge: String = Milestones.record(str(int(state["level"])), Factory.COUNT)
		if badge != "":
			parts.append(badge)
		solve_note = " ".join(parts)
	review.record_completion(review.completions() + 1)
	_review_rest.start()


## Takes back a letter that is only being tried, else the last climb, else a "Start again".
func undo() -> void:
	if _changed():
		pass
	elif not state["path"].is_empty():
		state["path"] = state["path"].slice(0, -1)
	elif not before_restart.is_empty():
		state["path"] = before_restart
		before_restart = []
	else:
		return
	Feedback.play("tap", self)
	_after_step_back()


func restart() -> void:
	if state["path"].is_empty():
		return
	before_restart = state["path"]
	state["path"] = []
	_hints_before = HintLog.used(_level_key())
	_after_step_back()
	motion.stagger_in(ladder.tiles)


func _after_step_back() -> void:
	var had_focus := undo_button.has_focus()
	_drop_try()
	_review_rest.stop()
	HintLog.reset_pending()
	_save()
	_refresh()
	_say(_rungs_line())
	if had_focus and undo_button.disabled:
		ladder.tiles[0].grab_focus(true)


## First press: which letter. Second press on the same climb: the new letter, set on the wheel.
## The player still presses Climb.
func hint() -> void:
	if Rules.complete(level, state["path"]):
		return
	var found: Dictionary = Hints.next_hint(level, state["path"])
	var path_key := str(state["path"])
	if found["kind"] == "step" and _attempt() == found["word"]:
		_say(Hints.text(level, found, true))   # it is already on the rung: nothing new to count
		return
	var press: String = HintLog.step(_level_key(), path_key, {"kind": "reveal" if found["kind"] == "step" else "mistake"})
	last_hint = {"found": found, "path": state["path"].duplicate()}
	if found["kind"] == "step":
		select(int(found["letter"]))
		if press == "reveal":
			trying = found["word"][chosen]
			wheel.show_letter(trying)
			ladder.choose(chosen, trying)
			_refresh_tools()
	_say(Hints.text(level, found, press == "reveal"))


# ---- ladders -------------------------------------------------------------------------------

func _load_level(direction: int = 0) -> void:
	level = Factory.make(int(state["level"]))
	before_restart = []
	solve_note = ""
	last_hint = {}
	_hints_before = HintLog.used(_level_key()) if state["path"].is_empty() else 0
	HintLog.reset_pending()
	_review_rest.stop()
	_drop_try()
	_layout()
	_refresh()
	wheel.show_letter("A", false)
	_say(_rungs_line())
	if direction != 0:
		motion.slide_swap(ladder, direction)
	else:
		motion.stagger_in(ladder.tiles)


func _open_map() -> void:
	sheets.open_map(int(state["level"]), int(state["unlocked"]))


func _on_map_choice(index: int) -> void:
	sheets.close()
	if index == int(state["level"]):
		return
	var direction := 1 if index > int(state["level"]) else -1
	Progress.set_level(state, index)
	_save()
	_load_level(direction)


func _next() -> void:
	if _in_daily() or not Progress.can_advance(state):
		return
	Progress.set_level(state, int(state["level"]) + 1)
	_save()
	_load_level(1)


func _previous() -> void:
	if _in_daily() or int(state["level"]) == 0:
		return
	Progress.set_level(state, int(state["level"]) - 1)
	_save()
	_load_level(-1)


## The buttons after a win stand where Climb stood: a double tap on Climb must not press them.
func _after_win(action: Callable) -> void:
	if Time.get_ticks_msec() - _won_at >= DOUBLE_TAP_MS:
		action.call()


func _onward() -> void:
	if _in_daily():
		_leave_daily()
	elif Progress.can_advance(state):
		_next()
	else:
		_enter_daily()
	if not solved_box.visible:
		ladder.tiles[0].grab_focus(true)


func _in_daily() -> bool:
	return not journey_state.is_empty()


## Saves and hint counts of 1.0 used the bare ladder number for other boards, hence the "w".
func _level_key() -> String:
	return Daily.level_key(daily_date) if _in_daily() else "w%d" % int(state["level"])


func _toggle_daily() -> void:
	if _in_daily():
		_leave_daily()
	else:
		_enter_daily()


func _enter_daily() -> void:
	journey_state = state.duplicate(true)
	state = state.duplicate(true)
	state["parked"] = {}
	daily_date = Daily.today()
	var index: int = Daily.index_for(daily_date, Factory.COUNT)
	Progress.set_level(state, index)
	state["path"] = _saved_daily_path(index)
	_load_level()
	_save()   # a closed app comes back to today's board


## Today's climb when it was saved today, on this ladder, and passes the save check.
func _saved_daily_path(index: int) -> Array:
	var saved: Dictionary = DailyBoard.state_for(daily_date)
	saved["unlocked"] = index + 1   # today's board may be a ladder the journey has not reached
	var checked: Dictionary = Progress.validated(saved)
	return checked["path"] if int(checked["level"]) == index else []


func _leave_daily() -> void:
	DailyBoard.save(daily_date, false, state)
	state = journey_state
	journey_state = {}
	_load_level()


# ---- sheets, settings, input ---------------------------------------------------------------

func _open_help() -> void:
	sheets.why_label.text = tr("No hint used on this ladder yet.") if last_hint.is_empty() else Hints.why(level, last_hint["path"], last_hint["found"])
	_open_sheet(sheets.help, help_button)


func _open_menu() -> void:
	_refresh_menu()
	_open_sheet(sheets.menu, menu_button)


func _open_sheet(page: Control, from: Control) -> void:
	_review_rest.stop()
	sheets.open(page, from)
	game.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED


func _from_menu(action: Callable) -> void:
	sheets.close()
	action.call()


func _load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(SETTINGS_PATH)) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return
	var saved: Dictionary = parser.data
	motion.reduced_motion = saved.get("reduced_motion") == true
	language = str(saved["lang"]) if saved.get("lang") is String and I18n.is_known(saved["lang"]) else ""
	coach_done = saved.get("wheel_coach_done") == true   # "coach_done" of 1.0 was about word cards


func _save_settings() -> void:
	var text := JSON.stringify({"reduced_motion": motion.reduced_motion, "wheel_coach_done": coach_done, "lang": language})
	if not Progress.SafeFile.write_text(SETTINGS_PATH, text):
		push_warning(TITLE + " could not save its settings.")


func _set_reduced_motion(on: bool, remember: bool = true) -> void:
	motion.reduced_motion = on
	wheel.reduced_motion = on
	sheets.reduce_toggle.set_pressed_no_signal(on)
	if remember:
		_save_settings()


func _save() -> void:
	if _in_daily():
		if not DailyBoard.save(daily_date, true, state):
			push_warning(TITLE + " could not save today's board.")
	if not Progress.save(journey_state if _in_daily() else state):
		push_warning(TITLE + " failed to save progress locally.")


func _share() -> void:
	DisplayServer.clipboard_set(tr("%s: can you climb from %s to %s?") % [TITLE, level["start"], level["goal"]])
	if Rules.complete(level, state["path"]):
		solve_label.text = tr("Copied. Paste it into a message.")   # the line under the ladder is hidden then
	else:
		_say(tr("Copied. Paste it into a message."))


## Android's Back closes the page on top first, then a letter being tried; only then it leaves.
func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST or sheets == null:
		return
	if sheets.is_open():
		sheets.back()
	elif _changed():
		undo()
	else:
		_save()
		get_tree().quit()


## A tap or key means the player is busy; a review request then waits for the next quiet moment.
func _input(event: InputEvent) -> void:
	if event.is_pressed():
		_review_rest.stop()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.ctrl_pressed or key.alt_pressed or key.meta_pressed:
		return
	if sheets.is_open():
		if key.keycode == KEY_ESCAPE:
			sheets.back()
			accept_event()
		return
	if Rules.complete(level, state["path"]):
		return
	var letter := char(key.unicode).to_upper() if key.unicode > 0 else ""
	if letter.length() == 1 and letter >= "A" and letter <= "Z":
		wheel.choose(LetterWheel.LETTERS.find(letter))
	elif key.keycode in [KEY_LEFT, KEY_RIGHT]:
		var by := 1 if key.keycode == KEY_RIGHT else -1
		select(posmod(chosen + by, 4) if chosen >= 0 else (0 if by > 0 else 3))
	elif key.keycode in [KEY_ENTER, KEY_KP_ENTER] and not key.echo:
		climb()
	elif key.keycode == KEY_BACKSPACE:
		undo()
	else:
		return
	accept_event()


## The store's own review prompt, at most once per release and only at rest after a win.
func _ask_for_review() -> void:
	_review_rest.stop()
	if sheets.is_open() or not Rules.complete(level, state["path"]):
		return
	review.maybe_request_review(RELEASE, true)


## Text on screen that is puzzle content, not interface.
func localization_exempt() -> Array:
	var out: Array = [TITLE]
	if not level.is_empty():
		out.append_array([level["start"], level["goal"]] + level["route"] + state["path"])
	return out


## Pictures for checks and the store (tools/qa_shot.gd). Every state is reached by real moves.
func qa_mode(mode: String) -> void:
	_set_reduced_motion(true, false)
	match mode:
		"choose":
			select(0)
		"try":
			select(0)
			wheel.choose(LetterWheel.LETTERS.find("H"))
		"mid", "hint", "long", "full":
			coach_done = true
			state["unlocked"] = Factory.COUNT
			Progress.set_level(state, 60 if mode in ["mid", "hint"] else 199)
			_load_level()
			for word in level["route"].slice(0, 2 if mode in ["mid", "hint"] else 5):
				qa_climb(word)
			if mode == "hint":
				hint()
				hint()
			elif mode == "mid":
				qa_try(level["route"][2])
		"solved":
			for word in level["route"]:
				qa_climb(word)
		"daily":
			_enter_daily()
			qa_climb(level["route"][0])
		"shop-try":
			_qa_ladder(27, ["RIND"])
			qa_try("RING")
		"shop-long":
			_qa_ladder(127, ["VENT", "VEST", "VAST"])
			qa_try("EAST")
		"solved-long":
			_qa_ladder(127, Factory.make(127)["route"])
		"shop-free":
			_qa_ladder(66, ["MINE", "MINT", "MIST"])
			qa_try("MOST")
		"hint-first":
			_qa_ladder(45, ["MATE"])
			hint()
		"large":
			Display.set_large_text(true)
			_qa_ladder(45, ["MATE", "MALE"])
			qa_try("TALE")
			_layout()
		"help":
			_open_help()
		"menu", "settings":
			_open_menu()
		"language":
			_open_menu()
			sheets.open_languages()
		"map":
			state["unlocked"] = 47
			Progress.set_level(state, 23)
			_load_level()
			for i in 40:
				Milestones.record(str(i), Factory.COUNT)
				BestClimbs.record(i, int(Factory.make(i)["par"]) + (i * 7 % 5) / 2)
			_open_menu()
			_open_map()


## Ladder `index` (0-based) with `words` climbed by real moves.
func _qa_ladder(index: int, words: Array) -> void:
	coach_done = true
	state["unlocked"] = Factory.COUNT
	Progress.set_level(state, index)
	_load_level()
	for word in words:
		qa_climb(word)


func qa_try(word: String) -> void:
	var now := Rules.current(level, state["path"])
	for i in 4:
		if word[i] != now[i]:
			select(i)
			wheel.choose(LetterWheel.LETTERS.find(word[i]))


func qa_climb(word: String) -> void:
	qa_try(word)
	climb()
