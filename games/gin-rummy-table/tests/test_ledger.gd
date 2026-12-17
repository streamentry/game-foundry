extends SceneTree
## The hands ledger: hands played, hands won and gins are counted once per ended hand,
## survive a restart, load safely from old or damaged saves, and show only in the menu.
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
		push_error("ledger watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://gin_rummy_v1.json", "user://gin_rummy_v1.json.tmp"]:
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


func _write_save(text: String) -> void:
	var f := FileAccess.open("user://gin_rummy_v1.json", FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _ledger(scene: Node) -> Array:
	return [scene.hands_played, scene.hands_won, scene.gins]


## True when a Label under the sheet layer shows exactly this text.
func _has_text(node: Node, text: String) -> bool:
	if node is Label and (node as Label).text == text:
		return true
	for c in node.get_children():
		if _has_text(c, text):
			return true
	return false


func _has_prefix(node: Node, prefix: String) -> bool:
	if node is Label and (node as Label).text.begins_with(prefix):
		return true
	for c in node.get_children():
		if _has_prefix(c, prefix):
			return true
	return false


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)

	# (a) A fresh state is all zero, and the menu shows no ledger line.
	var scene := _fresh()
	await _settle(5)
	expect(_ledger(scene) == [0, 0, 0], "a fresh game starts with no hands counted")
	scene.sheets.open_menu()
	await _settle(2)
	expect(not _has_prefix(scene.sheet_layer, "Hands won"), "the menu has no ledger line before any hand ends")
	scene.sheets.close_sheets()

	# (b) Hands ended by the real methods are counted once each.
	scene.qa_mode("knock")
	await _settle(4)
	expect(scene.st["phase"] == "over", "the knock ends the hand")
	var knock_winner: int = int(scene.st["result"].get("winner", -1))
	var won := 1 if knock_winner == 0 else 0
	expect(_ledger(scene) == [1, won, 0], "one ended hand is counted once: played 1, won %d, no gin (got %s)" % [won, str(_ledger(scene))])
	scene.sheets.close_sheets()

	scene.qa_mode("gin")
	await _settle(4)
	expect(scene.st["result"].get("kind", "") == "gin" and int(scene.st["result"].get("winner", -1)) == 0, "the qa gin is a player gin")
	expect(_ledger(scene) == [2, won + 1, 1], "a player gin adds one hand, one win and one gin (got %s)" % str(_ledger(scene)))
	scene.sheets.close_sheets()

	# A computer gin counts a hand but not a win or a gin for you.
	var before := _ledger(scene)
	scene.st["result"] = {"kind": "gin", "knocker": 1, "winner": 1, "points": 25, "laid": []}
	scene.st["phase"] = "over"
	scene._end_hand()
	await _settle(2)
	expect(_ledger(scene) == [before[0] + 1, before[1], before[2]], "a computer gin counts only as a played hand")
	scene.sheets.close_sheets()

	# A draw counts as played only.
	before = _ledger(scene)
	scene.st["result"] = {"kind": "draw", "knocker": -1, "winner": -1, "points": 0}
	scene.st["phase"] = "over"
	scene._end_hand()
	await _settle(2)
	expect(_ledger(scene) == [before[0] + 1, before[1], before[2]], "a drawn hand counts only as a played hand")
	scene.sheets.close_sheets()

	# (f) The menu shows the ledger line with the same numbers.
	scene.sheets.open_menu()
	await _settle(2)
	var want := "Hands won %d of %d · Gins %d" % [scene.hands_won, scene.hands_played, scene.gins]
	expect(_has_text(scene.sheet_layer, want), "the menu shows \"%s\"" % want)
	scene.sheets.close_sheets()

	# (c) Values survive a persist and a restart.
	var saved := _ledger(scene)
	scene.persist()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == saved, "the ledger survives a restart (%s -> %s)" % [str(saved), str(_ledger(scene))])
	scene.queue_free()
	await _settle(2)

	# (d) An old save without the keys loads as zeros.
	_write_save('{"version":1,"state":{"hand_no":2,"scores":[10,20],"coach":3,"games_played":1,"games_won":0}}')
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == [0, 0, 0], "an old save without ledger keys loads as zeros")
	expect(scene.hand_no == 2, "the rest of an old save still loads")
	scene.queue_free()
	await _settle(2)

	# (e) Corrupt values are clamped or fall back to zero.
	_write_save('{"version":1,"state":{"hands_played":-5,"hands_won":3,"gins":1}}')
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == [0, 0, 0], "negative and unbacked values clamp to zero (got %s)" % str(_ledger(scene)))
	scene.queue_free()
	await _settle(2)

	_write_save('{"version":1,"state":{"hands_played":4,"hands_won":9,"gins":7}}')
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == [4, 4, 4], "wins clamp to hands played and gins to wins (got %s)" % str(_ledger(scene)))
	scene.queue_free()
	await _settle(2)

	_write_save('{"version":1,"state":{"hands_played":10,"hands_won":2,"gins":5}}')
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == [10, 2, 2], "gins clamp to wins (got %s)" % str(_ledger(scene)))
	scene.queue_free()
	await _settle(2)

	_write_save('{"version":1,"state":{"hands_played":"7","hands_won":"2","gins":"1"}}')
	scene = _fresh()
	await _settle(5)
	expect(_ledger(scene) == [0, 0, 0], "string values fall back to zero (got %s)" % str(_ledger(scene)))
	scene.queue_free()
	await _settle(2)

	_clean()
	print("test_ledger: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
