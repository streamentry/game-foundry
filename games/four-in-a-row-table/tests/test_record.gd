extends SceneTree
## The table record per level, through the real scene: old saves load, corrupt values read as
## zero or clamp, a computer win counts at its level and persists, undo takes it back without
## resetting the first-win line, the first-win line shows once per level, and the menu tally.
const SAVE := "user://four_in_a_row_v1.json"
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
		push_error("record watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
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


func _write_text(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Labels currently on the sheet layer whose text starts with the prefix.
func _sheet_count(scene: Node, prefix: String) -> int:
	var n := 0
	for l in scene.sheet_layer.find_children("*", "Label", true, false):
		if (l as Label).text.begins_with(prefix):
			n += 1
	return n


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	await _old_save()
	await _corrupt()
	await _wins()
	_clean()
	print("record checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _old_save() -> void:
	# A v1 save written before the record existed: no level_wins, no firsts.
	_write_text('{"version":1,"state":{"number":3,"mode":"cpu","level":2,"scores":[1,0]}}')
	var s := _fresh()
	await _settle(5)
	expect(s.level_wins == [0, 0, 0], "an old save without level_wins loads as zeros")
	expect(s.firsts_shown == [false, false, false], "an old save without firsts loads as all not shown")
	expect(s.level == 2 and s.number == 3, "an old save keeps its level and number")
	s.queue_free()
	await _settle(2)


func _corrupt() -> void:
	_write_text('{"version":1,"state":{"level_wins":"x","firsts":[1]}}')
	var a := _fresh()
	await _settle(5)
	expect(a.level_wins == [0, 0, 0], "a string level_wins loads as zeros")
	expect(a.firsts_shown == [false, false, false], "a malformed firsts loads as all false")
	a.queue_free()
	await _settle(2)

	_write_text('{"version":1,"state":{"level_wins":[-5,"a",null],"firsts":[true,"x",true]}}')
	var b := _fresh()
	await _settle(5)
	expect(b.level_wins == [0, 0, 0], "negative, text and null level_wins entries load as zeros")
	expect(b.firsts_shown == [false, false, false], "a firsts list with a non-bool entry loads as all false")
	b.queue_free()
	await _settle(2)

	_write_text('{"version":1,"state":{"level_wins":[2000000,2.5,"3"],"firsts":[false,false,false]}}')
	var c := _fresh()
	await _settle(5)
	expect(c.level_wins == [1000000, 2, 0], "level_wins clamps large values, floors fractions and zeroes text")
	expect(c.firsts_shown == [true, true, false], "a level with wins already counts as shown")
	c.queue_free()
	await _settle(2)

	_write_text('{"version":1,"state":{"level_wins":[0,2,0]}}')
	var d := _fresh()
	await _settle(5)
	expect(d.firsts_shown == [false, true, false], "wins at Medium without a firsts key mark Medium's first as shown")
	d.queue_free()
	await _settle(2)


func _wins() -> void:
	_clean()
	var s := _fresh()
	await _settle(5)
	s.set_opponent("cpu", 1)
	s.qa_mode("win")
	await _settle(4)
	expect(s.st["over"] and s.st["winner"] == 1, "the computer-mode win ends the game for you")
	expect(s.level_wins == [0, 1, 0], "a win at Medium counts at Medium only")
	expect(s.firsts_shown == [false, true, false], "the first win at Medium is marked shown")
	expect(_sheet_count(s, "First win against Medium.") == 1, "the first win at Medium shows its line once")
	s.queue_free()
	await _settle(2)

	# Reload: the count and the shown flag persist, and the restored finished game adds no line.
	var r := _fresh()
	await _settle(5)
	expect(r.level_wins == [0, 1, 0] and r.level == 1, "the Medium win persists across a restart")
	expect(r.firsts_shown == [false, true, false], "the shown flag persists across a restart")
	expect(_sheet_count(r, "First win against") == 0, "a restored finished game does not repeat the first-win line")

	# Undo takes the win back, but the first-win line is not reset.
	r.undo()
	expect(r.level_wins == [0, 0, 0] and r.firsts_shown == [false, true, false], "undo takes the Medium win back and keeps the shown flag")
	expect(r.games_won == 0 and r.games_played == 0, "undo takes back the win in the counts too")

	# A win at Medium again after the undo: still no repeat of the first-win line.
	r.qa_mode("win")
	await _settle(4)
	expect(r.level_wins == [0, 1, 0], "winning again at Medium counts again")
	expect(_sheet_count(r, "First win against") == 0, "the first-win line does not repeat after an undo")

	# A second distinct win at Medium shows no line either.
	r.new_game()
	r.qa_mode("win")
	await _settle(4)
	expect(r.level_wins == [0, 2, 0], "a second win at Medium is counted")
	expect(_sheet_count(r, "First win against") == 0, "a second win at the same level shows no first-win line")

	# A first win at Easy shows its own line once.
	r.sheets.close_sheets()
	r.set_opponent("cpu", 0)
	r.qa_mode("win")
	await _settle(4)
	expect(r.level_wins == [1, 2, 0], "a win at Easy counts at Easy")
	expect(_sheet_count(r, "First win against Easy.") == 1, "the first win at Easy shows its line once")

	# The menu shows the tally with level names and the same accessible text.
	r.sheets.open_menu()
	await _settle(3)
	var want := "Wins: Easy 1 · Medium 2 · Hard 0"
	var found: Label = null
	for l in r.sheet_layer.find_children("*", "Label", true, false):
		if (l as Label).text == want:
			found = l
	expect(found != null, "the menu shows the Wins line with the correct counts")
	if found != null:
		expect(found.accessibility_name == want, "the Wins line has the same accessible name")
		expect(found.get_theme_font_size("font_size") >= 18, "the Wins line is at least 18 px")
	r.queue_free()
	await _settle(2)
