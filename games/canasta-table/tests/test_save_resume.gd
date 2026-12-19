extends SceneTree
## Save and resume. Mid-turn (after a draw and a meld, undo stack non-empty) the saved
## table, its undo history and the scores come back exactly on a fresh scene. Then five
## damaged save files (empty, truncated JSON, a JSON array, a version 2 file, and a
## version 1 table with a card missing) must each start a clean valid hand, no crash.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SAVE := "user://canasta_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(110.0)
	watchdog.timeout.connect(func() -> void:
		push_error("save watchdog")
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


## Sorted-key JSON, so two equal values always give the same text.
static func canon(v: Variant) -> String:
	return JSON.stringify(_sorted(v))


static func _sorted(v: Variant) -> Variant:
	if v is Dictionary:
		var out := {}
		var keys: Array = v.keys()
		keys.sort()
		for k in keys:
			out[k] = _sorted(v[k])
		return out
	if v is Array:
		var arr: Array = []
		for x in v:
			arr.append(_sorted(x))
		return arr
	return v


func _write(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


## Plays a draw and then the planned melds for seat 0. True when the turn is mid-way with
## an undo history of at least two steps.
func _draw_and_meld(scene: Node) -> bool:
	if not scene.my_turn() or scene.st["phase"] != "draw":
		return false
	scene.tap_stock()
	var plan: Array = AI.plan_melds(scene.st, 0)
	if plan.is_empty():
		return false
	for a in plan:
		scene.sel = (a["cards"] as Array).duplicate()
		scene.meld(int(a["rank"]))
	return scene.st["phase"] == "play" and scene.undo_stack.size() >= 2


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = _fresh()
	await _settle(5)
	# Find a seeded hand where a draw and a meld are possible this turn.
	var found := false
	for seed_no in range(1, 61):
		scene.qa_reset(seed_no)
		if _draw_and_meld(scene):
			found = true
			break
	expect(found, "a seeded hand allows a draw and a meld in one turn")
	if not found:
		scene.queue_free()
		_clean()
		print("test_save_resume: %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	scene.persist()
	var saved_state: String = canon(scene.st)
	var saved_undo: String = canon(scene.undo_stack)
	var saved_key: String = R.key(scene.st)
	var undo_len: int = scene.undo_stack.size()
	scene.queue_free()
	await _settle(2)
	var again: Node = _fresh()
	await _settle(5)
	expect(canon(again.st) == saved_state, "the table resumes exactly as it was saved")
	expect(R.key(again.st) == saved_key, "the hands, melds, stock and pile resume unchanged")
	expect(again.undo_stack.size() == undo_len, "the undo stack length is kept (%d)" % again.undo_stack.size())
	expect(canon(again.undo_stack) == saved_undo, "the undo history is kept exactly")
	expect(again.can_undo(), "undo works after a restart")
	again.queue_free()
	await _settle(2)

	# Damaged saves: each must start a clean, valid hand.
	var broken: Dictionary = R.deal(4)
	(broken["stock"] as Array).pop_back()
	expect(not R.valid(broken), "the table with a card missing is invalid")
	expect(R.valid(R.deal(4)), "a dealt table is valid")
	var bad: Array = [
		"",
		'{"version":1,"state":{"hand_no":3,"game":{"state":{"hands":[[1],[2]],"stock":[',
		"[1,2,3]",
		'{"version":2,"state":{"hand_no":5,"scores":[10,20]}}',
		JSON.stringify({"version": 1, "state": {"hand_no": 4, "scores": [0, 0], "coach": 3,
			"game": {"state": broken, "undo": []}}}),
	]
	for i in bad.size():
		_write(bad[i])
		var fresh: Node = _fresh()
		await _settle(5)
		expect(R.valid(fresh.st), "damaged save %d starts a valid hand" % (i + 1))
		expect(int(fresh.st["number"]) == fresh.hand_no, "damaged save %d deals the hand it names (%d)" % [i + 1, fresh.hand_no])
		expect(fresh.undo_stack.is_empty(), "damaged save %d has no undo history" % (i + 1))
		fresh.queue_free()
		await _settle(2)
	_clean()
	print("test_save_resume: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
