extends SceneTree
## Winnable deals: the list is sorted and every listed deal re-solves; the boundary helpers
## behave; a fresh install starts on the first winnable deal; the "Only winnable deals"
## switch decides the next and previous deal numbers and persists across a reload; an old save
## keeps its deal and loads with the switch on.
const R = preload("res://scripts/rules.gd")
const Winnable = preload("res://scripts/winnable_deals.gd")
const SAVE := "user://pyramid_v1.json"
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
		push_error("winnable watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _write_save(text: String) -> void:
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _scene() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var deals: Array = Winnable.DEALS
	var last: int = deals[deals.size() - 1]
	# The list itself.
	var sorted := true
	var distinct := true
	var positive := true
	for i in deals.size():
		positive = positive and deals[i] >= 1
		if i > 0:
			sorted = sorted and deals[i] > deals[i - 1]
			distinct = distinct and deals[i] != deals[i - 1]
	expect(sorted and distinct and positive, "the winnable list is sorted, distinct and starts at 1 or more")
	# Every checked deal re-solves: the first 40 and 20 picked by a seeded RNG.
	var picks: Array = []
	for i in mini(40, deals.size()):
		picks.append(deals[i])
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 20:
		picks.append(deals[rng.randi() % deals.size()])
	var solved := 0
	for n in picks:
		if not R.solve(R.deal(n), 30000).is_empty():
			solved += 1
	expect(solved == picks.size(), "every sampled winnable deal re-solves (%d of %d)" % [solved, picks.size()])
	# Boundary helpers.
	expect(Winnable.next_after(1) == deals[0], "next_after before the first deal is the first deal")
	expect(Winnable.next_after(2) == 3, "next_after skips to the next listed deal")
	expect(Winnable.next_after(6) == 8, "next_after skips the unlisted 7")
	expect(Winnable.next_after(last) == last + 1, "next_after past the last deal is n + 1")
	expect(Winnable.previous_before(1) == 1, "previous_before the first deal stays at 1")
	expect(Winnable.previous_before(3) == 2, "previous_before steps back to a listed deal")
	expect(Winnable.previous_before(8) == 6, "previous_before skips the unlisted 7")
	expect(Winnable.previous_before(last + 100) == last, "previous_before past the last deal is the last deal")
	expect(Winnable.has(deals[0]) and not Winnable.has(1), "has() knows the list")
	# Fresh install starts on the first winnable deal.
	_clean()
	var scene := _scene()
	await _settle(5)
	expect(scene.deal_no == deals[0], "a fresh install starts on the first winnable deal")
	expect(scene.title_sub.text.contains("Deal %d" % deals[0]), "the header names that deal")
	expect(scene.winnable_only, "the switch is on for a fresh install")
	# Next and previous with the switch on and off.
	scene.deal_no = 2
	expect(scene.next_deal_no() == 3, "switch on: next from 2 is 3")
	scene.deal_no = 6
	expect(scene.next_deal_no() == 8, "switch on: next from 6 is 8")
	expect(scene.previous_deal_no() == 5, "switch on: previous from 6 is 5")
	scene.winnable_only = false
	expect(scene.next_deal_no() == 7, "switch off: next from 6 is 7")
	expect(scene.previous_deal_no() == 5, "switch off: previous from 6 is 5")
	scene.deal_no = 1
	expect(scene.previous_deal_no() == 1, "switch off: previous from 1 stays at 1")
	scene.winnable_only = true
	# The toggle in the menu persists and does not change the current deal.
	scene.new_deal(9)
	scene.sheets.open_menu()
	await _settle(2)
	var toggle := scene.sheet_layer.find_child("WinnableToggle", true, false) as CheckButton
	expect(toggle != null, "the menu has a WinnableToggle")
	if toggle != null:
		expect(toggle.button_pressed and toggle.text == "Only winnable deals", "the toggle is on and labelled")
		toggle.button_pressed = false
		toggle.toggled.emit(false)
	expect(not scene.winnable_only and scene.deal_no == 9, "turning the switch off keeps the current deal")
	scene.queue_free()
	await _settle(2)
	var reloaded := _scene()
	await _settle(5)
	expect(not reloaded.winnable_only and reloaded.deal_no == 9, "the switch and the deal come back after a reload")
	reloaded.queue_free()
	await _settle(2)
	# An old save keeps its deal, and loads with the switch on.
	_clean()
	_write_save('{"version":1,"state":{"deal_no":1,"coach":3}}')
	var old := _scene()
	await _settle(5)
	expect(old.deal_no == 1 and old.winnable_only, "an old save loads deal 1 with the switch on")
	old.queue_free()
	await _settle(2)
	_clean()
	print("test_winnable: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
