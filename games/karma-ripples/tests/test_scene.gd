extends SceneTree
## Ripples scene: the main screen builds its controls, onboarding is shown once,
## taps and gestures reach the board without scrolling the page, reduce motion
## changes what is drawn but not the outcome, text size rescales the theme, and a
## run resumes after a restart.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/karma_rules.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Grid = preload("res://scripts/karma_grid.gd")
const Copy = preload("res://scripts/copy.gd")

var checks: int = 0
var failures: int = 0
var viewport: SubViewport


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_remove_saves()
	var app: Control = await _start()
	expect(app != null, "main scene loads")
	if app == null:
		quit(1)
		return
	expect(app.state["tick"] == 0 and not app.placed, "scene starts before the loop")
	expect((app.overlays["intro"]["root"] as Control).visible, "onboarding overlay shows on the first run")
	app._dismiss_intro()
	expect(bool(app.progress["intro_seen"]), "dismissing onboarding is remembered")
	expect(not (app.overlays["intro"]["root"] as Control).visible, "onboarding overlay closes")
	expect(app.place_button.custom_minimum_size.y >= 48.0, "place button is at least 48 px tall")
	expect(app.play_button.custom_minimum_size.y >= 48.0, "play button is at least 48 px tall")
	expect(app.board.is_in_group("board"), "the square is in group board")
	expect(app.board.accessibility_name != "", "the square has an accessible name")
	expect(app.moment_slider.accessibility_name != "", "the moment slider has an accessible name")

	await _check_touch_on_board(app)
	await _check_intention_flow(app)
	app = await _check_restart_and_resume(app)
	_check_reduce_motion(app)
	_check_text_scale(app)
	_check_scene_list(app)
	_check_full_run_and_hint(app)
	_check_capture_state(app)
	await _check_layouts()

	app.queue_free()
	viewport.queue_free()
	await process_frame
	_remove_saves()
	print("Ripples scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## The screen runs inside a phone-sized SubViewport: headless input only reaches
## the GUI through a sized viewport.
func _start() -> Control:
	var packed: PackedScene = load("res://scenes/main.tscn")
	if packed == null:
		return null
	viewport = SubViewport.new()
	viewport.size = Vector2i(414, 896)
	viewport.gui_embed_subwindows = true
	root.add_child(viewport)
	var app: Control = packed.instantiate()
	viewport.add_child(app)
	for _i in range(3):
		await process_frame
	return app


func _remove_saves() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Viewport position of a villager's square on the board.
func _screen_point(app: Control, index: int) -> Vector2:
	var board: Control = app.board
	var cell: float = board.cell_size()
	var origin: Vector2 = (board.size - Vector2(cell, cell) * Grid.SIZE) * 0.5
	var c: Vector2i = Grid.cell_of(app.state["villagers"][index])
	return board.get_global_rect().position + origin + (Vector2(c.x, c.y) + Vector2(0.5, 0.5)) * cell


func _scroll_offsets(node: Node, out: Array) -> void:
	if node is ScrollContainer:
		out.append([node, (node as ScrollContainer).scroll_vertical])
	for child in node.get_children():
		_scroll_offsets(child, out)


func _check_touch_on_board(app: Control) -> void:
	app._new_run()
	var before: Array = []
	_scroll_offsets(app, before)
	var target: int = 2
	var point: Vector2 = _screen_point(app, target)
	expect(Rect2(Vector2.ZERO, Vector2(viewport.size)).has_point(point), "the square is on the phone screen")
	var tap := InputEventScreenTouch.new()
	tap.index = 0
	tap.pressed = true
	tap.position = point
	viewport.push_input(tap)
	await process_frame
	expect(str(app.villager_id) == str(app.state["villagers"][target]["id"]),
		"a tap on a villager on the square chooses that villager")
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = point + Vector2(0, -60)
	drag.relative = Vector2(0, -60)
	viewport.push_input(drag)
	await process_frame
	var hold := InputEventScreenTouch.new()
	hold.index = 1
	hold.pressed = true
	hold.position = point + Vector2(0, 30)
	viewport.push_input(hold)
	await process_frame
	var after: Array = []
	_scroll_offsets(app, after)
	var unchanged: bool = before.size() == after.size()
	for i in range(before.size()):
		unchanged = unchanged and before[i][1] == after[i][1]
	expect(unchanged, "gestures over the square never scroll the page")
	expect(before.size() >= 2, "the page and the list both scroll (%d scroll containers)" % before.size())
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = point
	viewport.push_input(release)
	await process_frame


func _check_intention_flow(app: Control) -> void:
	app._new_run()
	app._select_kind("hold_door")
	app._select_villager("mara")
	app._on_moment(0.0)
	app._on_place()
	expect(app.placed and app.state["intention"]["villager"] == "mara", "placing one intention works")
	expect(app.place_button.disabled, "place button locks after placing")
	expect(app.kind_button.disabled and app.villager_button.disabled, "intention and villager lock after placing")
	app._on_place()
	expect((app.state["events"] as Array).size() == 1, "a second placement is ignored")
	app._on_step()
	expect(int(app.state["tick"]) == 1, "step advances one tick")
	app._on_play()
	expect(app.playing, "play starts playback")
	app._on_play()
	expect(not app.playing, "pressing play again pauses")
	app._on_villager_tapped("tobin")
	expect(str(app.villager_id) == "mara", "a villager cannot change once the run has started")
	expect(app.intent_note.text != "", "the note explains why nothing changed")


func _check_restart_and_resume(app: Control) -> Control:
	app._new_run()
	app._select_kind("patience")
	app._select_villager("mara")
	app._on_moment(0.0)
	app._on_place()
	for _i in range(10):
		app._on_step()
	var tick: int = int(app.state["tick"])
	var placed_at: int = int(app.state["intention"]["tick"])
	app.queue_free()
	viewport.queue_free()
	await process_frame
	var again: Control = await _start()
	again._dismiss_intro()
	expect(int(again.state["tick"]) == tick, "a run resumes at the saved tick after a restart (%d)" % tick)
	expect(again.placed and int(again.state["intention"]["tick"]) == placed_at,
		"a run resumes with its one intention")
	again._new_run()
	expect(not again.placed and int(again.state["tick"]) == 0, "restart clears the run")
	return again


func _check_reduce_motion(app: Control) -> void:
	app._choose_scene(app.scene_index)
	app._select_kind("patience")
	app._select_villager("mara")
	app._on_place()
	app.progress["reduce_motion"] = false
	app.board.set_motion(true)
	app._on_motion_pressed()
	expect(bool(app.progress["reduce_motion"]) and not app.board.motion,
		"reduce motion on turns the square's motion off")
	for _i in range(Rules.LOOP_TICKS):
		app._on_step()
	expect(app.board.ring_count() == 0, "with reduce motion on, no snap rings are drawn")
	var quiet: int = Rules.upset_count(app.state)
	app._on_motion_pressed()
	expect(not bool(app.progress["reduce_motion"]) and app.board.motion,
		"reduce motion off turns the square's motion back on")
	app._choose_scene(app.scene_index)
	app._select_kind("patience")
	app._select_villager("mara")
	app._on_place()
	for _i in range(Rules.LOOP_TICKS):
		app._on_step()
	var loud: int = Rules.upset_count(app.state)
	expect(quiet == loud, "the seeded outcome is identical with reduce motion on and off")
	var direct: Dictionary = Rules.run(Rules.place_intention(Rules.new_scenario(app.scene_index),
		"mara", "patience", 0)["state"])
	expect(loud == Rules.upset_count(direct), "the app run matches the rules run")
	expect(app.board.ring_count() > 0, "with motion on, snaps draw rings")


func _check_text_scale(app: Control) -> void:
	app.apply_text_scale(1.0)
	expect(app.theme.default_font_size == 22, "body text is 22 px at 100%")
	app.apply_text_scale(1.5)
	expect(app.theme.default_font_size == 33, "body text is 33 px at 150%")
	expect(app.theme.get_font_size("font_size", "Title") == 48, "title text scales with the theme")
	app.apply_text_scale(1.0)


func _check_scene_list(app: Control) -> void:
	app._open_scenes()
	expect(app.scene_list.get_child_count() == Scenes.COUNT, "the scene list shows every scene")
	var locked: int = 0
	for child in app.scene_list.get_children():
		if (child as Button).disabled:
			locked += 1
	expect(locked == Scenes.COUNT - 1, "all scenes except the first start locked")
	app._close("scenes")


func _check_full_run_and_hint(app: Control) -> void:
	app.progress["fails"][0] = 0
	for attempt in range(3):
		app._choose_scene(0)
		for _i in range(Rules.LOOP_TICKS):
			app._on_step()
		expect(bool(app.state["finished"]), "stepping through the loop finishes it")
		expect(app.result_label.text.begins_with("End of the loop"), "the end shows the upset count")
		expect(app.chain_list.get_child_count() >= 1, "the end shows the list of what caused what")
		expect(int(app.progress["fails"][0]) == attempt + 1, "each unsolved finished run counts as a fail")
		if attempt < 2:
			expect(app.hint_label.text == "", "no hint before three unsolved runs (after %d)" % (attempt + 1))
		else:
			expect(app.hint_label.text.ends_with("Who started it?"), "the first hint appears after three unsolved runs")
	app._choose_scene(0)
	var solution: Dictionary = Scenes.scene(0)["solution"]
	app._select_kind(str(solution["kind"]))
	app._select_villager(str(solution["villager"]))
	app._on_moment(float(solution["tick"]))
	app._on_place()
	for _i in range(Rules.LOOP_TICKS):
		app._on_step()
	expect(bool(app.progress["solved"][0]), "a solved scene is remembered")
	expect(app.hint_label.text == "", "a solved scene shows no hint")
	expect(Progress.is_unlocked(app.progress, 1), "solving a scene unlocks the next one")
	expect(app.next_button.visible, "a solved scene shows a one-tap Next scene button")
	app._on_next_scene()
	expect(app.scene_index == 1, "Next scene opens the scene the solve unlocked")
	expect(not app.next_button.visible, "Next scene is hidden on an unfinished run")
	app._choose_scene(0)
	expect(app.next_button.visible == false, "Next scene stays hidden when the scene is solved but a fresh run starts")


func _check_capture_state(app: Control) -> void:
	app.capture_play_state()
	expect(int(app.state["tick"]) == 10 and app.placed, "capture places the known solution and plays 10 ticks")
	expect(not (app.overlays["intro"]["root"] as Control).visible and not (app.overlays["menu"]["root"] as Control).visible,
		"capture dismisses overlays")
	expect(app.chain_list.get_child_count() >= 1, "capture shows the list of what caused what")


## Play-state controls (after capture) at phone and landscape sizes: each button is at
## least 48 px tall, no two buttons overlap, none leaves the screen sideways. At 100% the
## How-to text fits its dialog without an inner scroll.
func _check_layouts() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	for size in [Vector2i(320, 568), Vector2i(568, 320), Vector2i(414, 896), Vector2i(896, 414)]:
		for scale in [1.0, 1.5]:
			var vp := SubViewport.new()
			vp.size = size
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var app: Control = packed.instantiate()
			vp.add_child(app)
			for _i in range(3):
				await process_frame
			app.apply_text_scale(scale)
			app.capture_play_state()
			for _i in range(4):
				await process_frame
			var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
			var buttons: Array = []
			_visible_buttons(app, buttons)
			expect(buttons.size() >= 6, "%s: the play controls are on screen" % tag)
			for b in buttons:
				var r: Rect2 = (b as Control).get_global_rect()
				expect(r.position.x >= -0.5 and r.end.x <= size.x + 0.5, "%s: '%s' fits sideways" % [tag, b.text])
				if scale == 1.0:
					expect(r.size.y >= 47.5, "%s: '%s' is at least 48 px tall" % [tag, b.text])
			for i in range(buttons.size()):
				for j in range(i + 1, buttons.size()):
					var a: Rect2 = (buttons[i] as Control).get_global_rect().grow(-1.0)
					var c: Rect2 = (buttons[j] as Control).get_global_rect().grow(-1.0)
					expect(a.intersection(c).get_area() <= 0.0, "%s: '%s' and '%s' do not overlap" % [tag,
						buttons[i].text, buttons[j].text])
			if scale == 1.0:
				app._open("intro")
				var scroll: ScrollContainer = app.overlays["intro"]["scroll"]
				for page in range(Copy.HOW_TO_PAGES.size()):
					app.show_intro_page(page)
					for _i in range(3):
						await process_frame
					var body: Control = app.overlays["intro"]["body"]
					expect(body.get_combined_minimum_size().y <= scroll.size.y + 1.0,
						"%s: How-to page %d fits without scrolling (%.0f of %.0f px)" % [tag, page + 1,
						body.get_combined_minimum_size().y, scroll.size.y])
			vp.queue_free()
			await process_frame


func _visible_buttons(node: Node, out: Array) -> void:
	if node is BaseButton and (node as Control).is_visible_in_tree() and (node as BaseButton).text != "":
		out.append(node)
	for child in node.get_children():
		_visible_buttons(child, out)

