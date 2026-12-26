extends SceneTree
## The play page fits short windows (idea 2): at 375x600, 375x667 and 414x896, in each language
## and on 7x7 and 5x5 boards, the play, gift, hint and look-back states need no scrolling; every
## visible button and hedge target is on screen and at least 44 pt; and the board stays put when
## the status line changes between one and two lines. With Larger text on, the page can still be
## scrolled to its end. The languages are split between test_fit.gd and test_fit_b.gd.
const I18n = preload("res://scripts/i18n.gd")
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896)]
const BOARDS := [7, 5]
const STATES := ["play", "gift", "hint", "look_back"]
const MIN_PT := 43.5
const EDGE := 0.5
## The languages are split between two test files that run at the same time.
const PARTS := 2
var part := 0
var checks := 0
var failures := 0
var reported := {}
var lost := {}  # board size -> a finished game with a costly hedge


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Puts the game in a state on a board of n; false when that state cannot be reached.
func _enter(s: Node, state: String, n: int) -> bool:
	s.data["n"] = n
	s.data["two"] = false
	s.data["level"] = "steady"
	s.show_lanes = false
	match state:
		"play":
			QaStage.reset(s, 4)
			QaStage.play_moves(s, 15)
		"hint":
			QaStage.reset(s, 4)
			QaStage.play_moves(s, 9)
			s.hint()
		"gift":
			s.data["level"] = "sharp"
			for k in 40:
				QaStage.reset(s, 2 + k)
				QaStage.until(s, func() -> bool: return not s.gift.is_empty())
				if not s.gift.is_empty():
					break
			if s.gift.is_empty():
				return false
		"look_back":
			# At the costly hedge: the longest line the walk row shows.
			if not lost.has(n):  # played once for each board size, then shown again
				s.data["level"] = "sharp"
				QaStage.lose_carelessly(s)
				lost[n] = s.st.duplicate(true)
			s.sheets.close_sheets()
			s._forget_walk()
			s.field.rebuild(n)
			s.st = lost[n].duplicate(true)
			if s.costly_hedge().is_empty():
				return false
			s.walk_ui.look_back()
	s.render()
	return true


## Checks the layout of the open state and returns the board's rectangle on screen.
func _layout(s: Node, where: String) -> Rect2:
	var view: Vector2 = s.get_viewport().get_visible_rect().size
	var need: float = s.page.get_combined_minimum_size().y + s.margin.get_theme_constant("margin_top") + s.margin.get_theme_constant("margin_bottom")
	expect(need <= s.scroll.size.y + EDGE, "%s: the page needs no scrolling (%d of %d)" % [where, int(need), int(s.scroll.size.y)])
	for node in s.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree() or b.disabled or s.sheet_layer.is_ancestor_of(b):
			continue
		var r := b.get_global_rect()
		var inside := r.position.x >= -EDGE and r.position.y >= -EDGE and r.end.x <= view.x + EDGE and r.end.y <= view.y + EDGE
		expect(inside, "%s: %s is on screen (%s)" % [where, b.name, str(r)])
		expect(b.size.x >= MIN_PT and b.size.y >= MIN_PT, "%s: %s is at least 44 pt (%dx%d)" % [where, b.name, int(b.size.x), int(b.size.y)])
	return s.field.get_global_rect()


## CI runs the test files one after another in one user folder: leave no game for the next one.
func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	Display.clear_saved()
	_wipe()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	for i_lang in I18n.LANGS.size():
		if i_lang % PARTS != part:
			continue
		var loc: String = I18n.LANGS[i_lang][0]
		scene.sheets._set_language(loc)
		scene.sheets.close_sheets()
		await _settle(3)
		for size in SIZES:
			root.size = size
			await _settle(4)
			for n in BOARDS:
				var turn := Rect2()
				for state in STATES:
					var where := "%s %dx%d board %d %s" % [loc, size.x, size.y, n, state]
					if not _enter(scene, state, n):
						expect(false, "%s: the state can be reached" % where)
						continue
					scene.sheets.close_sheets()
					await _settle(3)
					var board := _layout(scene, where)
					if state == "play":
						turn = board
					expect(board.is_equal_approx(turn), "%s: the board does not move (%s, play %s)" % [where, str(board), str(turn)])
		await _large_text(scene, loc)
	Display.set_large_text(false)
	Display.apply(scene)
	scene.sheets._set_language("en")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	_wipe()
	print("fit checks=%d failures=%d part %d of %d" % [checks, failures, part + 1, PARTS])
	quit(1 if failures > 0 else 0)


## Larger text may scroll, but the scroll range must reach the end of the page.
func _large_text(scene: Node, loc: String) -> void:
	Display.set_large_text(true)
	Display.apply(scene)
	root.size = SIZES[0]
	await _settle(4)
	for state in ["play", "look_back"]:
		if not _enter(scene, state, 7):
			continue
		scene.sheets.close_sheets()
		await _settle(3)
		var need: float = scene.page.get_combined_minimum_size().y + scene.margin.get_theme_constant("margin_top") + scene.margin.get_theme_constant("margin_bottom")
		var reach: float = scene.scroll.get_v_scroll_bar().max_value + scene.scroll.size.y
		expect(reach + EDGE >= need, "%s large text %s: the whole page can be scrolled to (%d of %d)" % [loc, state, int(reach), int(need)])
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = SIZES[1]
	await _settle(3)
