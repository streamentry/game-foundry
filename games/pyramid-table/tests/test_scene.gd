extends SceneTree
## The real scene plays through its own methods: selecting, pairing and king taps, covered
## and wrong taps, the stock and recycles, undo, hint, saving and resuming, a damaged save,
## a stuck deal, and a cleared pyramid.
const R = preload("res://scripts/rules.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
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
	for p in ["user://pyramid_v1.json", "user://pyramid_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _mk(pyr: Dictionary, stock: Array = [], waste: Array = [], passes: int = 3) -> Dictionary:
	var slots: Array = []
	for i in R.PYR:
		slots.append(pyr.get(i, -1))
	return {"pyr": slots, "stock": stock, "waste": waste, "passes": passes}


func _put(scene: Node, state: Dictionary) -> void:
	scene.st = state
	scene.done = false
	scene.undo_stack.clear()
	scene.sel = -1
	scene.note = ""
	scene.hint_move = {}
	scene.render()


## Taps whatever shows a card: a stock tap if it is the face-down top of the stock.
func _tap(scene: Node, c: int) -> void:
	scene.tap_card(c)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	expect(R.valid(scene.st) and R.pyramid_left(scene.st) == 28, "a full deal is on the table")
	expect(scene.title_sub.text.contains("Deal %d" % Winnable.DEALS[0]), "the header names the first winnable deal")
	# Select, deselect, covered card.
	var free: int = -1
	for i in R.PYR:
		var c: int = scene.st["pyr"][i]
		if R.exposed(scene.st, i) and not R.can_king(scene.st, i):
			free = c
			break
	expect(free != -1, "the first deal has a free card that is not a king")
	_tap(scene, free)
	expect(scene.sel >= 0 and scene.selected_card() == free, "tapping a free card selects it")
	_tap(scene, free)
	expect(scene.sel < 0, "tapping it again clears the selection")
	var top: int = scene.st["pyr"][0]
	var key_now := R.key(scene.st)
	_tap(scene, top)
	expect(R.key(scene.st) == key_now and scene.note.contains("covered"), "a covered card does nothing and says so")
	# Crafted table: pairs, a king, a wrong pair, stock and waste.
	_put(scene, _mk({21: 5, 22: 6, 23: 12, 24: 3, 25: 9}, [30, 31, 32], []))
	await _settle(2)
	var m0: int = scene.moves
	_tap(scene, 5)
	expect(scene.sel == 21, "the 6 is selected")
	_tap(scene, 6)
	expect(scene.moves == m0 + 1 and scene.st["pyr"][21] == -1 and scene.st["pyr"][22] == -1, "tapping 6 then 7 removes both")
	expect(scene.coach_step >= 1, "a removal advances the coach")
	_tap(scene, 12)
	expect(scene.moves == m0 + 2 and scene.st["pyr"][23] == -1, "tapping a king removes it at once")
	_tap(scene, 3)
	_tap(scene, 9)
	expect(scene.moves == m0 + 2 and scene.note.contains("14") and scene.note.contains("13"), "a wrong pair changes nothing and says the sum")
	expect(scene.selected_card() == 9, "the second card becomes the selection")
	_tap(scene, 9)
	scene.undo()
	scene.undo()
	expect(scene.moves == m0 and scene.st["pyr"][21] == 5 and scene.st["pyr"][23] == 12, "undo takes both removals back")
	expect(not scene.can_undo(), "undo is empty at the start")
	# Stock draw and undo.
	_tap(scene, 32)
	expect(scene.st["waste"] == [32] and scene.st["stock"] == [30, 31], "tapping the face-down stock card turns it")
	expect(scene.coach_step == scene.COACH.size(), "turning a card finishes the coach")
	scene.tap_stock()
	expect(scene.st["waste"] == [32, 31], "the stock slot turns the next card")
	scene.undo()
	scene.undo()
	expect(scene.st["stock"] == [30, 31, 32] and (scene.st["waste"] as Array).is_empty(), "undo puts the cards back on the stock")
	# Waste pairs with a pyramid card.
	_put(scene, _mk({21: 5, 27: 1}, [], [6]))
	_tap(scene, 6)
	_tap(scene, 5)
	expect(scene.st["pyr"][21] == -1 and (scene.st["waste"] as Array).is_empty(), "the waste top pairs with a pyramid card")
	# Recycle and the pass limit.
	_put(scene, _mk({21: 5}, [], [10, 11], 3))
	scene.tap_stock()
	expect(scene.st["passes"] == 2 and scene.st["stock"] == [11, 10], "an empty stock turns the waste over for a new pass")
	_put(scene, _mk({21: 5}, [], [10, 11], 1))
	var k2 := R.key(scene.st)
	scene.tap_stock()
	expect(R.key(scene.st) == k2, "no recycle on the last pass")
	# Hint is legal and playable by taps.
	scene.new_deal(9)
	await _settle(2)
	scene.hint()
	expect(not scene.hint_move.is_empty() and R.can_move(scene.st, scene.hint_move), "the hint is a legal move")
	expect(scene.why_text != "", "the hint has a reason")
	var hm: Dictionary = scene.hint_move
	var before: int = scene.moves
	match hm["kind"]:
		"pair":
			_tap(scene, R.card_at(scene.st, hm["a"]))
			_tap(scene, R.card_at(scene.st, hm["b"]))
		"king":
			_tap(scene, R.card_at(scene.st, hm["a"]))
		_:
			scene.tap_stock()
	expect(scene.moves == before + 1, "the hinted move was made by taps")
	scene.undo()
	expect(scene.moves == before, "undo takes the hinted move back")
	# Save and resume mid-deal.
	scene.new_deal(9)
	scene._qa_play(10)
	scene.sel = -1
	var key_saved := R.key(scene.st)
	var moves_saved: int = scene.moves
	scene.persist()
	scene.queue_free()
	await _settle(2)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.instant = true
	root.add_child(again)
	await _settle(5)
	expect(R.key(again.st) == key_saved and again.moves == moves_saved and again.deal_no == 9, "the deal resumes where it was left")
	expect(again.can_undo(), "the undo history comes back")
	again.queue_free()
	await _settle(2)
	# Damaged save.
	var f := FileAccess.open("user://pyramid_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":3,"game":{"deal":3,"moves":1,"state":{"pyr":[1,1],"stock":[],"waste":[],"passes":9}}}}')
	f.close()
	var third: Node = load("res://scenes/main.tscn").instantiate()
	third.instant = true
	root.add_child(third)
	await _settle(5)
	expect(R.valid(third.st) and R.pyramid_left(third.st) == 28, "a damaged save falls back to a fresh deal")
	# Stuck deal offers Undo and Next deal.
	third.qa_mode("stuck")
	await _settle(3)
	expect(third.stuck() and not R.won(third.st), "the stuck deal has no move left")
	expect(third.key_btn.visible and third.key_btn.text == "Next deal", "a stuck deal offers Next deal")
	expect(not third.undo_btn.disabled, "a stuck deal offers Undo")
	expect(third.status.text.contains("No moves"), "the status says there are no moves")
	third.undo()
	expect(not third.stuck(), "Undo leaves the stuck deal")
	# Cleared pyramid.
	third.qa_mode("win")
	await _settle(4)
	expect(third.done and R.won(third.st), "the pyramid is cleared")
	expect(third.games_won >= 1, "the win is recorded")
	expect(third.key_btn.visible and third.key_btn.text == "Next deal", "the key button offers the next deal")
	var deal_before: int = third.deal_no
	third.new_deal(deal_before + 1)
	expect(third.deal_no == deal_before + 1 and not third.done and R.pyramid_left(third.st) == 28, "the next deal starts")
	third.queue_free()
	await _settle(2)
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
