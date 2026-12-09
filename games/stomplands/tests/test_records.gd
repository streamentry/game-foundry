extends SceneTree
## Lifetime records: defaults, tamper-safe validation, monotonic updates, notes,
## summary text and file round trip. Prints "Records: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Records = preload("res://scripts/records.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func rec(top: int, hatched: int, wilds: int, finished: int) -> Dictionary:
	return {"top_tier": top, "hatched": hatched, "wilds_defeated": wilds, "games_finished": finished}


func empty_cells() -> Array:
	var cells: Array = []
	cells.resize(Codes.CELLS)
	cells.fill(Codes.EMPTY)
	return cells


## Two huts in the middle row: a live board that still has legal moves.
func live_cells() -> Array:
	return with_cell(with_cell(empty_cells(), 12, Codes.HUT), 13, Codes.HUT)


func with_cell(cells: Array, index: int, code: int) -> Array:
	var out: Array = cells.duplicate()
	out[index] = code
	return out


func player_giant() -> Dictionary:
	return {"r": 0, "c": 0, "power": 3, "wild": false}


func wild_giant() -> Dictionary:
	return {"r": 3, "c": 3, "power": 3, "wild": true}


func state(cells: Array, giants: Array, opts: Dictionary = {}) -> Dictionary:
	return Rules.custom(cells, giants, opts)


func cleanup_file() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Records.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_text(text: String) -> void:
	var file := FileAccess.open(Records.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	# Keep whatever the player already has on disk and put it back at the end.
	var had_backup: bool = FileAccess.file_exists(Records.FILE_PATH)
	var backup: PackedByteArray = FileAccess.get_file_as_bytes(Records.FILE_PATH) if had_backup else PackedByteArray()
	cleanup_file()
	_check_defaults()
	_check_validated()
	_check_update()
	_check_broken()
	_check_summary()
	_check_file()
	cleanup_file()
	if had_backup:
		var file := FileAccess.open(Records.FILE_PATH, FileAccess.WRITE)
		file.store_buffer(backup)
		file.close()
	print("Records: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_defaults() -> void:
	expect(Records.defaults() == rec(0, 0, 0, 0), "defaults are all zero")


func _check_validated() -> void:
	expect(Records.validated(rec(4, 2, 1, 5)) == rec(4, 2, 1, 5), "whole valid values are kept")
	expect(Records.validated("garbage") == Records.defaults(), "a non-dictionary falls back to defaults")
	expect(Records.validated({}) == Records.defaults(), "missing fields fall back to defaults")
	expect(Records.validated({"hatched": -1, "wilds_defeated": 2}) == rec(0, 0, 2, 0), "a negative field falls back alone")
	expect(Records.validated({"games_finished": 1.5, "hatched": 3}) == rec(0, 3, 0, 0), "a fractional field falls back alone")
	expect(Records.validated({"hatched": "3", "games_finished": 2}) == rec(0, 0, 0, 2), "a string field falls back alone")
	expect(Records.validated({"wilds_defeated": 2000000000}) == rec(0, 0, 0, 0), "a huge field falls back to defaults")
	expect(Records.validated({"hatched": 1000000000}) == rec(0, 1000000000, 0, 0), "the maximum allowed value is kept")
	expect(Records.validated({"top_tier": 9, "hatched": 1}) == rec(0, 1, 0, 0), "top_tier above the skyscraper falls back alone")
	expect(Records.validated({"top_tier": 2.0}) == rec(2, 0, 0, 0), "a whole float is read as an integer")
	expect(Records.validated({"top_tier": true}) == rec(0, 0, 0, 0), "a boolean is not a number")


func _check_update() -> void:
	var start: Dictionary = rec(0, 0, 0, 0)
	var no_giant: Dictionary = state(live_cells(), [])
	var hatched: Dictionary = state(live_cells(), [player_giant()], {"hatch_move": 1, "moves": 1})
	var hatch_next: Dictionary = Records.update(start, no_giant, hatched)
	expect(int(hatch_next["hatched"]) == 1, "a first hatch counts once")
	expect(int(hatch_next["top_tier"]) == Codes.MAX_TIER, "a hatch sets the tallest tier to 5")
	var still: Dictionary = Records.update(hatch_next, hatched, hatched)
	expect(int(still["hatched"]) == 1, "a giant already on the board is not hatched again")

	var fight_before: Dictionary = state(live_cells(), [player_giant(), wild_giant()], {"hatch_move": 0, "moves": 3, "wild_defeated": 0})
	var fight_after: Dictionary = state(live_cells(), [player_giant()], {"hatch_move": 0, "moves": 4, "wild_defeated": 1})
	var fought: Dictionary = Records.update(start, fight_before, fight_after)
	expect(int(fought["wilds_defeated"]) == 1, "a won fight adds one defeated Wild Giant")
	expect(int(fought["hatched"]) == 0, "a fight with a giant already out is not a hatch")

	var over_before: Dictionary = state(live_cells(), [], {"moves": 9})
	expect(not bool(over_before["over"]), "a live fixture is not over")
	# A full board of alternating huts and suburbs: no empty cell, no equal neighbours.
	var boxed: Array = []
	for i in range(Codes.CELLS):
		boxed.append(Codes.HUT if (i / Codes.SIZE + i % Codes.SIZE) % 2 == 0 else Codes.SUBURB)
	var finished_after: Dictionary = state(boxed, [], {"moves": 10})
	expect(bool(finished_after["over"]), "a full board with no merges is over")
	var finished: Dictionary = Records.update(start, over_before, finished_after)
	expect(int(finished["games_finished"]) == 1, "a game that ends adds one finished game")
	var second: Dictionary = Records.update(finished, finished_after, finished_after)
	expect(int(second["games_finished"]) == 1, "an already finished game is not counted again")

	var tower_cells: Array = with_cell(live_cells(), 7, Codes.TOWER)
	var tower_after: Dictionary = state(tower_cells, [], {"moves": 5})
	var tiered: Dictionary = Records.update(start, over_before, tower_after)
	expect(int(tiered["top_tier"]) == Codes.TOWER, "a tower on the board sets the tallest tier")
	var lower: Dictionary = state(with_cell(live_cells(), 7, Codes.HUT), [], {"moves": 6})
	expect(int(Records.update(tiered, over_before, lower)["top_tier"]) == Codes.TOWER, "a lower building never lowers the tallest tier")

	var kept: Dictionary = rec(4, 2, 3, 5)
	var undone: Dictionary = Records.update(kept, hatched, no_giant)
	expect(undone == kept, "undoing a hatch, fight and finish leaves every record unchanged")
	var reversed: Dictionary = Records.update(kept, fight_after, fight_before)
	expect(reversed == kept, "swapping before and after never lowers a record")

	var records_in: Dictionary = rec(1, 1, 1, 1)
	var before_in: Dictionary = no_giant.duplicate(true)
	var after_in: Dictionary = hatched.duplicate(true)
	var out: Dictionary = Records.update(records_in, before_in, after_in)
	expect(records_in == rec(1, 1, 1, 1), "update does not mutate the records input")
	expect(before_in == no_giant and after_in == hatched, "update does not mutate the state inputs")
	expect(out != records_in, "update returns a new dictionary")


func _check_broken() -> void:
	expect(Records.broken(rec(2, 0, 0, 0), rec(3, 0, 0, 0)) == "New record: first Downtown.", "first downtown is announced")
	expect(Records.broken(rec(3, 0, 0, 0), rec(4, 0, 0, 0)) == "New record: first Tower.", "first tower is announced")
	expect(Records.broken(rec(4, 0, 0, 0), rec(5, 0, 0, 0)) == "New record: first Skyscraper.", "first skyscraper is announced")
	expect(Records.broken(rec(0, 0, 0, 0), rec(2, 0, 0, 0)) == "", "a suburb is too small to announce")
	expect(Records.broken(rec(4, 0, 0, 0), rec(4, 0, 0, 0)) == "", "an equal tier is not a new record")
	expect(Records.broken(rec(4, 0, 0, 0), rec(3, 0, 0, 0)) == "", "a lower tier is not a new record")


func _check_summary() -> void:
	expect(Records.summary(Records.defaults()) == "Tallest building: none yet\nGiants hatched: 0\nWild Giants defeated: 0\nGames finished: 0", "summary for defaults")
	expect(Records.summary(rec(4, 2, 1, 4)) == "Tallest building: Tower\nGiants hatched: 2\nWild Giants defeated: 1\nGames finished: 4", "summary with records")
	expect(Records.summary({"top_tier": "x"}) == Records.summary(Records.defaults()), "summary of a bad value uses defaults")


func _check_file() -> void:
	expect(Records.load_records() == Records.defaults(), "no records file gives defaults")
	var saved: Dictionary = rec(3, 2, 1, 7)
	expect(Records.save_records(saved), "records save")
	expect(not FileAccess.file_exists(Records.FILE_PATH + ".tmp"), "atomic save leaves no temp file behind")
	expect(Records.load_records() == saved, "records survive a round trip")
	write_text("{not json")
	expect(Records.load_records() == Records.defaults(), "a corrupt records file loads as defaults")
	write_text(JSON.stringify({"top_tier": -2, "hatched": 4, "games_finished": 1.5}))
	expect(Records.load_records() == rec(0, 4, 0, 0), "a tampered records file keeps only valid fields")
