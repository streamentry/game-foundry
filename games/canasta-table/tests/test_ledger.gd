extends SceneTree
## The table ledger: hands, canastas and the best hand are counted once per finished hand,
## saved with the game, read back from old or malformed saves as valid numbers, and the
## best hand never goes down. Played through the real scene with instant computer turns.
const R = preload("res://scripts/rules.gd")
const SAVE_FILE := "user://canasta_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ledger watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE_FILE, SAVE_FILE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


## Writes a save in the shape the game reads. stats_value is put under "stats" unless with_stats is false.
func _write_save(stats_value: Variant, with_stats: bool = true) -> void:
	var state := {"hand_no": 2, "scores": [0, 0], "coach": 9, "games_played": 0, "games_won": 0}
	if with_stats:
		state["stats"] = stats_value
	var f := FileAccess.open(SAVE_FILE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.close()


func _read_stats_from_disk() -> Dictionary:
	var f := FileAccess.open(SAVE_FILE, FileAccess.READ)
	var v: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	return v["state"]["stats"]


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Plays moves until the hand is over (or a guard trips). Returns true when it ended.
func _play_to_end(scene: Node) -> bool:
	var guard := 0
	while scene.st["phase"] != "over" and guard < 2000:
		guard += 1
		scene.qa_play_moves(1)
	return scene.st["phase"] == "over"


func _find_label(node: Node, prefix: String) -> Label:
	if node is Label and (node as Label).text.begins_with(prefix):
		return node
	for c in node.get_children():
		var found := _find_label(c, prefix)
		if found != null:
			return found
	return null


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	await _counts_once_per_hand()
	await _survives_restart()
	await _old_save_loads_zero()
	await _malformed_clamps()
	await _best_never_drops()
	_clean()
	print("test_ledger: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Three hands in a row: each finished hand adds exactly one, the canasta and best-hand
## counters follow the table, and a second _end_hand call for the same hand adds nothing.
func _counts_once_per_hand() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(1)
	var hands := 0
	var canastas := 0
	var best := 0
	var guard := 0
	while hands < 3 and guard < 12:
		guard += 1
		if not _play_to_end(scene):
			break
		hands += 1
		var pts: int = int(scene.st["result"]["points"][0])
		canastas += R.canasta_count(scene.st, 0)
		best = maxi(best, pts)
		expect(int(scene.stats["hands"]) == hands, "hand %d is counted once (ledger %s)" % [hands, scene.stats])
		expect(int(scene.stats["canastas"]) == canastas, "canastas follow the table after hand %d" % hands)
		expect(int(scene.stats["best_hand"]) == best, "best hand follows the points after hand %d" % hands)
		if hands == 1:
			var before: Dictionary = scene.stats.duplicate()
			scene._end_hand()  # a second end for the same hand must not count again
			expect(scene.stats == before, "ending the same hand again does not count it twice")
		scene.sheets.close_sheets()
		scene.next_hand()
	scene.sheets.close_sheets()
	expect(hands == 3, "three hands were played to the end (%d)" % hands)
	scene.persist()
	scene.queue_free()
	await _settle(2)


## The ledger survives a restart, shows in the menu, and a finished hand resumed from the
## save is not counted again. New game keeps the ledger.
func _survives_restart() -> void:
	var before := _read_stats_from_disk()
	expect(int(before["hands"]) == 3, "three hands are on disk before the restart (%s)" % before)
	var again := _fresh()
	await _settle(6)
	var same := true
	for k in ["hands", "canastas", "best_hand"]:
		same = same and int(again.stats[k]) == int(before[k])  # JSON reads numbers as floats
	expect(same, "the ledger reloads after a restart (%s)" % again.stats)
	again.sheets.open_menu()
	await _settle(2)
	var want := "Hands played 3 · Canastas %d · Best hand %d" % [before["canastas"], before["best_hand"]]
	var label := _find_label(again.sheet_layer, "Hands played")
	expect(label != null and label.text == want, "the menu shows the ledger line: %s" % want)
	again.sheets.close_sheets()
	expect(_play_to_end(again), "the restored game can be played to the end of a hand")
	expect(int(again.stats["hands"]) == int(before["hands"]) + 1, "the next finished hand adds one")
	var kept: Dictionary = again.stats.duplicate()
	again.new_game()
	await _settle(2)
	expect(again.stats == kept, "New game resets nothing in the ledger")
	again.persist()
	again.queue_free()
	await _settle(2)


## A save from before the ledger existed loads as zeros, shows no ledger line and plays normally.
func _old_save_loads_zero() -> void:
	_clean()
	_write_save(null, false)
	var scene := _fresh()
	await _settle(5)
	expect(scene.stats == {"hands": 0, "canastas": 0, "best_hand": 0}, "an old save without stats loads zeros")
	expect(R.valid(scene.st), "an old save still deals a valid hand")
	scene.sheets.open_menu()
	await _settle(2)
	expect(_find_label(scene.sheet_layer, "Hands played") == null, "no ledger line before any hand is finished")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)


## Wrong types, negatives, huge numbers and floats all become valid integers.
func _malformed_clamps() -> void:
	var cases := [
		["a string", "x", {"hands": 0, "canastas": 0, "best_hand": 0}],
		["negatives", {"hands": -5, "canastas": -1, "best_hand": -9}, {"hands": 0, "canastas": 0, "best_hand": 0}],
		["huge", {"hands": 1e300, "canastas": 99999999, "best_hand": 1.0e30}, {"hands": 9999999, "canastas": 9999999, "best_hand": 9999999}],
		["floats", {"hands": 3.7, "canastas": 2.0, "best_hand": 12.9}, {"hands": 3, "canastas": 2, "best_hand": 12}],
		["wrong types", {"hands": "4", "canastas": null, "best_hand": [1]}, {"hands": 0, "canastas": 0, "best_hand": 0}],
	]
	for case in cases:
		_clean()
		_write_save(case[1])
		var scene := _fresh()
		await _settle(5)
		var got: Dictionary = scene.stats
		expect(got == case[2], "%s clamps to %s (got %s)" % [case[0], case[2], got])
		expect(R.valid(scene.st), "%s still deals a valid hand" % case[0])
		scene.queue_free()
		await _settle(2)


## A hand that scores less than the best so far leaves the best hand where it was.
func _best_never_drops() -> void:
	_clean()
	_write_save({"hands": 1, "canastas": 0, "best_hand": 9000000})
	var scene := _fresh()
	await _settle(5)
	expect(scene.stats["best_hand"] == 9000000, "the saved best hand loads")
	expect(_play_to_end(scene), "a hand can be played to the end")
	expect(int(scene.stats["best_hand"]) == 9000000, "the best hand never decreases (%s)" % scene.stats)
	expect(int(scene.stats["hands"]) == 2, "the hand adds to the saved count")
	scene.queue_free()
	await _settle(2)
