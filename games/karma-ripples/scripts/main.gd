extends Control
## Ripples (MM-007): place at most one intention on one villager at one moment,
## then watch the village square run its fixed 60-second loop. Rules live in
## karma_rules.gd; this script only lays out the screen and forwards input.

const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Progress = preload("res://scripts/progress.gd")
const Hints = preload("res://scripts/hints.gd")
const Copy = preload("res://scripts/copy.gd")
const UiTheme = preload("res://scripts/ui_theme.gd")
const UiDialogs = preload("res://scripts/ui_dialogs.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Palette = preload("res://scripts/palette.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const GUTTER: int = 16
const SEPARATION: int = 8
const HEADER_HEIGHT: float = 48.0
const CONTROLS_HEIGHT: float = 4 * 48.0 + 4 * SEPARATION
const CHAIN_LINES_MAX: int = 80

var progress: Dictionary = {}
var state: Dictionary = {}
var scene_index: int = 0
var kind: String = "patience"
var villager_id: String = ""
var moment: int = 0
var placed: bool = false
var playing: bool = false
var clock: float = 0.0
var chain_shown: int = -1
var theme_ref: Theme
var board: BoardView
var stage: BoxContainer
var controls_box: VBoxContainer
var intro_page: int = 0
var intro_text: Label
var intro_button: Button
var menu_button: Button
var kind_button: Button
var villager_button: Button
var moment_slider: HSlider
var moment_label: Label
var place_button: Button
var play_button: Button
var step_button: Button
var next_button: Button
var title_label: Label
var status_label: Label
var intent_note: Label
var hint_label: Label
var result_label: Label
var chain_list: VBoxContainer
var overlays: Dictionary = {}
var settings_buttons: Dictionary = {}
var scene_list: VBoxContainer


func _ready() -> void:
	progress = Progress.load_saved()
	theme_ref = UiTheme.build()
	theme = theme_ref
	_build_screen()
	_build_overlays()
	resized.connect(_relayout)
	scene_index = clampi(int(progress["last"]), 0, Scenes.COUNT - 1)
	if not Progress.is_unlocked(progress, scene_index):
		scene_index = 0
	apply_text_scale(int(progress["text_scale"]) / 100.0)
	board.set_motion(not bool(progress["reduce_motion"]))
	_restore_run()
	_relayout()
	if not bool(progress["intro_seen"]):
		_open("intro")


func _process(delta: float) -> void:
	if not playing or state.is_empty() or bool(state["finished"]):
		return
	clock += delta
	var interval: float = Progress.tick_seconds(str(progress["pace"]))
	if clock >= interval:
		clock -= interval
		_advance()


## Root script hook for the layout audit: rescales every font size from the theme.
func apply_text_scale(scale: float) -> void:
	UiTheme.apply_scale(theme_ref, scale)
	_relayout()


## Root script hook for the screenshot tool: dismisses overlays, places the known
## untangling intention in scene 1 and plays 10 ticks so villagers and the list show.
func capture_play_state() -> void:
	_hide_overlays()
	progress["intro_seen"] = true
	_choose_scene(0)
	var solution: Dictionary = Scenes.scene(0)["solution"]
	_select_kind(str(solution["kind"]))
	_select_villager(str(solution["villager"]))
	_on_moment(float(solution["tick"]))
	_on_place()
	for _i in range(10):
		_advance()
	_refresh()


# --- screen ------------------------------------------------------------------

func _build_screen() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, GUTTER)
	add_child(margin)
	SafeArea.attach(margin)
	var page := ScrollContainer.new()
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(page)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", SEPARATION)
	page.add_child(column)
	column.add_child(_header())
	stage = BoxContainer.new()
	stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage.add_theme_constant_override("separation", 12)
	column.add_child(stage)
	board = BoardView.new()
	board.villager_chosen.connect(_on_villager_tapped)
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	stage.add_child(board)
	stage.add_child(_controls())
	column.add_child(_text("What caused what", ""))
	column.add_child(_chain_panel())
	status_label = _text("", "Small")
	column.add_child(status_label)
	intent_note = _text(Copy.NO_INTENTION)
	column.add_child(intent_note)
	hint_label = _text("")
	column.add_child(hint_label)
	result_label = _text("")
	column.add_child(result_label)


func _header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	row.add_theme_constant_override("separation", SEPARATION)
	title_label = Label.new()
	title_label.text = "Ripples"
	title_label.theme_type_variation = "Title"
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(title_label)
	menu_button = UiDialogs.button("Menu", _open.bind("menu"))
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	menu_button.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	row.add_child(menu_button)
	return row


func _controls() -> VBoxContainer:
	var column := VBoxContainer.new()
	controls_box = column
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", SEPARATION)
	kind_button = UiDialogs.button("", _cycle_kind, true)
	kind_button.accessibility_name = "Intention. Tap to change."
	column.add_child(kind_button)
	villager_button = UiDialogs.button("", _cycle_villager, true)
	villager_button.accessibility_name = "Villager. Tap to change."
	column.add_child(villager_button)
	var moment_row := HBoxContainer.new()
	moment_row.add_theme_constant_override("separation", SEPARATION)
	moment_slider = HSlider.new()
	moment_slider.min_value = 0
	moment_slider.max_value = Rules.LOOP_TICKS - 1
	moment_slider.step = 1
	moment_slider.custom_minimum_size = Vector2(0, HEADER_HEIGHT)
	moment_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	moment_slider.accessibility_name = "Intention moment"
	moment_slider.add_to_group("primary")
	moment_slider.value_changed.connect(_on_moment)
	moment_row.add_child(moment_slider)
	moment_label = _text("", "Small")
	moment_label.custom_minimum_size = Vector2(120, 0)
	moment_row.add_child(moment_label)
	column.add_child(moment_row)
	var actions := HFlowContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_theme_constant_override("h_separation", SEPARATION)
	actions.add_theme_constant_override("v_separation", SEPARATION)
	place_button = UiDialogs.button("Place", _on_place, true)
	play_button = UiDialogs.button("Play", _on_play, true)
	step_button = UiDialogs.button("Step", _on_step, true)
	next_button = UiDialogs.button(Copy.NEXT_SCENE_BUTTON, _on_next_scene, true)
	next_button.visible = false
	for b in [place_button, play_button, step_button, next_button]:
		b.autowrap_mode = TextServer.AUTOWRAP_OFF
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		actions.add_child(b)
	column.add_child(actions)
	return column


## One tap from a solved scene to the next one, which the solve has just unlocked.
func _on_next_scene() -> void:
	if Progress.is_unlocked(progress, scene_index + 1):
		_choose_scene(scene_index + 1)


func _chain_panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 160)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	chain_list = VBoxContainer.new()
	chain_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chain_list.add_theme_constant_override("separation", SEPARATION)
	scroll.add_child(chain_list)
	return panel


func _text(value: String, variation: String = "") -> Label:
	var label := UiDialogs.text(value, variation)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return label


## Portrait stacks board over controls; landscape puts them side by side.
func _relayout() -> void:
	if board == null:
		return
	var landscape: bool = size.x > size.y
	stage.vertical = not landscape
	var side: float
	if landscape:
		side = minf(size.y - 2 * GUTTER - HEADER_HEIGHT - SEPARATION, (size.x - 2 * GUTTER) * 0.5)
	else:
		side = minf(size.x - 2 * GUTTER, size.y - 2 * GUTTER - HEADER_HEIGHT - CONTROLS_HEIGHT - 5 * SEPARATION)
	side = maxf(side, 160.0)
	board.custom_minimum_size = Vector2(side, side)
	_fit_overlays()


# --- overlays ----------------------------------------------------------------

func _build_overlays() -> void:
	var intro: Dictionary = UiDialogs.make("How to play", true)
	intro_text = UiDialogs.text(Copy.HOW_TO_PAGES[0])
	intro["body"].add_child(intro_text)
	intro_button = UiDialogs.button("", _intro_next, true)
	intro["footer"].add_child(intro_button)
	_add_overlay("intro", intro)

	var menu: Dictionary = UiDialogs.make("Menu")
	menu["body"].add_child(UiDialogs.button("Scenes", _open_scenes))
	menu["body"].add_child(UiDialogs.button("Settings", _open.bind("settings")))
	menu["body"].add_child(UiDialogs.button("How to play", _open.bind("intro_again")))
	menu["body"].add_child(UiDialogs.button("Restart this scene", _restart_from_menu))
	menu["footer"].add_child(UiDialogs.button("Close", _close.bind("menu"), true))
	_add_overlay("menu", menu)

	var scenes: Dictionary = UiDialogs.make("Scenes")
	scene_list = VBoxContainer.new()
	scene_list.add_theme_constant_override("separation", SEPARATION)
	scene_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scenes["body"].add_child(scene_list)
	scenes["footer"].add_child(UiDialogs.text(Copy.ONE_PER_RUN, "Small"))
	scenes["footer"].add_child(UiDialogs.button("Close", _close.bind("scenes"), true))
	_add_overlay("scenes", scenes)

	var settings: Dictionary = UiDialogs.make("Settings")
	settings_buttons["pace"] = UiDialogs.button("", _on_pace_pressed)
	settings_buttons["text"] = UiDialogs.button("", _on_text_size_pressed)
	settings_buttons["motion"] = UiDialogs.button("", _on_motion_pressed)
	for key in ["pace", "text", "motion"]:
		settings["body"].add_child(settings_buttons[key])
	Telemetry.switch_after(settings_buttons["motion"])
	settings["footer"].add_child(UiDialogs.button("Close", _close.bind("settings"), true))
	_add_overlay("settings", settings)


func _add_overlay(key: String, dialog: Dictionary) -> void:
	var root: Control = dialog["root"]
	root.visible = false
	add_child(root)
	overlays[key] = dialog


func _fit_overlays() -> void:
	for key in overlays:
		UiDialogs.fit(overlays[key], size)


func _open(key: String) -> void:
	if key == "settings":
		_refresh_settings()
	if key == "intro_again":
		key = "intro"
	var dialog: Dictionary = overlays[key]
	if key == "intro":
		show_intro_page(0)
	_show(dialog["root"])


func _show(root: Control) -> void:
	root.visible = true
	_sync_page_visibility()
	root.modulate.a = 1.0
	if not bool(progress["reduce_motion"]):
		root.modulate.a = 0.0
		var tween := root.create_tween()
		tween.tween_property(root, "modulate:a", 1.0, 0.18)


func _close(key: String) -> void:
	(overlays[key]["root"] as Control).visible = false
	_sync_page_visibility()


func _hide_overlays() -> void:
	for key in overlays:
		(overlays[key]["root"] as Control).visible = false
	_sync_page_visibility()


## While a dialog is open, the page's buttons sit under it, so they are hidden too.
## The board and the text stay visible behind the dim layer.
func _sync_page_visibility() -> void:
	var open: bool = false
	for key in overlays:
		open = open or (overlays[key]["root"] as Control).visible
	if controls_box != null:
		controls_box.visible = not open
	if menu_button != null:
		menu_button.visible = not open


func _intro_next() -> void:
	if intro_page < Copy.HOW_TO_PAGES.size() - 1:
		show_intro_page(intro_page + 1)
	else:
		_dismiss_intro()


## Shows one page of How to play; the footer button counts pages or starts the game.
func show_intro_page(page: int) -> void:
	intro_page = clampi(page, 0, Copy.HOW_TO_PAGES.size() - 1)
	intro_text.text = str(Copy.HOW_TO_PAGES[intro_page])
	var last: bool = intro_page == Copy.HOW_TO_PAGES.size() - 1
	intro_button.text = Copy.INTRO_BUTTON if last else "Next: %d of %d" % [intro_page + 1, Copy.HOW_TO_PAGES.size()]
	UiDialogs.fit(overlays["intro"], size)


func _dismiss_intro() -> void:
	progress["intro_seen"] = true
	_save()
	_close("intro")


func _restart_from_menu() -> void:
	_close("menu")
	_new_run()


func _open_scenes() -> void:
	_close("menu")
	for child in scene_list.get_children():
		scene_list.remove_child(child)
		child.queue_free()
	for index in range(Scenes.COUNT):
		var open: bool = Progress.is_unlocked(progress, index)
		var status: String = Copy.SCENE_LOCKED
		if open:
			status = Copy.SCENE_SOLVED if bool(progress["solved"][index]) else Copy.SCENE_OPEN
		var label := "%d. %s. %s" % [index + 1, Scenes.scene(index)["title"], status]
		var b := UiDialogs.button(label, _choose_scene_from_list.bind(index))
		b.disabled = not open
		scene_list.add_child(b)
	_show(overlays["scenes"]["root"])


func _choose_scene_from_list(index: int) -> void:
	_close("scenes")
	_choose_scene(index)


func _refresh_settings() -> void:
	settings_buttons["pace"].text = "Pace: %s. Tap to change." % ("Slow, one tick a second" if progress["pace"] == "slow" else "Normal, two ticks a second")
	settings_buttons["text"].text = "Text size: %d%%. Tap to change." % int(progress["text_scale"])
	settings_buttons["motion"].text = "Reduce motion: %s. Tap to change." % ("on" if progress["reduce_motion"] else "off")


func _on_pace_pressed() -> void:
	progress["pace"] = "normal" if progress["pace"] == "slow" else "slow"
	_save()
	_refresh_settings()
	_refresh()


func _on_text_size_pressed() -> void:
	var at: int = Progress.TEXT_SCALES.find(int(progress["text_scale"]))
	progress["text_scale"] = Progress.TEXT_SCALES[(at + 1) % Progress.TEXT_SCALES.size()]
	apply_text_scale(int(progress["text_scale"]) / 100.0)
	_save()
	_refresh_settings()


func _on_motion_pressed() -> void:
	progress["reduce_motion"] = not bool(progress["reduce_motion"])
	board.set_motion(not bool(progress["reduce_motion"]))
	_save()
	_refresh_settings()


# --- run and choices ---------------------------------------------------------

func _choose_scene(index: int) -> void:
	scene_index = index
	progress["last"] = index
	_new_run()


func _new_run() -> void:
	progress["last"] = scene_index
	state = Rules.new_scenario(scene_index)
	placed = false
	playing = false
	clock = 0.0
	chain_shown = -1
	board.forget_run()
	_populate_villagers()
	_save()
	_refresh()


func _populate_villagers() -> void:
	villager_id = str(state["villagers"][0]["id"]) if not (state["villagers"] as Array).is_empty() else ""
	_refresh()


func _select_kind(option: String) -> void:
	kind = option
	_refresh()


func _select_villager(id: String) -> void:
	if Rules.index_of(state, id) >= 0:
		villager_id = id
	_refresh()


## Tapping the intention button steps through the four intentions.
func _cycle_kind() -> void:
	if _locked():
		return
	var at: int = (Rules.KINDS.find(kind) + 1) % Rules.KINDS.size()
	kind = str(Rules.KINDS[at])
	_refresh()


## Tapping the villager button steps through the eight villagers.
func _cycle_villager() -> void:
	if _locked():
		return
	var at: int = Rules.index_of(state, villager_id)
	var next: int = (at + 1) % (state["villagers"] as Array).size()
	villager_id = str(state["villagers"][next]["id"])
	_refresh()


func _on_villager_tapped(id: String) -> void:
	if _locked():
		intent_note.text = "The run has started. Restart to choose a different villager."
		return
	_select_villager(id)


func _on_moment(value: float) -> void:
	moment = int(value)
	_refresh()


func _locked() -> bool:
	return placed or int(state["tick"]) > 0


func _on_place() -> void:
	if placed or int(state["tick"]) != 0:
		return
	var result: Dictionary = Rules.place_intention(state, villager_id, kind, moment)
	if not bool(result["ok"]):
		intent_note.text = "Not placed: %s." % result["error"]
		return
	state = result["state"]
	placed = true
	_save()
	_refresh()


func _on_play() -> void:
	if bool(state["finished"]):
		return
	playing = not playing
	_refresh()


func _on_step() -> void:
	playing = false
	_advance()


func _advance() -> void:
	if state.is_empty() or bool(state["finished"]):
		return
	state = Rules.step(state)
	if bool(state["finished"]):
		playing = false
		_finish()
	_save()
	_refresh()


func _finish() -> void:
	if Rules.upset_count(state) == 0:
		Progress.mark_solved(progress, scene_index)
	else:
		Progress.record_fail(progress, scene_index)


func _restore_run() -> void:
	var run: Dictionary = progress["run"]
	if run.is_empty() or int(run["scene"]) != scene_index:
		_new_run()
		return
	state = Progress.replay(run)
	placed = bool(run["placed"])
	playing = false
	chain_shown = -1
	_populate_villagers()
	kind = str(run["kind"])
	_select_villager(str(run["villager"]))
	moment = int(run["intention_tick"])
	moment_slider.set_value_no_signal(moment)
	_refresh()


func _save() -> void:
	var run: Dictionary = {}
	if not state.is_empty() and (placed or int(state["tick"]) > 0):
		run = {
			"scene": scene_index, "placed": placed, "villager": villager_id, "kind": kind,
			"intention_tick": int(state["intention"]["tick"]) if placed else moment,
			"tick": int(state["tick"]),
		}
	progress["run"] = run
	Progress.save(progress)


# --- display -----------------------------------------------------------------

func _refresh() -> void:
	if state.is_empty():
		return
	var tick: int = int(state["tick"])
	var finished: bool = bool(state["finished"])
	var locked: bool = _locked()
	var scene_title: String = str(Scenes.scene(scene_index)["title"])
	board.show_state(state, villager_id if placed else "")
	status_label.text = "Scene %d of %d: %s. Time %.1f s of 60 s. Upset now: %d." % [
		scene_index + 1, Scenes.COUNT, scene_title, tick * Rules.TICK_SECONDS, Rules.upset_count(state)]
	moment_label.text = "At %.1f s" % (moment * Rules.TICK_SECONDS)
	moment_slider.set_value_no_signal(moment)
	moment_slider.editable = not locked
	kind_button.disabled = locked
	villager_button.disabled = locked
	kind_button.text = str(Rules.KIND_LABELS[kind])
	var who: Dictionary = state["villagers"][maxi(Rules.index_of(state, villager_id), 0)]
	villager_button.text = "%s (%s)" % [who["name"], who["role"]]
	place_button.disabled = locked
	play_button.text = "Pause" if playing else ("Resume" if tick > 0 and not finished else "Play")
	play_button.disabled = finished
	step_button.disabled = finished or playing
	_refresh_intent_note()
	_refresh_result(finished)
	_refresh_chain()


func _refresh_intent_note() -> void:
	if placed:
		intent_note.text = "Placed: %s on %s at %.1f s. One intention only." % [
			Rules.KIND_LABELS[kind], _villager_name(villager_id), int(state["intention"]["tick"]) * Rules.TICK_SECONDS]
	elif int(state["tick"]) > 0:
		intent_note.text = "The run has started with no intention."
	else:
		intent_note.text = "Selected: %s, %s. Press Place to set it. Placing one is optional." % [
			_villager_name(villager_id), Rules.KIND_LABELS[kind]]


func _refresh_result(finished: bool) -> void:
	var solved_now: bool = finished and Rules.upset_count(state) == 0
	next_button.visible = solved_now and Progress.is_unlocked(progress, scene_index + 1)
	if not finished:
		result_label.text = "The loop runs for 60 seconds. Watch who is upset at the end."
		hint_label.text = ""
		return
	var upset: int = Rules.upset_count(state)
	result_label.text = "End of the loop: %d upset %s." % [upset, "villager" if upset == 1 else "villagers"]
	if upset == 0:
		result_label.text += " The square is untangled."
		hint_label.text = ""
		return
	hint_label.text = Hints.hint_for(int(progress["fails"][scene_index]))


func _refresh_chain() -> void:
	var lines: Array = Rules.chain_lines(state)
	var count: int = lines.size()
	if count == chain_shown:
		return
	chain_shown = count
	for child in chain_list.get_children():
		chain_list.remove_child(child)
		child.queue_free()
	if lines.is_empty():
		chain_list.add_child(_text("Nothing has caused anything else yet."))
		return
	for line in lines.slice(0, CHAIN_LINES_MAX):
		chain_list.add_child(_text(str(line)))


func _villager_name(id: String) -> String:
	var index: int = Rules.index_of(state, id)
	return str(state["villagers"][index]["name"]) if index >= 0 else id
