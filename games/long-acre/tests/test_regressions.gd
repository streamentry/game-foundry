extends SceneTree
## One check per defect found by the independent review on 2026-12-23, with its positions.
## Cases that need the computer to be mid-turn run with the real timers.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Save = preload("res://scripts/save.gd")
const LANE_LOG := [10,17,48,29,5,44,39,2,19,8,15,38,4,16,28,59,46,55,9,23,31,22,32,25,26,53,18,3,41,27]
const GIFT_LOG := [6,5,11,31,3,8,15,50,20,29,57,12,4,39,53,35,14,24,27,51,36,41,44,18,46,25,21,2,26,55,54,56,22,17,45,13,40,9,34,33,42,38,37,10,7,32,1,43,16]
const HINT_LOG := [9,10,3,31,37,22,16,29,18,0,36,24,33,5,19,11,8,39,20,38,12,30,35,15,14,34,32,13,17]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("regressions watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	_lane_numbers()
	_true_reasons()
	root.size = Vector2i(375, 667)
	var s: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(s)
	await process_frame
	_canvas(s)
	_same_choice(s)
	await _gift_survives(s)
	await _marks_stay(s)
	_spoken(s)
	await _touch_focus(s)
	await _restore_mid_turn(s)
	await _end_under_sheet(s)
	s.queue_free()
	await process_frame
	print("regressions checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


## The number on a lane is what opening it really gives, in sampled play.
func _lane_numbers() -> void:
	var d: PackedByteArray = R.replay(5, 1, LANE_LOG)["drawn"]
	for l in R.lanes(5, d):
		if 21 in l["boxes"] and 17 in l["boxes"]:
			expect(R.lane_gives(5, d, l["boxes"]) == 10, "a lane that meets one field at both ends gives 10")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	var seen := 0
	for g in 24:
		var st := R.new_game(5, g % 2)
		while not R.is_over(st):
			for l in R.lanes(5, st["drawn"]):
				if l["boxes"].any(func(b: int) -> bool: return R.open_sides(5, st["drawn"], b) == 1):
					continue
				seen += 1
				var told := R.lane_gives(5, st["drawn"], l["boxes"])
				for b in l["boxes"]:
					for e in R.box_edges(5)[b]:
						if st["drawn"][e] == 0:
							expect(_played_out(st, e) >= told, "no hedge gives fewer than the number shown")
			st = R.play(st, AI.choose(5, st["drawn"], "steady", rng)["edge"])
	expect(seen > 200, "lanes were sampled (%d)" % seen)


## Counts by playing: plant e, then close everything that can be closed.
func _played_out(st: Dictionary, e: int) -> int:
	var now := R.play(st, e)
	var total := 0
	var more := true
	while more:
		more = false
		for x in R.open_edges(now):
			var won := R.closes(5, now["drawn"], x).size()
			if won > 0:
				now = R.play(now, x)
				total += won
				more = true
				break
	return total


func _true_reasons() -> void:
	var st := R.replay(5, 1, GIFT_LOG)
	var p := AI.gift_of(R.play(st, 48))
	expect(p.get("kind") == "leave" and not p["forced"], "a gift with a safe hedge left is not called forced")
	var h := AI.hint(4, R.replay(4, 0, HINT_LOG)["drawn"])
	expect(h["kind"] != "open" or not h["forced"], "a chosen sacrifice is not called the only option (%s)" % h)
	# In sampled sharp play, "forced" always means every hedge left gives something.
	var rng := RandomNumberGenerator.new()
	for g in 12:
		rng.seed = g
		var s := R.new_game(5, g % 2)
		while not R.is_over(s):
			var c := AI.choose(5, s["drawn"], "sharp", rng)
			s = R.play(s, c["edge"])
			if c["kind"] == "leave" and c["forced"]:
				expect(AI.safe_left(5, R.swept(5, s["drawn"])).is_empty(), "forced means no safe hedge remains")


## One canvas unit is at least one point on the smallest phone, so 44 means 44.
func _canvas(s: Node) -> void:
	expect(s.get_viewport_rect().size.x <= 375.5, "the canvas is not wider than a 375 pt phone (%d)" % s.get_viewport_rect().size.x)


func _same_choice(s: Node) -> void:
	s.qa_mode("mid")
	var log_was: Array = s.st["log"].duplicate()
	for same in [{"level": s.data["level"], "two": false}, {"n": s.data["n"]}]:
		s.sheets.open_menu()
		s.set_up(same)
		expect(s.st["log"] == log_was and s.sheet_layer.get_child_count() == 0, "choosing what is already chosen keeps the game")


func _gift_survives(s: Node) -> void:
	s.qa_mode("gift")
	var gift: Array = s.gift.duplicate()
	var why: String = s.gift_why
	expect(gift.size() >= 2 and why != "", "there is a gift to keep")
	s._adopt(Save.clean(JSON.parse_string(JSON.stringify(s.data))))
	expect(s.gift == gift and s.gift_why == why, "a restart keeps the marks and the reason")
	s.hint()
	expect(s.gift == gift and s.why_text.contains(why) and s.hint_why != "", "a hint adds its reason and keeps the gift's")
	s.sheets._set_language("de")
	expect(s.gift == gift and s.gift_why != "" and s.gift_why != why, "another language keeps the marks and translates the reason")
	s.sheets._set_language("en")
	s.sheets.close_sheets()
	var safe: Array = R.open_edges(s.st).filter(func(e: int) -> bool: return R.closes(s.st["n"], s.st["drawn"], e).is_empty())
	s.tap_edge(safe[0])
	if s.can_undo():
		s.undo()
		expect(s.gift == gift and s.gift_why == why, "undo brings the marks and the reason back")
	await process_frame


func _marks_stay(s: Node) -> void:
	s.qa_mode("gift")
	var marked: Array = s.trail()
	var closing: Array = R.open_edges(s.st).filter(func(e: int) -> bool: return not R.closes(s.st["n"], s.st["drawn"], e).is_empty())
	s.tap_edge(closing[0])
	expect(s.my_turn() and not marked.is_empty() and s.trail() == marked, "the computer's marks stay until your turn ends")
	await process_frame


func _spoken(s: Node) -> void:
	s.qa_mode("gift")
	var told: String = s.status.accessibility_description
	expect(told.contains("Maud") or told.contains("You"), "field owners are spoken: %s" % told)
	expect(told.contains("Planted since your turn") and told.contains("Left open on purpose"), "so are the computer's hedges and what it left")
	s.hint()
	expect(s.field.fences[s.hint_edge].accessibility_name.begins_with("Hint: "), "the hinted hedge says so")


## Seen on the iOS simulator: planting by touch drew a focus box on the next hedge.
func _touch_focus(s: Node) -> void:
	for keys in [false, true]:
		s.qa_mode("mid")
		await process_frame
		s.using_keys = keys
		var e: int = R.open_edges(s.st)[0]
		s.field.fences[e].grab_focus(not keys)
		s.tap_edge(e)
		var f := root.gui_get_focus_owner()
		expect(f != null and f != s.field.fences[e] and f.has_focus(true) == keys, "the next hedge shows focus only for keyboard players (%s)" % keys)
	s.using_keys = false


func _restore_mid_turn(s: Node) -> void:
	s.qa_mode("mid")
	var backup := Save.backup(s.data)
	s.instant = false
	s.qa_play_moves(1)
	expect(s.busy, "the computer is planting")
	expect(s.adopt_backup(backup), "a backup can be restored meanwhile")
	await create_timer(1.2).timeout
	expect(s.my_turn() and not s.busy, "and the game can be played")
	var before: int = s.st["log"].size()
	s.qa_play_moves(1)
	expect(s.st["log"].size() == before + 1, "a tap plants a hedge")
	s.sheets.close_sheets()
	s.new_game()
	await create_timer(0.1).timeout
	s.instant = true


func _end_under_sheet(s: Node) -> void:
	s.qa_mode("mid")
	while R.open_edges(s.st).size() > 3 and not R.is_over(s.st):
		s.qa_play_moves(1)
	s.sheets.close_sheets()
	s.instant = false
	if not R.is_over(s.st):
		s.sheets.open_languages()
		while not R.is_over(s.st):
			if s.my_turn():
				s.qa_play_moves(1)
			await create_timer(0.1).timeout
		await create_timer(1.2).timeout
		expect(s.sheet_layer.find_child("LanguageSheet", true, false) != null, "an open sheet is not replaced by the result")
		s.sheets.close_and_return()
		await process_frame
	else:
		await create_timer(1.2).timeout
	expect(s.sheet_layer.find_child("ResultSheet", true, false) != null, "the result follows")
	s.instant = true
	s.sheets.open_menu()
	await create_timer(0.2).timeout
	s.new_game()
	expect(root.gui_get_focus_owner() == s.menu_btn, "New game from the menu leaves focus on Menu")
