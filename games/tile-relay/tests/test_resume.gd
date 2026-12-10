extends SceneTree

const Rules = preload("res://scripts/rules.gd")
const SAVE = "user://tile_relay_v1.cfg"
var checks := 0
var failures := 0

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func write_save(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for key in values:
		cfg.set_value("state", key, values[key])
	cfg.save(SAVE)

func spawn() -> Node:
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	return scene

func discard(scene: Node) -> void:
	scene.queue_free()
	await process_frame

func test_valid_resume() -> void:
	var boards := Rules.load_boards()
	var tiles: Array = boards[0]["tiles"]
	var fresh := Rules.padded(tiles)
	check(Rules.valid_resume(tiles, fresh), "fresh padded board is valid")
	var pair: Array = boards[0]["solution"][0]
	var moved := fresh.duplicate()
	moved[int(pair[0])] = 0
	moved[int(pair[1])] = 0
	check(Rules.valid_resume(tiles, moved), "board after a legal pair removal is valid")
	check(not Rules.valid_resume(tiles, fresh.slice(0, 35)), "wrong length rejected")
	var text := fresh.duplicate()
	text[7] = "1"
	check(not Rules.valid_resume(tiles, text), "string value rejected")
	var ring := fresh.duplicate()
	ring[0] = 1
	check(not Rules.valid_resume(tiles, ring), "outer ring tile rejected")
	var wrong := fresh.duplicate()
	wrong[7] = int(fresh[7]) % 4 + 1
	check(not Rules.valid_resume(tiles, wrong), "value differing from board rejected")
	var empty: Array = []
	empty.resize(36)
	empty.fill(0)
	check(not Rules.valid_resume(tiles, empty), "all-zero grid rejected")
	var odd := fresh.duplicate()
	odd[7] = 0
	check(not Rules.valid_resume(tiles, odd), "odd number of tiles rejected")

func test_round_trip() -> void:
	clear_save()
	var scene = await spawn()
	var pair: Array = scene.boards[scene.index]["solution"][0]
	scene.tap(int(pair[0]))
	scene.tap(int(pair[1]))
	var moved: Array = scene.grid.duplicate()
	await discard(scene)
	scene = await spawn()
	check(scene.grid == moved, "resumed grid matches the grid after the move")
	check(scene.history.size() == 1, "resumed history has one entry")
	check(scene.status.text.begins_with("Welcome back"), "welcome-back status shown")
	await discard(scene)
	clear_save()

func test_old_save() -> void:
	write_save({"version": 1, "practice": 3, "large": true, "completed": {"practice:0": true}})
	var scene = await spawn()
	check(scene.index == 3, "old save opens its practice board")
	check(scene.large == true, "old save keeps larger text")
	check(scene.completed.has("practice:0"), "old save keeps completed boards")
	check(scene.grid == Rules.padded(scene.boards[3]["tiles"]), "old save opens a fresh board")
	await discard(scene)
	clear_save()

func test_malformed_grid() -> void:
	write_save({"version": 1, "practice": 0, "large": false, "completed": {}, "board_mode": "practice", "board_index": 0, "grid": [1, 2, 3], "history": []})
	var scene = await spawn()
	check(scene.grid == Rules.padded(scene.boards[scene.practice_index]["tiles"]), "malformed grid falls back to a fresh board")
	await discard(scene)
	clear_save()

func test_bad_history() -> void:
	var boards := Rules.load_boards()
	var tiles: Array = boards[0]["tiles"]
	var moved := Rules.padded(tiles)
	var pair: Array = boards[0]["solution"][0]
	moved[int(pair[0])] = 0
	moved[int(pair[1])] = 0
	write_save({"version": 1, "practice": 0, "large": false, "completed": {}, "board_mode": "practice", "board_index": 0, "grid": moved, "history": [[1, 2, 3]]})
	var scene = await spawn()
	check(scene.grid == moved, "valid grid restored despite a bad history entry")
	check(scene.history.is_empty(), "invalid history dropped entirely")
	await discard(scene)
	clear_save()

func test_cleared_board() -> void:
	clear_save()
	var scene = await spawn()
	for move in scene.boards[scene.index]["solution"]:
		scene.tap(int(move[0]))
		scene.tap(int(move[1]))
	check(scene.grid.count(0) == 36, "board cleared through solution moves")
	await discard(scene)
	scene = await spawn()
	check(scene.grid.count(0) == 20, "cleared board is not resumed as an empty grid")
	check(scene.history.is_empty(), "cleared board history is not resumed")
	await discard(scene)
	clear_save()

func run() -> void:
	test_valid_resume()
	await test_round_trip()
	await test_old_save()
	await test_malformed_grid()
	await test_bad_history()
	await test_cleared_board()
	clear_save()
	print("resume checks=%d failed=%d" % [checks, failures])
	if failures == 0:
		print("PASS resume round trip, old save, malformed, cleared")
	quit(1 if failures > 0 else 0)
