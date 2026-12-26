extends SceneTree
## Drawing by choice, honest blocked tables and a computer that cannot peek (1.1.0).
## Low reviews of the leading Crazy Eights apps ask for the first ("The game doesn't let you
## draw even if you don't want to play a card") and doubt the last. The middle one was our own
## fault: with "Draw one card, then pass", two misses in a row ended 423 of 1,000 two-player
## hands as blocked while the stock still had cards.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SAVES := ["user://crazy_eights_v1.json", "user://crazy_eights_v1.json.tmp", "user://foundry_review_gate.json"]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(120.0).timeout.connect(func() -> void:
		push_error("FAIL: free draw watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in SAVES:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func c(code: String) -> int:
	return R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))


func _run() -> void:
	_clean()
	_rules()
	_blocked()
	_no_peeking()
	await _table()
	_clean()
	print("test_free_draw: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)


func _holding(draw_one: bool, choice: bool) -> Dictionary:
	var number := 1
	while true:
		var st: Dictionary = R.deal(number, 2, draw_one, false, choice)
		if not R.legal_plays(st, 0).is_empty() and int(st["turn"]) == 0:
			return st
		number += 2
	return {}


func _rules() -> void:
	expect(not R.can_draw(_holding(false, false), 0), "with the switch off a playable card must be played")
	var st := _holding(false, true)
	expect(R.can_draw(st, 0) and not R.must_draw(st, 0) and not R.can_pass(st, 0), "you may draw with a playable card, need not, and may not just pass")
	var d := R.draw(st, 0)
	expect((d["hands"][0] as Array).size() == 6 and int(d["turn"]) == 0 and R.valid(d), "the card joins your hand and it is still your turn")
	expect(R.valid(R.normalised(JSON.parse_string(JSON.stringify(d)))) and R.can_draw(R.normalised(JSON.parse_string(JSON.stringify(d))), 0), "the choice survives a save")
	var dry := R.copy(st)
	dry["discard"] = (dry["stock"] as Array) + (dry["discard"] as Array)
	dry["stock"] = []
	expect(not R.can_draw(dry, 0) and not R.can_pass(dry, 0), "a choice draw never reshuffles the pile")
	var one := R.draw(_holding(true, true), 0)
	expect(not R.can_draw(one, 0) and R.can_pass(one, 0) and not R.legal_plays(one, 0).is_empty(), "draw-one: after the draw you may play or pass")
	expect(int(R.pass_turn(one, 0)["turn"]) == 1, "and passing moves the turn on")


## A hand is blocked only when a whole round went by in which nobody could play or draw.
func _blocked() -> void:
	for np in [2, 3, 4]:
		var false_blocks := 0
		var unfinished := 0
		for n in range(1, 401):
			var st: Dictionary = R.deal(n, np, true, false, true)
			var guard := 0
			while st["phase"] != "over" and guard < 4000:
				guard += 1
				var who := int(st["turn"])
				if st["phase"] == "suit":
					st = R.choose_suit(st, who, AI.choose_suit(st, who))
				elif R.must_draw(st, who):
					st = R.draw(st, who)
				elif AI.choose_play(st, who) >= 0:
					st = R.play(st, who, AI.choose_play(st, who))
				else:
					st = R.pass_turn(st, who)
			unfinished += 1 if st["phase"] != "over" else 0
			if st["result"].get("kind", "") == "blocked" and int(st["reshuffles"]) < R.MAX_RESHUFFLES and not (st["stock"] as Array).is_empty():
				false_blocks += 1
		expect(false_blocks == 0 and unfinished == 0, "%d players, draw one: %d of 400 hands called blocked with cards to draw, %d unfinished" % [np, false_blocks, unfinished])


## Whatever is hidden (your hand, the other seats, the stock) is shuffled among itself: the
## computer must still make the same play and name the same suit.
func _no_peeking() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 88
	var asked := 0
	var changed := 0
	for n in range(1, 301):
		var st: Dictionary = R.deal(n, 3, false, true, true)
		var guard := 0
		while st["phase"] != "over" and guard < 60:
			guard += 1
			var who := int(st["turn"])
			var other := R.copy(st)
			var hidden: Array = []
			for p in 3:
				if p != who:
					hidden.append_array(other["hands"][p])
			hidden.append_array(other["stock"])
			for i in range(hidden.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t = hidden[i]
				hidden[i] = hidden[j]
				hidden[j] = t
			for p in 3:
				if p != who:
					var k: int = (other["hands"][p] as Array).size()
					other["hands"][p] = hidden.slice(0, k)
					hidden = hidden.slice(k)
			other["stock"] = hidden
			asked += 1
			if st["phase"] == "suit":
				changed += 1 if AI.choose_suit(st, who) != AI.choose_suit(other, who) else 0
				st = R.choose_suit(st, who, AI.choose_suit(st, who))
				continue
			changed += 1 if AI.choose_play(st, who) != AI.choose_play(other, who) else 0
			if R.must_draw(st, who):
				st = R.draw(st, who)
			elif AI.choose_play(st, who) >= 0:
				st = R.play(st, who, AI.choose_play(st, who))
			else:
				st = R.pass_turn(st, who)
	expect(asked > 3000 and changed == 0, "%d of %d computer choices changed when hidden cards moved" % [changed, asked])


## The stock is empty, the pile can be shuffled back and nothing fits: drawing is the only move,
## so the stock must still be there to tap. Until 1.1.0 it vanished and the game was stuck.
func _empty_stock(scene: Node) -> void:
	scene.qa_table("4S 9C KS", ["3H 5D 9S 7C"], "6H")
	var top: int = R.top(scene.st)
	scene.st["discard"] = (scene.st["stock"] as Array) + [top]
	scene.st["stock"] = []
	scene.render()
	expect(R.must_draw(scene.st, 0) and not scene.key_btn.visible, "the fixture leaves drawing as the only move")
	var stock: Button = scene.board.stock_card
	expect(stock.is_visible_in_tree() and not stock.disabled, "an empty stock that can be refilled stays on the table")
	stock.pressed.emit()
	expect((scene.st["hands"][0] as Array).size() == 4 and not (scene.st["stock"] as Array).is_empty(), "tapping it shuffles the pile back and draws")


## A house rule changed in the middle of a turn leaves no advice from the old rule behind.
func _switch_mid_turn(scene: Node) -> void:
	scene.set_draw_one(true)
	scene.qa_table("4S 9C KS", ["3H 5D 9S 7C"], "6H")
	scene.st["stock"] = (scene.st["stock"] as Array).filter(func(x: int) -> bool: return x != c("2S")) + [c("2S")]
	scene.tap_stock()
	scene.hint()
	expect(scene.hint_kind == "pass" and scene.key_btn.visible, "one card drawn, nothing fits: the hint says pass")
	scene.set_draw_one(false)
	expect(not scene.key_btn.visible and scene.status.text == "No match. Tap the stock to draw." and scene.why_text == "", "switching to draw-until clears it: %s" % scene.status.text)


func _table() -> void:
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	expect(scene.draw_any, "drawing by choice is on for everyone, also after an update")
	scene.qa_mode("saveeight")
	expect(scene.status.text == "Play the 8, or draw to save it.", "the table offers the choice when only an 8 fits: %s" % scene.status.text)
	expect(scene.board.stock_card.accessibility_name.contains("Tap to draw"), "a screen reader hears that the stock is open")
	scene.hint()
	expect(scene.hint_kind == "card" and scene.why_text.contains("draw"), "the hint plays the 8 and mentions the other way: %s" % scene.why_text)
	var held: int = (scene.st["hands"][0] as Array).size()
	scene.tap_stock()
	expect((scene.st["hands"][0] as Array).size() == held + 1 and scene.my_turn(), "one tap on the stock draws")
	scene.undo()
	expect((scene.st["hands"][0] as Array).size() == held, "and Undo takes it back")
	scene.set_draw_any(false)
	scene.tap_stock()
	expect((scene.st["hands"][0] as Array).size() == held and scene.status.text == "You have a card to play.", "with the switch off the old rule holds")
	scene.persist()
	expect(scene.read_data().get("draw_any") == false, "the switch is saved")
	scene.set_draw_any(true)
	_empty_stock(scene)
	_switch_mid_turn(scene)
	scene.set_draw_one(true)
	scene.qa_mode("saveeight")
	scene.tap_stock()
	expect(scene.key_btn.visible and scene.key_btn.text == "Pass" and scene.status.text == "Play a card or pass.", "draw-one: Pass appears after the draw: %s" % scene.status.text)
	scene.tap_stock()
	expect(scene.status.text == "You already drew. Play or pass.", "a second draw is refused with the reason: %s" % scene.status.text)
	var opened: Array = []
	scene.sheets.open_url = func(u: String) -> void: opened.append(u)
	scene.sheets.open_menu()
	await process_frame
	expect(scene.sheet_layer.find_child("DrawAnyToggle", true, false) != null, "the menu has the switch")
	for b in scene.sheet_layer.find_children("*", "CheckButton", true, false):
		for state in ["font_color", "font_pressed_color", "font_hover_color", "font_hover_pressed_color", "font_focus_color"]:
			var ink: Color = (b as Control).get_theme_color(state)
			expect(ink.get_luminance() < 0.2, "%s stays dark on the light sheet (%s)" % [(b as CheckButton).text, state])
	for pair in [["PrivacyButton", "https://runlumi.app/games/privacy/"], ["SupportButton", "https://runlumi.app/games/crazy-eights-table/"]]:
		var b := scene.sheet_layer.find_child(pair[0], true, false) as Button
		expect(b != null and b.size.y >= 44.0, "%s is in the menu" % pair[0])
		if b != null:
			b.pressed.emit()
			expect(opened.has(pair[1]), "%s opens %s" % pair)
	scene.queue_free()
	await process_frame
