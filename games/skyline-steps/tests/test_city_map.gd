extends SceneTree
## City map (journey boards): pure tile rules, then the real scene's map. Checks locked and
## open tiles, browsing that leaves the saved board alone, jumping to an unlocked board,
## skylines only on solved tiles, and the daily session disabling the map.
const CityMap = preload("res://scripts/city_map.gd")
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const SkylineThumb = preload("res://scripts/skyline_thumb.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _pure_checks() -> void:
	var none: Dictionary = {}
	expect(CityMap.tile_state(1, none, 0) == "open", "first board is open on a fresh journey")
	expect(CityMap.tile_state(1, none, 1) == "locked", "second board is locked on a fresh journey")
	var solved: Dictionary = {"0": true, "1": true}
	expect(CityMap.tile_state(3, solved, 0) == "solved", "a solved board reads solved")
	expect(CityMap.tile_state(3, solved, 2) == "open", "the frontier board reads open")
	expect(CityMap.tile_state(3, solved, 3) == "locked", "a board past the frontier is locked")
	expect(CityMap.tile_state(100, {"99": true}, 99) == "solved", "the final board reads solved once finished")
	expect(CityMap.tile_state(100, {}, 99) == "open", "the final board is open before it is finished")
	expect(CityMap.chapter_count(100) == 10, "100 boards make 10 chapters")
	expect(CityMap.chapter_count(0) == 1, "no boards still leaves one chapter")
	var first: Array = CityMap.tiles_for_chapter(0, 100)
	expect(first.size() == 10 and first[0] == 0 and first[9] == 9, "chapter 0 lists boards 0..9")
	var last: Array = CityMap.tiles_for_chapter(9, 100)
	expect(last.size() == 10 and last[0] == 90 and last[9] == 99, "chapter 9 lists boards 90..99")
	expect(CityMap.tiles_for_chapter(9, 95).size() == 5, "a short final chapter lists what exists")
	expect(CityMap.tiles_for_chapter(10, 100).is_empty(), "a chapter past the end is empty")
	expect(CityMap.tiles_for_chapter(-1, 100).is_empty(), "a negative chapter is empty")
	expect(CityMap.clamp_chapter(12, 100) == 9 and CityMap.clamp_chapter(-3, 100) == 0, "chapter clamps to the game")
	expect(CityMap.tile_label(11, "Solved") == "12\nSolved", "tile text shows the number and the state word")
	expect(CityMap.state_word("locked") == "Locked" and CityMap.state_word("open") == "Open", "state words")
	expect(CityMap.can_open(0, 1) and not CityMap.can_open(1, 1) and not CityMap.can_open(-1, 5), "only reached boards open")
	for i in range(Factory.COUNT):
		var bars: Array = SkylineThumb.bar_heights(Factory.reference_solution(i))
		var inside := bars.size() == 16
		for value in bars:
			inside = inside and int(value) >= 1 and int(value) <= 4
		expect(inside, "board %d skyline has 16 heights in 1..4" % i)
		expect(bars == Factory.reference_solution(i), "board %d skyline keeps its solved heights" % i)


func _tile_has_skyline(tile: Node) -> bool:
	for child in tile.get_children():
		if child.has_method("set_board"):
			return true
	return false


func _run() -> void:
	_pure_checks()
	Milestones.clear_all()
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	expect(scene.state["level"] == 0, "journey starts on board 1")

	scene._open_city_map()
	await process_frame
	expect(scene.city_overlay.visible, "city map opens")
	expect(scene.city_chapter == 0, "map starts on the chapter of the current board")
	var tiles: Array = scene.city_grid.get_children()
	expect(tiles.size() == 10, "a chapter shows ten tiles")
	expect(not tiles[0].disabled, "the open board is enabled")
	expect(tiles[1].disabled, "a locked board is disabled")
	expect(scene.city_prev.disabled, "previous chapter is disabled on the first chapter")
	expect(not scene.city_next.disabled, "next chapter is enabled while more chapters exist")
	var word_label: Label = null
	for child in tiles[1].get_children():
		if child is Label:
			word_label = child
	expect(word_label != null and word_label.text == "2\nLocked", "locked tile says Locked in words")
	expect(not _tile_has_skyline(tiles[0]) and not _tile_has_skyline(tiles[1]), "open and locked tiles show no skyline")

	scene._city_next_chapter()
	await process_frame
	expect(scene.city_chapter == 1, "browsing to the next chapter")
	expect(scene.state["level"] == 0, "browsing chapters never changes the saved board")
	expect(scene.city_grid.get_child_count() == 10 and scene.city_grid.get_child(0).disabled, "chapter 2 shows locked boards")
	scene._city_previous_chapter()
	await process_frame
	expect(scene.city_chapter == 0, "browsing back to chapter 1")
	scene._close_city_map()
	await process_frame
	expect(not scene.city_overlay.visible, "closing hides the map")
	expect(scene.state["level"] == 0, "opening and closing leaves the saved board unchanged")

	# Solve boards 1 and 2 and reach board 3: solved tiles get a skyline, the frontier stays plain.
	Milestones.record("0", Factory.COUNT)
	Milestones.record("1", Factory.COUNT)
	scene.state["unlocked"] = 3
	scene._open_city_map()
	await process_frame
	tiles = scene.city_grid.get_children()
	expect(_tile_has_skyline(tiles[0]) and _tile_has_skyline(tiles[1]), "solved tiles show a skyline")
	expect(not _tile_has_skyline(tiles[2]), "the open tile shows no skyline")
	expect(not _tile_has_skyline(tiles[3]) and tiles[3].disabled, "a locked tile shows no skyline")
	expect(not tiles[2].disabled and not tiles[1].disabled, "open and solved tiles are enabled")

	tiles[2].pressed.emit()
	await process_frame
	expect(scene.state["level"] == 2, "tapping an open board jumps the journey there")
	expect(not scene.city_overlay.visible, "a chosen board closes the map")
	expect(Progress.load_saved()["level"] == 2, "the chosen board is saved")
	scene._open_city_map()
	await process_frame
	expect(scene.city_grid.get_child(2).get_meta("current", false), "the current board is marked on reopen")
	scene._close_city_map()
	await process_frame

	scene._toggle_daily()
	await process_frame
	expect(scene.city_button.disabled, "the city map is disabled during today's board")
	scene._open_city_map()
	expect(not scene.city_overlay.visible, "the city map does not open during today's board")
	scene._toggle_daily()
	await process_frame
	expect(not scene.city_button.disabled, "the city map is enabled after returning to the journey")

	scene.queue_free()
	await process_frame
	Milestones.clear_all()
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	print("city map checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
