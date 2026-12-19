extends Control
## Root screen for Empty Boat. A header (title, Pause, Menu), then one screen at a time: the
## run, the menu, the stretch list or settings. Nothing overlays the river: status sits in two
## short lines above it, and the river fills the rest of the space. Landscape puts the river on
## the left and the controls on the right. Rules do the work; this script routes input into them.

const Rules = preload("res://scripts/river_rules.gd")
const Stretches = preload("res://scripts/stretches.gd")
const Progress = preload("res://scripts/progress.gd")
const Palette = preload("res://scripts/palette.gd")
const Copy = preload("res://scripts/copy.gd")
const Ui = preload("res://scripts/ui.gd")
const RiverView = preload("res://scripts/river_view.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const SafeArea = preload("res://scripts/safe_area.gd")

const SAVE_EVERY: float = 2.0
const DRAG_DEAD_ZONE: float = 2.0
const RIVER_MIN: float = 200.0
const CONTROLS_LANDSCAPE_MIN: float = 290.0
## Two lines of this fit a 48 px slot, so the left-behind chip is one size smaller than body text.
const CHIP_FONT: int = 16
const HEADER_BUTTON_MIN: Dictionary = {"pause": 76.0, "menu": 72.0}

var profile: Dictionary = {}
var state: Dictionary = {}
var in_game: bool = false
var paused: bool = false
var recorded: bool = false
## Calmest peak on the stretch before the latest win was recorded; -1 when there was none.
var last_best_before: int = -1
## Milestone or reach line under the latest win; "" when there is none.
var milestone_line: String = ""
var button_steer: int = 0
var drag_steer: int = 0
var save_clock: float = 0.0
var text_scale: float = 1.0
var landscape: bool = false
var screens: Dictionary = {}
var buttons: Array = []
var stretch_buttons: Array = []
var shed_buttons: Dictionary = {}
var chips: Dictionary = {}
var chip_labels: Dictionary = {}
var content: MarginContainer
var scroll_node: ScrollContainer
var page_node: VBoxContainer
var title_label: Label
var header: HBoxContainer
var play: BoxContainer
var board_column: VBoxContainer
var controls: VBoxContainer
var piece_grid: GridContainer
var river: RiverView
var status_label: Label
var letting_go_label: Label
var hint_label: Label
var stillness_bar: ProgressBar
var cooldown_bar: ProgressBar
var left_button: Button
var right_button: Button
var pause_button: Button
var menu_button: Button
var restart_box: HBoxContainer
var continue_button: Button
var progress_label: Label
var pace_button: Button
var text_button: Button
var motion_button: Button
var howto_label: Label
var howto_overlay: Control
var howto_panel: PanelContainer
var howto_scroll: ScrollContainer
var dismiss_button: Button


func _ready() -> void:
	profile = Progress.load_saved()
	theme = Palette.make_theme()
	_build()
	## The safe area belongs to the real window only; a sub-viewport (used by the screenshots and audits) has none.
	if get_viewport() == get_tree().root:
		SafeArea.attach(content)
	resized.connect(_apply_layout)
	apply_text_scale(float(profile["text_percent"]) / 100.0)
	river.set_reduce_motion(bool(profile["reduce_motion"]))
	_apply_layout()
	_refresh_menu()
	_refresh_settings()
	open_stretch(int(profile["stretch"]))
	_show_howto(not bool(profile["onboarded"]))


func _process(delta: float) -> void:
	if in_game:
		_tick(delta)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_APPLICATION_PAUSED]:
		if in_game:
			_save_run()


## Screenshot and tour hook. Dismisses the first-run dialog, starts stretch 1 fresh and plays
## the rules forward (no input) until the first boat is in view, so the river shows real objects.
## One piece is let go on the way, so the left-behind chip shows.
func capture_play_state() -> void:
	if howto_overlay.visible:
		_finish_howto()
	profile["run"] = null
	open_stretch(0)
	var first_y: float = INF
	for boat in Rules.boats(state):
		first_y = minf(first_y, float(boat["y"]))
	var frames: int = 0
	var let_go: int = 0
	while not Rules.is_over(state) and float(state["dist"]) < first_y - 15.0 and frames < 6000:
		if let_go < 1 and Rules.can_let_go(state):
			state = Rules.shed(state, (state["cargo"] as Array)[0])["state"]
			let_go += 1
		state = Rules.step(state, 1.0 / 60.0, 0)["state"]
		frames += 1
	_reset_controls()
	_save_run()
	_refresh()


## Rescales every label and button font from its base size. 1.0, 1.25 or 1.5.
func apply_text_scale(scale: float) -> void:
	text_scale = clampf(scale, 1.0, 1.5)
	_scale_fonts(self)
	_apply_layout()


func _scale_fonts(node: Node) -> void:
	if node is Control and node.has_meta("base_font"):
		var base: int = int(node.get_meta("base_font"))
		node.add_theme_font_size_override("font_size", int(round(float(base) * text_scale)))
	for child in node.get_children():
		_scale_fonts(child)


# ---------- building -------------------------------------------------------

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()
	backdrop.color = Palette.INK
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	content = MarginContainer.new()
	content.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "top", "right", "bottom"]:
		content.add_theme_constant_override("margin_" + side, Ui.MARGIN)
	add_child(content)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	content.add_child(scroll)
	scroll_node = scroll
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 6)
	scroll.add_child(page)
	page_node = page
	_build_header(page)
	page.add_child(_build_menu())
	page.add_child(_build_select())
	page.add_child(_build_settings())
	page.add_child(_build_game())
	howto_overlay = _build_howto()
	add_child(howto_overlay)


func _build_header(page: VBoxContainer) -> void:
	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 6)
	title_label = Ui.heading(Copy.TITLE, Ui.TITLE)
	header.add_child(title_label)
	pause_button = _small_button("Pause", HEADER_BUTTON_MIN["pause"])
	pause_button.add_to_group("primary")
	pause_button.pressed.connect(_on_action_pressed)
	header.add_child(pause_button)
	menu_button = _small_button("Menu", HEADER_BUTTON_MIN["menu"])
	menu_button.pressed.connect(_on_menu_pressed)
	header.add_child(menu_button)
	page.add_child(header)


func _small_button(text: String, min_width: float) -> Button:
	var node := _button(text)
	node.autowrap_mode = TextServer.AUTOWRAP_OFF
	node.custom_minimum_size = Vector2(min_width, Ui.BUTTON_HEIGHT)
	node.size_flags_horizontal = Control.SIZE_SHRINK_END
	return node


## Two cards on one screen are never stacked: the menu holds the restart confirm.
func _build_menu() -> Control:
	var box := _section("menu")
	box.add_child(Ui.label(Copy.TAGLINE, Ui.BODY, Palette.MUTED))
	continue_button = _button("")
	continue_button.pressed.connect(_on_continue_pressed)
	box.add_child(continue_button)
	var choose := _button("Choose a stretch")
	choose.pressed.connect(_show.bind("select"))
	box.add_child(choose)
	var restart := _button("Restart this stretch")
	restart.pressed.connect(_ask_restart)
	box.add_child(restart)
	restart_box = HBoxContainer.new()
	restart_box.add_theme_constant_override("separation", 8)
	restart_box.visible = false
	restart_box.add_child(Ui.label("Start this stretch again?", Ui.BODY))
	var yes := _button("Yes, restart")
	yes.pressed.connect(confirm_restart)
	restart_box.add_child(yes)
	var no := _button("No")
	no.pressed.connect(_cancel_restart)
	restart_box.add_child(no)
	box.add_child(restart_box)
	var settings := _button("Settings")
	settings.pressed.connect(_show.bind("settings"))
	box.add_child(settings)
	var help := _button("How to play")
	help.pressed.connect(_show_howto.bind(true))
	box.add_child(help)
	progress_label = Ui.label("", Ui.BODY, Palette.MUTED)
	box.add_child(progress_label)
	return box


## How to play is a centred dialog over the game. Its text needs no inner scroll at 100%;
## the dismiss button sits at the bottom of the dialog, in group "primary".
func _build_howto() -> Control:
	var overlay := CenterContainer.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	howto_panel = PanelContainer.new()
	overlay.add_child(howto_panel)
	var inner := MarginContainer.new()
	for side in ["left", "top", "right", "bottom"]:
		inner.add_theme_constant_override("margin_" + side, Ui.MARGIN)
	howto_panel.add_child(inner)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 8)
	inner.add_child(column)
	column.add_child(Ui.heading("How to play", Ui.TITLE))
	howto_scroll = ScrollContainer.new()
	howto_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	howto_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(howto_scroll)
	howto_label = Ui.label(Copy.HOW_TO_PLAY)
	howto_scroll.add_child(howto_label)
	dismiss_button = _button("Start")
	dismiss_button.add_to_group("primary")
	dismiss_button.pressed.connect(_finish_howto)
	column.add_child(dismiss_button)
	return overlay


func _build_select() -> Control:
	var box := _section("select")
	box.add_child(Ui.label("Choose a stretch. Finish one to open the next.", Ui.BODY, Palette.MUTED))
	var back := _button("Back to menu")
	back.pressed.connect(_show.bind("menu"))
	box.add_child(back)
	for index in range(Stretches.COUNT):
		var choice := _button("")
		choice.pressed.connect(_on_stretch_pressed.bind(index))
		stretch_buttons.append(choice)
		box.add_child(choice)
	return box


func _build_settings() -> Control:
	var box := _section("settings")
	pace_button = _button("")
	pace_button.pressed.connect(_toggle_pace)
	box.add_child(pace_button)
	text_button = _button("")
	text_button.pressed.connect(_cycle_text)
	box.add_child(text_button)
	motion_button = _button("")
	motion_button.pressed.connect(_toggle_motion)
	box.add_child(motion_button)
	Telemetry.switch_after(motion_button)
	var back := _button("Back to menu")
	back.pressed.connect(_show.bind("menu"))
	box.add_child(back)
	return box


## The play column holds the status lines, the bars and the river (which expands to fill
## the space). The controls sit below it in portrait and to the right in landscape.
func _build_game() -> Control:
	var box := _section("game")
	play = BoxContainer.new()
	play.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play.add_theme_constant_override("separation", 8)
	box.add_child(play)
	board_column = VBoxContainer.new()
	board_column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board_column.add_theme_constant_override("separation", 4)
	play.add_child(board_column)
	status_label = Ui.label("", Ui.SMALL)
	board_column.add_child(status_label)
	letting_go_label = Ui.label("", Ui.SMALL, Palette.MUTED)
	board_column.add_child(letting_go_label)
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 8)
	board_column.add_child(bars)
	stillness_bar = _bar()
	bars.add_child(stillness_bar)
	cooldown_bar = _bar()
	bars.add_child(cooldown_bar)
	river = RiverView.new()
	river.add_to_group("board")
	river.accessibility_name = "River board"
	river.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	river.size_flags_vertical = Control.SIZE_EXPAND_FILL
	river.pointer_target.connect(_on_pointer_target)
	river.pointer_released.connect(_on_pointer_released)
	board_column.add_child(river)
	controls = VBoxContainer.new()
	controls.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_theme_constant_override("separation", 6)
	play.add_child(controls)
	controls.add_child(_steer_row())
	controls.add_child(_piece_grid())
	hint_label = Ui.label("", Ui.SMALL, Palette.MUTED)
	controls.add_child(hint_label)
	return box


func _steer_row() -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	left_button = _button("< Left", Ui.PIECE_HEIGHT)
	left_button.add_to_group("primary")
	left_button.button_down.connect(_set_steer.bind(-1))
	left_button.button_up.connect(_set_steer.bind(0))
	right_button = _button("Right >", Ui.PIECE_HEIGHT)
	right_button.add_to_group("primary")
	right_button.button_down.connect(_set_steer.bind(1))
	right_button.button_up.connect(_set_steer.bind(0))
	row.add_child(left_button)
	row.add_child(right_button)
	return row


## One slot per piece, in a fixed place. A carried piece is a button; a dropped piece is a
## "left behind" chip (plain text, not a control), so the grid never moves when a piece goes.
func _piece_grid() -> Control:
	piece_grid = GridContainer.new()
	piece_grid.columns = 2
	piece_grid.add_theme_constant_override("h_separation", 6)
	piece_grid.add_theme_constant_override("v_separation", 6)
	for item in Rules.ITEMS:
		var label: String = str(Rules.ITEM_DATA[item]["label"])
		var slot := Control.new()
		slot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slot.custom_minimum_size = Vector2(0.0, Ui.PIECE_HEIGHT)
		var piece := _button(label, Ui.PIECE_HEIGHT)
		piece.set_anchors_preset(Control.PRESET_FULL_RECT)
		piece.add_to_group("primary")
		piece.pressed.connect(_shed.bind(item))
		slot.add_child(piece)
		var chip := PanelContainer.new()
		chip.set_anchors_preset(Control.PRESET_FULL_RECT)
		chip.add_theme_stylebox_override("panel", Palette.chip_box())
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.visible = false
		var chip_text := Ui.label("", CHIP_FONT, Palette.MUTED)
		chip_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		chip_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		chip_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_child(chip_text)
		slot.add_child(chip)
		piece_grid.add_child(slot)
		shed_buttons[item] = piece
		chips[item] = chip
		chip_labels[item] = chip_text
	return piece_grid


func _section(name: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = name.capitalize()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	screens[name] = box
	return box


func _button(text: String, height: float = Ui.BUTTON_HEIGHT) -> Button:
	var node := Ui.button(text, height)
	buttons.append(node)
	return node


func _bar() -> ProgressBar:
	var node := ProgressBar.new()
	node.show_percentage = false
	node.max_value = 100.0
	node.custom_minimum_size = Vector2(0.0, 12.0)
	node.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return node


## Landscape (text at 100%): the river on the left, about half the width, and the controls on the right.
## Otherwise the river sits above the controls and takes all the space the controls leave.
func _apply_layout() -> void:
	if not is_inside_tree() or play == null:
		return
	landscape = size.x > size.y and text_scale <= 1.0
	play.vertical = not landscape
	## The page is at least the visible height, so the play column can fill what the controls leave.
	page_node.custom_minimum_size.y = scroll_node.size.y
	## The title wraps badly beside the buttons at larger text, so the header keeps only the buttons there.
	title_label.visible = text_scale <= 1.0
	piece_grid.columns = 2 if text_scale <= 1.0 else 1
	board_column.size_flags_stretch_ratio = 1.0
	controls.size_flags_stretch_ratio = 1.0
	if landscape:
		river.custom_minimum_size = Vector2(RIVER_MIN, 0.0)
		controls.custom_minimum_size = Vector2(CONTROLS_LANDSCAPE_MIN, 0.0)
		controls.size_flags_vertical = Control.SIZE_EXPAND_FILL
	else:
		river.custom_minimum_size = Vector2(0.0, RIVER_MIN * text_scale)
		controls.custom_minimum_size = Vector2(0.0, 0.0)
		controls.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	if howto_panel != null:
		howto_panel.custom_minimum_size = Vector2(minf(size.x * 0.9, 480.0), 0.0)
		howto_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if text_scale > 1.0 else ScrollContainer.SCROLL_MODE_DISABLED


# ---------- screens --------------------------------------------------------

## While the dialog is open the game's buttons are hidden, so nothing sits under the dismiss button.
func _show_howto(on: bool) -> void:
	howto_overlay.visible = on
	menu_button.visible = not on
	pause_button.visible = not on
	controls.visible = not on
	_refresh_howto()


func _show(name: String) -> void:
	if in_game and name != "game":
		_save_run()
	for key in screens.keys():
		screens[key].visible = key == name
	in_game = name == "game"
	restart_box.visible = false
	if name == "select":
		_refresh_select()
	if name == "game":
		_refresh()
	if name == "menu":
		_refresh_menu()
	if name == "settings":
		_refresh_settings()


func _refresh_menu() -> void:
	var index: int = int(profile["stretch"])
	continue_button.text = "Continue: " + Stretches.title_of(index)
	progress_label.text = "Cleared %d of %d stretches. Open: %d." % [
		(profile["cleared"] as Array).size(), Stretches.COUNT, int(profile["unlocked"])]


func _refresh_howto() -> void:
	if dismiss_button == null:
		return
	dismiss_button.text = "Start" if not bool(profile["onboarded"]) else "Close"


func _refresh_settings() -> void:
	pace_button.text = "Pace: %s" % String(profile["pace"]).capitalize()
	text_button.text = "Text size: %d%%" % int(profile["text_percent"])
	motion_button.text = "Reduce motion: %s" % ("On" if bool(profile["reduce_motion"]) else "Off")


func _refresh_select() -> void:
	var cleared: Array = profile["cleared"]
	var best: Dictionary = profile["best_peak"]
	var unlocked: int = int(profile["unlocked"])
	for index in range(Stretches.COUNT):
		var choice: Button = stretch_buttons[index]
		## The first stretch of each reach starts with the reach name on its own line.
		var heading: String = Stretches.reach_name(index) + "\n" if index % Stretches.REACH_SIZE == 0 else ""
		if index >= unlocked:
			choice.text = "%s%s: locked. Finish stretch %d first." % [heading, Stretches.title_of(index), index]
			choice.disabled = true
		else:
			var word: String = "cleared" if cleared.has(index) else "open"
			if cleared.has(index) and best.has(str(index)):
				word += " · calmest peak %d" % int(best[str(index)])
			choice.text = "%s%s: %s" % [heading, Stretches.title_of(index), word]
			choice.disabled = false


func _on_menu_pressed() -> void:
	_show("menu")


func _on_continue_pressed() -> void:
	open_stretch(int(profile["stretch"]))


func _on_stretch_pressed(index: int) -> void:
	open_stretch(index)


func _on_next_pressed() -> void:
	var next: int = int(state["index"]) + 1
	if next < Stretches.COUNT:
		open_stretch(next)
	else:
		_show("select")


func _finish_howto() -> void:
	profile["onboarded"] = true
	Progress.save(profile)
	_show_howto(false)


## Opens a stretch. The same stretch and pace resumes a saved run; otherwise a new run starts.
func open_stretch(index: int) -> void:
	if in_game:
		_save_run()
	profile["stretch"] = Stretches.clamp_index(index)
	var saved: Variant = profile["run"]
	if typeof(saved) == TYPE_DICTIONARY:
		var restored: Dictionary = Rules.restore(saved)
		if not restored.is_empty() and int(restored["index"]) == int(profile["stretch"]) and restored["pace"] == profile["pace"]:
			state = restored
			_reset_controls()
			_show("game")
			return
	_start_run(int(profile["stretch"]))
	_show("game")


func _start_run(index: int) -> void:
	state = Rules.new_run(index, String(profile["pace"]))
	last_best_before = -1
	milestone_line = ""
	profile["runs"] = int(profile["runs"]) + 1
	_reset_controls()
	_save_run()


func _reset_controls() -> void:
	recorded = false
	paused = false
	button_steer = 0
	drag_steer = 0


## Restart is asked for in the menu, and only then does it throw the run away.
func _ask_restart() -> void:
	restart_box.visible = true


func _cancel_restart() -> void:
	restart_box.visible = false


func confirm_restart() -> void:
	restart_box.visible = false
	_start_run(int(profile["stretch"]))
	_show("game")


func _toggle_pace() -> void:
	profile["pace"] = "slow" if profile["pace"] == "normal" else "normal"
	profile["run"] = null
	Progress.save(profile)
	_refresh_settings()


func _cycle_text() -> void:
	var percents: Array = Progress.TEXT_PERCENTS
	var at: int = percents.find(int(profile["text_percent"]))
	profile["text_percent"] = percents[(at + 1) % percents.size()]
	apply_text_scale(float(profile["text_percent"]) / 100.0)
	Progress.save(profile)
	_refresh_settings()


func _toggle_motion() -> void:
	profile["reduce_motion"] = not bool(profile["reduce_motion"])
	river.set_reduce_motion(bool(profile["reduce_motion"]))
	Progress.save(profile)
	_refresh_settings()


# ---------- the run --------------------------------------------------------

## The header button: Pause or Resume while running, Next stretch after a win, Try again after a loss.
func _on_action_pressed() -> void:
	if state.is_empty():
		return
	if Rules.is_won(state):
		_on_next_pressed()
	elif Rules.is_over(state):
		_start_run(int(state["index"]))
		_refresh()
	else:
		paused = not paused
		_refresh()


## The rules step only while a run is live: the first-run How to play is open, the Menu or a
## confirm dialog is open, or the game is paused. Nothing moves before the first Start.
func _rules_live() -> bool:
	if not in_game or paused or state.is_empty() or Rules.is_over(state):
		return false
	if howto_overlay.visible or restart_box.visible:
		return false
	return not (screens["menu"] as Control).visible


func _tick(dt: float) -> void:
	if dt <= 0.0 or not _rules_live():
		return
	var result: Dictionary = Rules.step(state, minf(dt, Rules.MAX_DT), _steer())
	if not bool(result["ok"]):
		return
	state = result["state"]
	save_clock += dt
	if Rules.is_over(state):
		_record_end()
	elif save_clock >= SAVE_EVERY:
		_save_run()
	_refresh()


func _steer() -> int:
	return button_steer if button_steer != 0 else drag_steer


func _set_steer(value: int) -> void:
	button_steer = value


func _on_pointer_target(world_x: float) -> void:
	if state.is_empty():
		return
	var dx: float = world_x - float(state["x"])
	drag_steer = 0 if absf(dx) < DRAG_DEAD_ZONE else int(signf(dx))


func _on_pointer_released() -> void:
	drag_steer = 0


## The rules refuse a piece button press that is not ready; a refused press changes nothing.
func _shed(item: String) -> void:
	if state.is_empty():
		return
	var result: Dictionary = Rules.shed(state, item)
	if bool(result["ok"]):
		state = result["state"]
		_save_run()
	_refresh()


func _save_run() -> void:
	save_clock = 0.0
	if state.is_empty() or Rules.is_over(state):
		profile["run"] = null
	else:
		profile["run"] = Rules.snapshot(state)
	Progress.save(profile)


func _record_end() -> void:
	if recorded:
		return
	recorded = true
	var index: int = int(state["index"])
	var cleared: Array = profile["cleared"]
	if Rules.is_won(state):
		profile["wins"] = int(profile["wins"]) + 1
		var cleared_before: int = cleared.size()
		if not cleared.has(index):
			cleared.append(index)
			cleared.sort()
		milestone_line = Copy.milestone_for(cleared_before, cleared.size(), index)
		profile["unlocked"] = mini(maxi(int(profile["unlocked"]), index + 2), Stretches.COUNT)
		var best: Dictionary = profile["best_peak"]
		var key: String = str(index)
		var peak: int = clampi(int(round(float(state["peak"]))), 0, 100)
		last_best_before = int(best.get(key, -1))
		best[key] = mini(last_best_before, peak) if last_best_before >= 0 else peak
	else:
		last_best_before = -1
		milestone_line = ""
		var losses: Dictionary = profile["losses"]
		var key: String = str(index)
		losses[key] = int(losses.get(key, 0)) + 1
	profile["run"] = null
	Progress.save(profile)


func _refresh() -> void:
	if river == null or state.is_empty():
		return
	river.show_state(state)
	var over: bool = Rules.is_over(state)
	var won: bool = Rules.is_won(state)
	var percent: int = int(round(Rules.progress_ratio(state) * 100.0))
	var fluster: int = int(round(float(state["fluster"])))
	var line: String = "Stretch %d · %d%% · Fluster %d/100" % [int(state["index"]) + 1, percent, fluster]
	if won:
		var peak: int = clampi(int(round(float(state["peak"]))), 0, 100)
		line = "Reached the mouth. %s cleared. Peak Fluster %d." % [Stretches.title_of(int(state["index"])), peak]
		if last_best_before >= 0 and peak < last_best_before:
			line += " Calmest yet (was %d)." % last_best_before
		if milestone_line != "":
			line += "\n" + milestone_line
	elif over:
		line = "Fluster full. Stretch %d lost." % (int(state["index"]) + 1)
	elif paused:
		line = "Paused. " + line
	status_label.text = line
	letting_go_label.text = Rules.letting_go_hint(state)
	stillness_bar.value = Rules.stillness_ratio(state) * 100.0
	var ready: float = 1.0 - float(state["cooldown"]) / Rules.drop_cooldown(state)
	cooldown_bar.value = clampf(ready, 0.0, 1.0) * 100.0
	for item in Rules.ITEMS:
		var carried: bool = (state["cargo"] as Array).has(item)
		var label: String = str(Rules.ITEM_DATA[item]["label"])
		var piece: Button = shed_buttons[item]
		piece.visible = carried
		piece.text = label
		piece.disabled = over or paused or Rules.drop_block_reason(state, item) != ""
		(chips[item] as PanelContainer).visible = not carried
		(chip_labels[item] as Label).text = "%s — left behind" % label
	left_button.disabled = over
	right_button.disabled = over
	if won:
		pause_button.text = "Next stretch"
	elif over:
		pause_button.text = "Try again"
	else:
		pause_button.text = "Resume" if paused else "Pause"
	var losses: int = int((profile["losses"] as Dictionary).get(str(int(state["index"])), 0))
	hint_label.text = Copy.hint_for(losses)
	hint_label.visible = hint_label.text != ""
	river.accessibility_name = "River board, %d%% to the mouth, Fluster %d of 100, %d pieces aboard" % [
		percent, fluster, Rules.carried_count(state)]
