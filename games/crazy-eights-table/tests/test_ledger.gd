extends SceneTree
## The lifetime hands ledger on the real scene: a fresh save starts at zero; every finished
## hand adds exactly one to hands played, and one to hands won only when you went out;
## the counts survive a restart; junk values in a save load as clamped valid numbers; and
## the menu shows "Hands won" only once a hand has been played.
const SAVE := "user://crazy_eights_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(240.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ledger watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _write(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _run() -> void:
	root.size = Vector2i(414, 896)
	_clean()
	await _fresh_save()
	await _hands()
	await _restart()
	await _clamping()
	await _menu()
	_clean()
	print("test_ledger: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## (1) A fresh save starts the ledger at zero.
func _fresh_save() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	expect(scene.hands_played == 0 and scene.hands_won == 0, "a fresh save has no hands on the ledger")
	scene.queue_free()
	await _settle(2)
	_clean()


## (2) Hands played to the end: +1 played each hand, +1 won only when you went out.
func _hands() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(1)
	var won := 0
	var lost := 0
	var hands := 0
	var guard := 0
	var mid_ok := true
	var played0: int = scene.hands_played
	var won0: int = scene.hands_won
	while hands < 12 and guard < 4000:
		guard += 1
		if scene.st["phase"] == "over":
			var winner := int(scene.st["result"]["winner"])
			var expected_won := won0 + (1 if winner == 0 else 0)
			expect(scene.hands_played == played0 + 1, "hand %d adds exactly one to hands played (%d -> %d)" % [hands + 1, played0, scene.hands_played])
			expect(scene.hands_won == expected_won, "hand %d: hands won is %d, expected %d (winner %d)" % [hands + 1, scene.hands_won, expected_won, winner])
			if winner == 0:
				won += 1
			else:
				lost += 1
			hands += 1
			scene.sheets.close_sheets()
			scene.next_hand()
			played0 = scene.hands_played
			won0 = scene.hands_won
			continue
		if scene.hands_played != played0 or scene.hands_won != won0:
			mid_ok = false
		scene.qa_play_moves(1)
		if scene.st["phase"] != "over" and not scene.my_turn() and not scene.busy:
			break
	expect(hands == 12, "twelve hands were played to the end (%d)" % hands)
	expect(mid_ok, "the ledger does not change in the middle of a hand")
	expect(won >= 1 and lost >= 1, "both outcomes occurred: %d won by you, %d by others" % [won, lost])
	expect(scene.hands_played == 12 and scene.hands_won == won, "the ledger reads %d of %d after %d hands" % [scene.hands_won, scene.hands_played, hands])
	# (3) Persist and reload: the counts survive a restart.
	scene.persist()
	var played: int = scene.hands_played
	var won_now: int = scene.hands_won
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(again.hands_played == played and again.hands_won == won_now, "the ledger is saved and reloaded: %d of %d" % [again.hands_won, again.hands_played])
	again.queue_free()
	await _settle(2)
	_clean()


## A new game and a restart of the match do not reset the ledger.
func _restart() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_mode("win")
	await _settle(3)
	var played: int = scene.hands_played
	var won_now: int = scene.hands_won
	expect(played >= 1 and won_now >= 1, "the win is on the ledger before a new game")
	scene.sheets.close_sheets()
	scene.new_game()
	await _settle(3)
	expect(scene.hands_played == played and scene.hands_won == won_now, "a new game keeps the ledger")
	scene.queue_free()
	await _settle(2)
	_clean()


## (4) Junk values load as clamped valid numbers; old saves load as zeros.
func _clamping() -> void:
	_clean()
	_write('{"version":1,"state":{"hands_played":-5,"hands_won":99}}')
	var a := _fresh()
	await _settle(4)
	expect(a.hands_played == 0 and a.hands_won == 0, "negative and oversized counts clamp to zero: %d of %d" % [a.hands_won, a.hands_played])
	a.queue_free()
	await _settle(2)
	_write('{"version":1,"state":{"hands_played":3,"hands_won":99}}')
	var b := _fresh()
	await _settle(4)
	expect(b.hands_played == 3 and b.hands_won == 3, "hands won is capped at hands played: %d of %d" % [b.hands_won, b.hands_played])
	b.queue_free()
	await _settle(2)
	_write('{"version":1,"state":{"hands_played":"x","hands_won":"y"}}')
	var c := _fresh()
	await _settle(4)
	expect(c.hands_played == 0 and c.hands_won == 0, "strings load as zeros")
	c.queue_free()
	await _settle(2)
	_write('{"version":1,"state":{"games_played":2,"games_won":1}}')
	var d := _fresh()
	await _settle(4)
	expect(d.hands_played == 0 and d.hands_won == 0, "an old save without the keys loads as zeros")
	d.queue_free()
	await _settle(2)
	_clean()


func _hands_label(scene: Node) -> String:
	for l in scene.sheet_layer.find_children("*", "Label", true, false):
		if (l as Label).text.begins_with("Hands won"):
			return (l as Label).text
	return ""


## (5) The menu shows "Hands won" only after a hand was played.
func _menu() -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.sheets.open_menu()
	await _settle(2)
	expect(_hands_label(scene) == "", "the menu has no hands line before any hand")
	scene.sheets.close_sheets()
	scene.qa_mode("win")
	await _settle(3)
	scene.sheets.close_sheets()
	scene.sheets.open_menu()
	await _settle(2)
	expect(_hands_label(scene) == "Hands won 1 of 1", "the menu shows the hands line after a hand: '%s'" % _hands_label(scene))
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	_clean()
