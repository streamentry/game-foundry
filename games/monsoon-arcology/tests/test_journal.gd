extends SceneTree
## Growth journal: pure rules, progress integration, the journal overlay and the first-bloom moment.
const Rules = preload("res://scripts/rules.gd")
const Journal = preload("res://scripts/journal.gd")
const Progress = preload("res://scripts/progress.gd")
const B = preload("res://tests/board_text.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_test_pure()
	_test_progress()
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Journal test watchdog: scene did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp", Progress.BAD_SUFFIX]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _test_pure() -> void:
	var seeded: Dictionary = Journal.seeded(3)
	expect(seeded.size() == 3 and seeded["1"] == 0 and seeded["2"] == 0 and seeded["3"] == 0, "seeded(3) marks tiers 1 to 3 as grown before the journal")
	expect(not seeded.has("4"), "seeded(3) has no tier 4")

	var before: Dictionary = {"2": 5}
	var recorded: Dictionary = Journal.record(before, 4, 9)
	expect(recorded["2"] == 5 and recorded["1"] == 9 and recorded["3"] == 9 and recorded["4"] == 9 and recorded.size() == 4, "record adds missing tiers at the move and keeps earlier entries")
	expect(before.size() == 1 and before["2"] == 5, "record does not mutate its input")
	var lowered: Dictionary = Journal.record(recorded, 2, 20)
	expect(lowered["3"] == 9 and lowered["4"] == 9 and lowered["1"] == 9, "a later record with a lower max tier never removes or lowers entries")

	expect(Journal.newly_reached({"1": 0, "2": 4}, {"1": 0, "2": 4, "3": 7, "4": 7}) == [3, 4], "newly_reached lists the sorted new tiers")
	expect(Journal.newly_reached({"1": 0}, {"1": 0}).is_empty(), "newly_reached is empty when nothing is new")

	expect(Journal.cleaned("x", 2).keys().size() == 2 and Journal.cleaned("x", 2)["2"] == 0, "cleaned: a non-dictionary becomes the seeded journal")
	expect(Journal.cleaned(null, 0).is_empty(), "cleaned: null with best tier 0 is empty")
	var messy: Dictionary = Journal.cleaned({"1": "x", "2": -1, "3": 1.5, "4": 10000001, "5": 7.0, "12": 3, "abc": 4, "6": 2, "7": 10000000}, 0)
	expect(messy.has("5") and typeof(messy["5"]) == TYPE_INT and messy["5"] == 7, "cleaned: an integral float becomes an int")
	expect(messy.has("6") and messy["6"] == 2 and messy.has("7") and messy["7"] == 10000000, "cleaned: whole values and the limit are kept")
	expect(not messy.has("1") and not messy.has("2") and not messy.has("3") and not messy.has("4"), "cleaned: strings, negatives, fractions and huge values are dropped")
	expect(not messy.has("12") and not messy.has("abc") and messy.size() == 3, "cleaned: unknown keys are dropped")
	var merged: Dictionary = Journal.cleaned({"5": 3}, 2)
	expect(merged["1"] == 0 and merged["2"] == 0 and merged["5"] == 3, "cleaned merges seeded tiers up to best_tier")

	expect(Journal.line(3, {}) == "Not grown yet", "line says not grown yet when the tier is missing")
	expect(Journal.line(3, {"3": 0}) == "Already grown", "line says already grown for move 0")
	expect(Journal.line(3, {"3": 42}) == "First grown on move 42", "line gives the first move")


func _test_progress() -> void:
	var old_save: Dictionary = Progress.fresh(3)
	old_save.erase("journal")
	old_save["best_score"] = 77
	old_save["best_tier"] = 4
	var upgraded: Dictionary = Progress.validated(old_save, 3)
	expect(int(upgraded["best_score"]) == 77, "a version 1 save without a journal keeps its best score")
	expect(upgraded["journal"].size() == 4 and upgraded["journal"]["1"] == 0 and upgraded["journal"]["4"] == 0, "a save without a journal is seeded from best_tier 4")

	var garbage: Dictionary = Progress.fresh(3)
	garbage["best_score"] = 77
	garbage["best_tier"] = 4
	garbage["journal"] = "garbage"
	var repaired: Dictionary = Progress.validated(garbage, 3)
	expect(int(repaired["best_score"]) == 77, "a malformed journal does not discard the save")
	expect(repaired["journal"].size() == 4, "a malformed journal becomes the seeded journal")

	var data: Dictionary = Progress.fresh(3)
	var five: Dictionary = B.state_with(B.grid(["5 . . .", ". . . .", ". . . .", ". . . ."]), 30)
	var first: Dictionary = Progress.record(data, five)
	expect(int(first["journal"]["5"]) == 30, "recording a max tier 5 run at move 30 adds tier 5")
	var two: Dictionary = B.state_with(B.grid(["2 . . .", ". . . .", ". . . .", ". . . ."]), 40)
	var later: Dictionary = Progress.record(first, two)
	expect(int(later["journal"]["5"]) == 30 and int(later["journal"]["2"]) == 30, "a later lower run keeps tier 5 and the earlier move for tier 2")


func _bloom_count(app: Node) -> int:
	var count: int = 0
	for tile in app.tiles:
		for child in tile.get_children():
			if String(child.name) == "Bloom":
				count += 1
	return count


## A board where two Shrubs (tier 3) slide left and merge into a tier 4 Sapling, with tiers 1 and 2 already journaled.
func _merge_setup(app: Node, reduce: bool) -> void:
	app._on_reduce_toggled(reduce)
	app._hide_overlays()
	app.progress["best_tier"] = 2
	app.progress["journal"] = Journal.seeded(2)
	app.game = B.state_with(B.grid(["3 3 . .", ". . . .", ". . . .", ". . . ."]), 0)
	app._refresh([])


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	app.qa_reset(20261129)
	app.qa_play_moves(40)
	expect(app.progress["journal"].has("1"), "a played run records tier 1 in the journal")
	app.qa_open_journal()
	expect(app.overlays["journal"].visible, "the journal overlay opens")
	expect(app.journal_rows.size() == 11, "the journal lists all 11 stages")
	expect(app.journal_count.text == "%d of 11 stages grown" % app.progress["journal"].size(), "the journal count matches the saved journal (%s)" % app.journal_count.text)
	app._hide_overlays()
	expect(not app.overlays["journal"].visible, "the journal closes")

	# The run above blooms its own first stages; let those tweens finish before counting blooms.
	await create_timer(0.6).timeout
	_merge_setup(app, true)
	app._try_move("left")
	expect(app.message_text.contains("First Sapling grown. It is in your journal."), "a first Sapling names it in the message (%s)" % app.message_text)
	expect(int(app.progress["journal"]["4"]) == 1, "the Sapling is journaled at move 1")
	expect(_bloom_count(app) == 0, "reduce motion adds no bloom")

	_merge_setup(app, false)
	app._try_move("left")
	expect(_bloom_count(app) >= 1, "a first Sapling blooms on its tile when motion is on")
	await create_timer(0.6).timeout
	expect(_bloom_count(app) == 0, "the bloom is gone after 0.6 seconds")
	var scales_ok: bool = true
	for tile in app.tiles:
		if (tile as Control).scale != Vector2.ONE:
			scales_ok = false
	expect(scales_ok, "every tile ends at scale one after the bloom")

	# The journal now holds tier 4 from the previous merge, so the same merge is not a first.
	app.game = B.state_with(B.grid(["3 3 . .", ". . . .", ". . . .", ". . . ."]), 0)
	app._refresh([])
	app._try_move("left")
	expect(int(app.game["moves"]) == 1 and not app.message_text.contains("First"), "a stage reached again is not announced as first")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Journal: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
