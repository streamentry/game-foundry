extends SceneTree
## Weather warnings: at_risk_cells must match the real Heatwave wilt and Monsoon
## crush outcome, warning_season must follow the forecast, and the banner and tile
## marks must appear on the scene.
const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")
const MainScript = preload("res://scripts/main.gd")
const Progress = preload("res://scripts/progress.gd")
const B = preload("res://tests/board_text.gd")
const SAMPLES: int = 500
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(60.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Risk test watchdog: scene did not finish; inspect preceding runtime error")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp", Progress.BAD_SUFFIX]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	_test_at_risk_matches_outcomes()
	_test_warning_season()
	await _test_scene()
	_cleanup()
	print("Risk: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


## Indices whose content differs between before and after. Both arrays have 16 cells.
func _changed(before: Array, after: Array) -> Array:
	var out: Array = []
	for i in range(before.size()):
		if before[i] != after[i]:
			out.append(i)
	return out


## Plays up to `target` random legal moves from a seeded new game.
func _sample_state(seed_value: int, target: int, rng: RandomNumberGenerator) -> Dictionary:
	var state: Dictionary = Rules.new_game(seed_value)
	var attempts: int = 0
	while int(state["moves"]) < target and not bool(state["over"]) and attempts < 2000:
		attempts += 1
		var result: Dictionary = Rules.apply_move(state, Rules.SWIPE_DIRECTIONS[rng.randi_range(0, 3)])
		if bool(result["changed"]):
			state = result["state"]
	return state


func _test_at_risk_matches_outcomes() -> void:
	var heat_mismatch: int = 0
	var mud_mismatch: int = 0
	var static_mismatch: int = 0
	var mutated: int = 0
	var heat_warned: int = 0
	var mud_warned: int = 0
	for i in range(SAMPLES):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = i + 1
		var state: Dictionary = _sample_state(i * 7919 + 17, i % 81, rng)
		var grid: Array = state["grid"]
		var snapshot: String = JSON.stringify(grid)

		var heat_expected: Array = _changed(grid, Rules.wilt_top_row(grid)["grid"])
		var heat_actual: Array = Rules.at_risk_cells(grid, Climate.HEATWAVE)
		if heat_actual != heat_expected:
			heat_mismatch += 1
		if not heat_actual.is_empty():
			heat_warned += 1

		var mud_expected: Array = _changed(grid, Rules.crush_seeds(grid)["grid"])
		var mud_actual: Array = Rules.at_risk_cells(grid, Climate.MONSOON)
		if mud_actual != mud_expected:
			mud_mismatch += 1
		if not mud_actual.is_empty():
			mud_warned += 1

		for calm in [Climate.TEMPERATE, Climate.SOLAR]:
			if not Rules.at_risk_cells(grid, calm).is_empty():
				static_mismatch += 1
		if JSON.stringify(grid) != snapshot:
			mutated += 1
	expect(heat_mismatch == 0, "Heatwave at-risk cells match wilt_top_row on all %d samples (%d differ)" % [SAMPLES, heat_mismatch])
	expect(mud_mismatch == 0, "Monsoon at-risk cells match crush_seeds on all %d samples (%d differ)" % [SAMPLES, mud_mismatch])
	expect(static_mismatch == 0, "Temperate and Solar never flag cells")
	expect(mutated == 0, "at_risk_cells does not mutate the grid")
	expect(heat_warned > 0, "samples include boards with Heatwave warnings (%d)" % heat_warned)
	expect(mud_warned > 0, "samples include boards with Monsoon warnings (%d)" % mud_warned)
	var heat_grid: Array = B.grid(["1 1 2 7", "w . . .", ". . . .", ". . . ."])
	expect(Rules.at_risk_cells(heat_grid, Climate.HEATWAVE) == [1, 2],
		"Heatwave skips the Seed touching Water and the tier 7 plant, and flags the other top-row plants")
	var mud_grid: Array = B.grid([". . . .", "3 . . .", "1 . . .", "1 . 3 ."])
	expect(Rules.at_risk_cells(mud_grid, Climate.MONSOON) == [8], "Monsoon flags only the Seed under a tier 3 plant")


## Expected banner season for a move count, from the spec table.
func _test_warning_season() -> void:
	var bad: Array = []
	for m in range(0, 12):
		if MainScript.warning_season(m) != "":
			bad.append(m)
	for m in range(12, 30):
		if MainScript.warning_season(m) != Climate.HEATWAVE:
			bad.append(m)
	for m in range(30, 45):
		if MainScript.warning_season(m) != Climate.MONSOON:
			bad.append(m)
	for m in range(45, 72):
		if MainScript.warning_season(m) != "":
			bad.append(m)
	if MainScript.warning_season(72) != Climate.HEATWAVE:
		bad.append(72)
	expect(bad.is_empty(), "warning_season follows the forecast table (bad moves: %s)" % str(bad))


func _test_scene() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "scene loads for the risk check")
	if packed == null:
		return
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame

	var seed_top: Array = B.grid(["1 . . .", ". . . .", ". . . .", ". . . ."])
	app.game = B.state_with(seed_top, 15)
	app._refresh([])
	expect(app.tiles[0].risk == "heat", "a top-row Seed in Heatwave is flagged heat")
	expect(app.tiles[1].risk == "" and app.tiles[4].risk == "", "unflagged cells carry no risk")
	expect(app.risk_label.visible and str(app.risk_label.text).contains("at risk of wilting"),
		"the banner names the Heatwave risk in words")
	expect(str(app.risk_label.text) == "1 plant at risk of wilting: touch Water or move it down.",
		"the Heatwave banner uses singular wording for one plant")
	expect(not app.rule_label.visible, "the warning takes the rule line's place, so the banner keeps its height")

	app.game = B.state_with(seed_top, 0)
	app._refresh([])
	expect(app.tiles[0].risk == "", "no risk marks in Temperate")
	expect(not app.risk_label.visible and app.risk_label.text == "", "the risk line is hidden in Temperate")
	expect(app.rule_label.visible, "the season rule shows again when nothing is at risk")

	var under_tall: Array = B.grid(["3 . . .", "1 . . .", ". . . .", ". . . ."])
	app.game = B.state_with(under_tall, 30)
	app._refresh([])
	expect(app.tiles[4].risk == "mud", "a Seed under a tier 3 plant is flagged mud in Monsoon")
	expect(str(app.tiles[4].note) == MainScript.MUD_NOTE, "the flagged Seed gets the Down swipe screen-reader note")
	expect(str(app.risk_label.text) == "1 Seed under tall plants: a Down swipe crushes it.",
		"the Monsoon banner names the crush risk")
	app.queue_free()
	await process_frame
