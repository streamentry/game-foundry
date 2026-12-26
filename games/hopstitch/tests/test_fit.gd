extends SceneTree
## The play page fits short windows (idea 2): at 375x600, 375x667 and 414x896, in each language
## and in the your turn, aimed hop, hint, six-sided and look-back states, the page needs no scrolling; every
## visible button is on screen and at least 44 pt; the star is as big as its width and the page
## allow (at least 24 pt at 375x600, 27 at 375x667, 31 at 414x896 on screen); the tape sits right
## under the star; and the star does not move when the status line changes. With Larger text on,
## the page can still be scrolled to its end. The languages are split between test_fit.gd and
## test_fit_b.gd.
const I18n = preload("res://scripts/i18n.gd")
const Save = preload("res://scripts/save.gd")
const QaStage = preload("res://scripts/qa_stage.gd")
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896)]
const MIN_GAP := {600: 24.0, 667: 27.0, 896: 31.0}  # on screen, by window height
const STATES := ["play", "aim", "hint", "six", "look_back"]
const MIN_PT := 43.5
const EDGE := 0.5
const PARTS := 2  # the languages are split between two test files that run at the same time
var part := 0
var checks := 0
var failures := 0
var reported := {}
var aimed := {}  # the aimed-hop game, staged once and put back for each window
var lost := {}  # a finished game with a missed hop, staged once
var at_size := {}  # the star's rectangle in the your-turn state, per window


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Puts the game in a state; false when that state cannot be reached.
func _enter(s: Node, state: String) -> bool:
	s.walk_ui.forget()
	match state:
		"play":
			s.qa_reset(4, 4)
			s.qa_play_moves(9)
		"hint":
			s.qa_reset(4, 4)
			s.qa_play_moves(9)
			s.hint()
		"six":
			s.qa_reset(9, 6)
			s.qa_play_moves(9)
		"aim":
			if aimed.is_empty():
				s.qa_mode("aim")
				aimed = {"st": s.st.duplicate(true), "picked": s.picked, "reach": s.reach.duplicate(true), "aim": s.aim}
			s.st = aimed["st"].duplicate(true)
			s.picked = aimed["picked"]
			s.reach = aimed["reach"].duplicate(true)
			s.aim = aimed["aim"]
			if s.aim < 0:
				return false
		"look_back":  # at the missed hop: the longest line the status shows
			if lost.is_empty():
				QaStage.lose_carelessly(s)
				lost = s.st.duplicate(true)
			s.st = lost.duplicate(true)
			s.data["lead"] = 0
			s.data["n"] = lost["n"]
			s.star.rebuild_tags()
			s.walk_ui.begin()
			if s.walk_ui.missed().is_empty():
				return false
	s.sheets.close_sheets()
	s.render()
	return true


## The hole spacing in screen points: the layout works in the design's points, the window may scale them.
func _screen_gap(s: Node) -> float:
	var view: Vector2 = s.get_viewport().get_visible_rect().size
	var scale := minf(float(root.size.x) / view.x, float(root.size.y) / view.y)
	return float(s.star.gap) * scale


## Checks the layout of the open state and returns the star's rectangle on screen.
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
	var tape_top: float = s.tape.get_global_rect().position.y
	expect(absf(tape_top - s.star.get_global_rect().end.y) < 0.5, "%s: the tape sits right under the star" % where)
	return s.star.get_global_rect()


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
			for state in STATES:
				var where := "%s %dx%d %s" % [loc, size.x, size.y, state]
				if not _enter(scene, state):
					expect(false, "%s: the state can be reached" % where)
					continue
				await _settle(3)
				var star := _layout(scene, where)
				if state == "play":
					at_size[size] = star
				expect(star.is_equal_approx(at_size.get(size, star)), "%s: the star does not move (%s, play %s)" % [where, str(star), str(at_size.get(size))])
				var gap := _screen_gap(scene)
				expect(gap >= MIN_GAP[size.y], "%s: holes are at least %d pt apart (%.1f)" % [where, MIN_GAP[size.y], gap])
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
	for state in ["play", "hint"]:
		if not _enter(scene, state):
			continue
		await _settle(3)
		var need: float = scene.page.get_combined_minimum_size().y + scene.margin.get_theme_constant("margin_top") + scene.margin.get_theme_constant("margin_bottom")
		var reach: float = scene.scroll.get_v_scroll_bar().max_value + scene.scroll.size.y
		expect(reach + EDGE >= need, "%s large text %s: the whole page can be scrolled to (%d of %d)" % [loc, state, int(reach), int(need)])
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = SIZES[1]
	await _settle(3)
