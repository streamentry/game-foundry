extends SceneTree
## Job rewards: the pure highest-tier rule, the saved best job, and the brass
## ribbon on a new best job. Undo and restart never celebrate, reduce motion
## hides the ribbon but still records the job, and the ribbon never blocks a swipe.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
## Seeds tried in order when a run ends before a job is reached.
const SEEDS: Array = [20261202, 7, 99, 1234, 555, 8080]
const TARGET_TIER: int = 3
const MOVE_BOUND: int = 400
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.delete_saved()
	call_deferred("_run")


func _run() -> void:
	_rules_checks()
	_progress_checks()
	await _scene_checks()
	Progress.delete_saved()
	finish()


func _rules_checks() -> void:
	var empty: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	expect(Rules.max_tier(empty) == 0, "an empty board has no job tier")
	var hand: Array = [0, 3, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1, 20, 0, 0, 0]
	var before: Array = hand.duplicate()
	expect(Rules.max_tier(hand) == 3, "the highest tier on a hand board is 3")
	expect(hand == before, "max_tier leaves the board unchanged")
	var specials: Array = [20, 21, 22, 23, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	expect(Rules.max_tier(specials) == 0, "special tiles alone are not a job")
	var top_board: Array = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8]
	expect(Rules.max_tier(top_board) == Rules.MAX_TIER, "a Big Score is the top tier")


func _progress_checks() -> void:
	expect(int(Progress.fresh(3)["best_tier"]) == 0, "a fresh run has best tier 0")
	var game: Dictionary = Rules.new_game(7, {})
	var board_top: int = Rules.max_tier(game["cells"])
	expect(board_top >= 1, "a new run shows a crime tile")

	var legacy: Dictionary = {"version": 1, "best": 0, "reduce_motion": false, "game": game}
	expect(int(Progress.parse(legacy)["best_tier"]) == board_top, "a save without the key defaults to the board's highest tier")
	expect(Progress.save(legacy), "an old save without best tier writes")
	expect(int(Progress.load_saved(7)["best_tier"]) == board_top, "an old save reloads with the board's highest tier")

	var kept: Dictionary = {"version": 1, "best": 0, "best_tier": 4, "reduce_motion": false, "game": game}
	expect(Progress.save(kept), "a save with best tier 4 writes")
	expect(int(Progress.load_saved(7)["best_tier"]) == 4, "best tier 4 survives a reload")

	for bad in [9, -1, 2.5, "x"]:
		var invalid: Dictionary = kept.duplicate()
		invalid["best_tier"] = bad
		expect(Progress.parse(invalid).is_empty(), "best tier %s is rejected" % str(bad))
	for good in [0, 8]:
		var edge: Dictionary = kept.duplicate()
		edge["best_tier"] = good
		expect(not Progress.parse(edge).is_empty(), "best tier %d is accepted" % good)
	Progress.delete_saved()


func _scene_checks() -> void:
	Progress.delete_saved()
	var app: Control = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame

	# A new best job on a move shows the ribbon and raises the saved best.
	app.data["best_tier"] = 2
	app.data["coach_step"] = Progress.COACH_DONE
	app._toggle_motion(false)
	app._refresh(false)
	var shows_before: int = int(app.board.ribbon_shows)
	expect(_play_to_tier(app, TARGET_TIER), "changing moves reach a tier %d job within %d moves" % [TARGET_TIER, MOVE_BOUND])
	expect(int(app.board.ribbon_shows) > shows_before, "a new best job shows the ribbon")
	expect(app.board.ribbon_visible(), "the ribbon is visible straight after the job")
	expect(int(app.data["best_tier"]) >= TARGET_TIER, "the saved best job is raised to the job")
	var status: Label = app.status_label
	expect(status.text.contains("New job: "), "the status line carries the new job once the coach is done, got \"%s\"" % status.text)
	var over: Label = app.over_label
	app._refresh(false)
	expect(over.text.contains("Biggest job on the board: "), "the run card names the biggest job on the board")
	expect(over.text.contains("Best job ever: %s." % Catalog.name_of(int(app.data["best_tier"]))), "the run card names the best job ever")

	# Undo and restart never celebrate and never lower the saved best.
	var shows_now: int = int(app.board.ribbon_shows)
	var best_now: int = int(app.data["best_tier"])
	app.undo_last()
	expect(int(app.board.ribbon_shows) == shows_now, "undo never shows the ribbon")
	expect(int(app.data["best_tier"]) == best_now, "undo never lowers the saved best job")
	app.restart_run()
	expect(int(app.board.ribbon_shows) == shows_now, "restart never shows the ribbon")

	# The ribbon and its label never take mouse or touch input.
	var ribbon: PanelContainer = app.board.ribbon
	var label: Label = app.board.ribbon_label
	expect(ribbon != null and label != null, "the ribbon and its label exist after a celebration")
	expect(ribbon.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the ribbon ignores the mouse")
	expect(label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "the ribbon label ignores the mouse")
	expect(ribbon.get_parent().mouse_filter == Control.MOUSE_FILTER_IGNORE, "the ribbon overlay ignores the mouse")
	expect(label.get_theme_font_size("font_size") >= Catalog.BASE_PX, "the ribbon text is at least 16 px")
	expect(label.get_theme_color("font_color") == Catalog.TILE_INK, "the ribbon text uses the tile ink")
	var shape: StyleBoxFlat = ribbon.get_theme_stylebox("panel") as StyleBoxFlat
	expect(shape.bg_color == Catalog.BRASS, "the ribbon is brass")
	var ratio: float = _contrast(Catalog.TILE_INK, Catalog.BRASS)
	expect(ratio >= 7.0, "ribbon text contrast is at least 7:1 (%.2f)" % ratio)

	# After the tween the ribbon is hidden and sits at exactly transparent.
	await create_timer(1.6).timeout
	expect(not app.board.ribbon_visible(), "the ribbon hides after its tween")
	expect(ribbon.modulate.a == 0.0, "the ribbon ends at exactly zero alpha")

	# Reduce motion: no ribbon, but the best job is still recorded.
	app._toggle_motion(true)
	app.data["best_tier"] = 0
	app._refresh(false)
	var quiet_before: int = int(app.board.ribbon_shows)
	expect(_play_to_tier(app, TARGET_TIER), "reduce motion: changing moves still reach a tier %d job" % TARGET_TIER)
	expect(int(app.board.ribbon_shows) == quiet_before, "reduce motion: a new best job shows no ribbon")
	expect(not app.board.ribbon_visible(), "reduce motion: the ribbon stays hidden")
	expect(int(app.data["best_tier"]) >= TARGET_TIER, "reduce motion: the saved best job still updates")

	app.queue_free()
	await process_frame
	Progress.delete_saved()


## Plays changing moves through the normal move path until the board holds a job
## of target tier or higher. Starts the next seeded run when one ends early.
func _play_to_tier(app: Control, target: int) -> bool:
	var made: int = 0
	for seed_value in SEEDS:
		app.game = Rules.new_game(seed_value, {})
		app._refresh(false)
		while made < MOVE_BOUND and not bool(app.game["over"]):
			var dir: String = _changing_direction(app.game)
			if dir == "":
				break
			app.apply_direction(dir)
			made += 1
			if Rules.max_tier(app.game["cells"]) >= target:
				return true
	return false


func _changing_direction(state: Dictionary) -> String:
	for dir in Rules.DIRS:
		if bool(Rules.slide_board(state["cells"], str(dir))["changed"]):
			return str(dir)
	return ""


## WCAG contrast ratio between two colours.
func _contrast(a: Color, b: Color) -> float:
	var la: float = _luminance(a)
	var lb: float = _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _luminance(c: Color) -> float:
	return 0.2126 * _linear(c.r) + 0.7152 * _linear(c.g) + 0.0722 * _linear(c.b)


func _linear(v: float) -> float:
	return v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4)


func finish() -> void:
	print("Reward: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
