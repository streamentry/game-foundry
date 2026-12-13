extends SceneTree
## The real scene plays a deal through its own methods: selecting, illegal and legal
## moves, undo, hint, saving and resuming mid-deal, a damaged save, and a won deal.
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
	for p in ["user://freecell_v1.json", "user://freecell_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _src_card(scene: Node, m: Dictionary) -> int:
	if m["from"] == "cell":
		return scene.st["cells"][m["i"]]
	var col: Array = scene.st["cols"][m["i"]]
	return col[col.size() - int(m["n"])]


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	expect(R.valid(scene.st), "a deal is on the table")
	var col0: Array = scene.st["cols"][0]
	var top: int = col0[col0.size() - 1]
	scene.tap_card(top)
	expect(not scene.sel.is_empty(), "tapping a top card selects it")
	expect(scene.coach_step == 1, "selecting advances the coach")
	scene.tap_card(top)
	expect(scene.sel.is_empty(), "tapping it again clears the selection")
	scene.hint()
	expect(not scene.hint_move.is_empty() and R.can_move(scene.st, scene.hint_move), "the hint is a legal move")
	expect(scene.why_text != "", "the hint has a reason")
	var before: int = scene.moves
	var hm: Dictionary = scene.hint_move
	scene.tap_card(_src_card(scene, hm))
	expect(not scene.sel.is_empty(), "the hint's card can be selected")
	match hm["to"]:
		"found":
			scene.tap_slot("found", 0)
		"cell":
			scene.tap_slot("cell", hm["j"])
		"col":
			var dest: Array = scene.st["cols"][hm["j"]]
			if dest.is_empty():
				scene.tap_slot("col", hm["j"])
			else:
				scene.tap_card(dest[dest.size() - 1])
	expect(scene.moves == before + 1, "the hinted move was made by taps")
	scene.undo()
	expect(scene.moves == before, "undo takes the move back")
	# An illegal tap changes nothing and says why.
	var key_now := R.key(scene.st)
	var probe := -1
	for i in R.COLS:
		var c: Array = scene.st["cols"][i]
		if not c.is_empty() and not R.can_found(scene.st, c[c.size() - 1]):
			probe = c[c.size() - 1]
			break
	scene.tap_card(probe)
	scene.tap_slot("found", 0)
	expect(R.key(scene.st) == key_now, "an illegal move changes nothing")
	expect(scene.note != "", "an illegal move says why")
	# Save and resume mid-deal.
	scene.sel = {}
	var moves_now: int = scene.moves
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.instant = true
	root.add_child(again)
	await _settle(5)
	expect(R.key(again.st) == key_now and again.moves == moves_now, "the deal resumes where it was left")
	again.queue_free()
	await _settle(2)
	var f := FileAccess.open("user://freecell_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":3,"game":{"deal":3,"moves":1,"state":{"cols":[[1,1]],"cells":[],"found":[]}}}}')
	f.close()
	var third: Node = load("res://scenes/main.tscn").instantiate()
	third.instant = true
	root.add_child(third)
	await _settle(5)
	expect(R.valid(third.st), "a damaged save falls back to a fresh deal")
	third.qa_mode("win")
	await _settle(4)
	expect(third.done and R.won(third.st), "the deal is won")
	expect(third.games_won >= 1, "the win is recorded")
	expect(third.key_btn.visible and third.key_btn.text == "Next deal", "the key button offers the next deal")
	var deal_before: int = third.deal_no
	third.new_deal(deal_before + 1)
	expect(third.deal_no == deal_before + 1 and not third.done, "the next deal starts")
	third.queue_free()
	await _settle(2)
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
