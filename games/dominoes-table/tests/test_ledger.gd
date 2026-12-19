extends SceneTree
## The rounds ledger and the computer level in the real scene: counts start at zero, a
## finished round counts once, the counts and the level save and reload, old saves load zeros,
## and damaged values are clamped or fall back.
const R = preload("res://scripts/rules.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("scene watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://dominoes_v1.json", "user://dominoes_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(scene.rounds_played == 0 and scene.rounds_won == 0, "a fresh game has no rounds counted")
	expect(scene.opp_level == "relaxed", "a fresh game plays the relaxed computer")

	# Finish a round: the player goes out with the 4-2 on the right end.
	scene.qa_reset(3)
	scene._qa_table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]], "draw")
	scene.tap_tile(R.tile_id(4, 2))
	expect(scene.st["phase"] == "over" and scene.st["result"]["winner"] == 0, "the crafted table ends with the player going out")
	expect(scene.rounds_played == 1 and scene.rounds_won == 1, "a round the player wins counts once as played and won (%d/%d)" % [scene.rounds_won, scene.rounds_played])
	scene.persist()
	var saved: Dictionary = scene.read_data()
	expect(saved.get("rounds_played") == 1 and saved.get("rounds_won") == 1, "the counts are written to the save")
	expect(saved.get("opp_level") == "relaxed", "the computer level is written to the save")

	# Reloading the finished round restores it without counting it again.
	scene.queue_free()
	await _settle(3)
	scene = _fresh()
	await _settle(5)
	expect(scene.st["phase"] == "over", "the finished round is restored from the save")
	expect(scene.rounds_played == 1 and scene.rounds_won == 1, "restoring a finished round does not count it again (%d/%d)" % [scene.rounds_won, scene.rounds_played])

	# A lost round counts as played only: a blocked table the computer wins (you hold 20 pips, it holds 2).
	scene.qa_reset(3)
	scene._qa_table([[6, 6], [6, 2]], [[5, 5], [4, 4]], [[1, 1]], "block")
	scene.pass_turn()
	expect(scene.st["phase"] == "over" and scene.st["result"]["winner"] == 1, "the crafted block table ends with the computer winning")
	expect(scene.rounds_played == 2 and scene.rounds_won == 1, "a lost round counts as played only (%d/%d)" % [scene.rounds_won, scene.rounds_played])
	scene.sheets.close_sheets()

	# Old saves without the new keys load zeros and the relaxed computer.
	scene.save_data({"round_no": 4, "scores": [10, 20], "coach": 3, "mode": "draw", "games_played": 0, "games_won": 0})
	scene._load()
	expect(scene.rounds_played == 0 and scene.rounds_won == 0, "an old save loads zero rounds")
	expect(scene.opp_level == "relaxed", "an old save loads the relaxed computer")

	# Damaged values clamp or fall back.
	scene.save_data({"rounds_played": "x", "rounds_won": -5, "opp_level": "hard"})
	scene._load()
	expect(scene.rounds_played == 0 and scene.rounds_won == 0 and scene.opp_level == "relaxed", "text and negative counts fall back to zero, unknown level is relaxed")
	scene.save_data({"rounds_played": 1e9, "rounds_won": 1e9})
	scene._load()
	expect(scene.rounds_played == 1000000 and scene.rounds_won == 1000000, "a huge count clamps to the cap (%d/%d)" % [scene.rounds_won, scene.rounds_played])
	scene.save_data({"rounds_played": 3, "rounds_won": 1e9})
	scene._load()
	expect(scene.rounds_played == 3 and scene.rounds_won == 3, "rounds won never exceeds rounds played")

	# The computer level survives a save and reload, and changing it restarts nothing.
	scene.save_data({})
	scene.opp_level = "sharp"
	scene.persist()
	scene._load()
	expect(scene.opp_level == "sharp", "the sharp computer survives a save and reload")
	scene.opp_level = "relaxed"
	scene.persist()
	scene._load()
	expect(scene.opp_level == "relaxed", "the relaxed computer is saved again")

	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_ledger: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
