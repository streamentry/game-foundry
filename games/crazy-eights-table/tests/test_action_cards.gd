extends SceneTree
## House rule "Action cards": a 2 makes the next player draw two and miss a turn, a queen
## skips the next player, an ace reverses the direction (a skip with two players).
## Unit checks on built tables, old saves without the new keys, computer-vs-computer
## hands with the rule on (52 cards intact, every hand ends, no seat wins too often),
## hint legality with the rule on, and the board arrow and menu switch in the scene.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 300
const MAX_TURNS := 400
const MAX_SHARE := 0.70
const MAX_WHY_WORDS := 16
const STATUS_MAX := 10
const SAVE := "user://crazy_eights_v1.json"

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_unit()
	_saves()
	for n in [2, 3, 4]:
		_simulate(n)
	_scene.call_deferred()


func _done() -> void:
	print("test_action_cards: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func c(rank_code: String, suit_i: int) -> int:
	return suit_i * 13 + R.RANKS.find(rank_code)


## A table with these hands and top card; every other card goes to the stock in order.
func _table(hands: Array, top: int, actions: bool = true, stock_size: int = -1) -> Dictionary:
	var st := R.deal(1, hands.size(), false, actions)
	var used := {top: true}
	for h in hands:
		for x in h:
			used[x] = true
	var stock: Array = []
	var pile: Array = []
	for x in 52:
		if not used.has(x):
			stock.append(x)
	if stock_size >= 0:
		pile = stock.slice(stock_size)
		stock = stock.slice(0, stock_size)
	var hs: Array = []
	for h in hands:
		hs.append((h as Array).duplicate())
	st["hands"] = hs
	st["stock"] = stock
	st["discard"] = pile + [top]
	st["turn"] = 0
	st["suit"] = R.suit(top)
	st["dir"] = 1
	st["phase"] = "play"
	expect(R.valid(st), "built table is valid")
	return st


func _unit() -> void:
	var filler := [c("5", 0), c("6", 1), c("9", 2)]
	# Two: next player draws two and misses a turn.
	var st := _table([[c("2", 0)] + filler, [c("3", 3), c("4", 3)], [c("K", 3), c("J", 3)]], c("7", 0))
	var after := R.play(st, 0, c("2", 0))
	expect((after["hands"][1] as Array).size() == 4, "a 2 gives the next player two cards")
	expect(int(after["turn"]) == 2, "a 2 makes the next player miss the turn")
	expect((after["stock"] as Array).size() == (st["stock"] as Array).size() - 2, "the two cards come from the stock")
	# Queen: skip.
	st = _table([[c("Q", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 0))
	after = R.play(st, 0, c("Q", 0))
	expect(int(after["turn"]) == 2 and (after["hands"][1] as Array).size() == 1, "a queen skips the next player")
	# Ace: reverse with three players.
	st = _table([[c("A", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 0))
	after = R.play(st, 0, c("A", 0))
	expect(int(after["dir"]) == -1 and int(after["turn"]) == 2, "an ace turns play around")
	expect(R.next_seat(after, 2) == 1, "after a reverse, play goes 2 then 1")
	# Ace with two players: a skip.
	st = _table([[c("A", 0)] + filler, [c("3", 3)]], c("7", 0))
	after = R.play(st, 0, c("A", 0))
	expect(int(after["turn"]) == 0 and int(after["dir"]) == 1, "with one opponent an ace is a skip")
	# Two with two players: you play again after they draw.
	st = _table([[c("2", 0)] + filler, [c("3", 3)]], c("7", 0))
	after = R.play(st, 0, c("2", 0))
	expect(int(after["turn"]) == 0 and (after["hands"][1] as Array).size() == 3, "two players: a 2 gives them two cards and you go again")
	# Rule off: no effect.
	st = _table([[c("2", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 0), false)
	after = R.play(st, 0, c("2", 0))
	expect(int(after["turn"]) == 1 and (after["hands"][1] as Array).size() == 1, "with the rule off a 2 is a plain card")
	expect(R.action_of(st, c("Q", 0)) == "", "action_of is empty with the rule off")
	# Going out on an action card ends the hand at once.
	st = _table([[c("2", 0)], [c("3", 3)], [c("K", 3)]], c("7", 0))
	after = R.play(st, 0, c("2", 0))
	expect(after["phase"] == "over" and (after["hands"][1] as Array).size() == 1, "going out on a 2 ends the hand; nobody draws")
	# A short stock: draw what there is, refilling from the pile.
	st = _table([[c("2", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 0), true, 1)
	after = R.play(st, 0, c("2", 0))
	expect((after["hands"][1] as Array).size() == 3, "a 2 refills the stock from the pile when it runs out")
	expect(_cards_ok(after), "52 cards after a refill")
	# Nothing to draw at all.
	var lone := _table([[c("2", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 0), true, 0)
	lone["discard"] = [c("7", 0)]
	var rest: Array = []
	for x in 52:
		if not (x in lone["hands"][0] or x in lone["hands"][1] or x in lone["hands"][2] or x == c("7", 0)):
			rest.append(x)
	lone["hands"][2] = (lone["hands"][2] as Array) + rest
	expect(R.valid(lone), "table with no stock and a one-card pile is valid")
	after = R.play(lone, 0, c("2", 0))
	expect(int(after["turn"]) == 2 and (after["hands"][1] as Array).size() == 2, "a 2 with an empty stock: the card under it is the only draw, and the player is still skipped")
	expect(_cards_ok(after) and R.valid(after), "52 cards after a short draw-two")
	# An 8 is never an action card.
	st = _table([[c("8", 0)] + filler, [c("3", 3)], [c("K", 3)]], c("7", 1))
	expect(R.action_of(st, c("8", 0)) == "", "an 8 has no action")


func _saves() -> void:
	var st := R.deal(5, 3)
	var old: Dictionary = st.duplicate(true)
	old.erase("actions")
	old.erase("dir")
	expect(R.valid(old), "a 1.0.1 save without actions/dir is valid")
	var norm := R.normalised(old)
	expect(norm["actions"] == false and int(norm["dir"]) == 1, "old saves load with the rule off and play clockwise")
	var bad: Dictionary = st.duplicate(true)
	bad["dir"] = 2
	expect(not R.valid(bad), "dir other than 1 or -1 is refused")
	bad = st.duplicate(true)
	bad["actions"] = "yes"
	expect(not R.valid(bad), "a non-bool actions flag is refused")
	var on := R.deal(5, 3, false, true)
	on["dir"] = -1
	var back := R.normalised(JSON.parse_string(JSON.stringify(on)))
	expect(R.valid(back) and back["actions"] == true and int(back["dir"]) == -1, "actions and direction survive a JSON round trip")


func _cards_ok(st: Dictionary) -> bool:
	var seen := {}
	var groups: Array = (st["hands"] as Array).duplicate()
	groups.append(st["stock"])
	groups.append(st["discard"])
	for g in groups:
		for x in g:
			if seen.has(int(x)):
				return false
			seen[int(x)] = true
	return seen.size() == 52


func _simulate(n: int) -> void:
	var wins: Array = []
	for p in n:
		wins.append(0)
	var unfinished := 0
	var actions_seen := 0
	var hints := 0
	var longest := 0
	var cards_ok := true
	var valid_ok := true
	var hints_ok := true
	for number in range(1, HANDS + 1):
		var st := R.deal(number, n, false, true)
		var turns := 0
		while st["phase"] != "over" and turns < MAX_TURNS:
			turns += 1
			var who: int = st["turn"]
			if who == 0 and R.legal_plays(st, 0).size() > 0:
				var h := AI.hint(st, 0)
				hints += 1
				var words: int = str(h["why"]).split(" ", false).size()
				longest = maxi(longest, words)
				hints_ok = hints_ok and h["kind"] == "card" and R.can_play(st, 0, int(h["card"])) and words <= MAX_WHY_WORDS
			while R.can_draw(st, who):
				st = R.draw(st, who)
			var card: int = AI.choose_play(st, who)
			if card >= 0:
				if R.action_of(st, card) != "":
					actions_seen += 1
				st = R.play(st, who, card)
				if st["phase"] == "suit":
					st = R.choose_suit(st, who, AI.choose_suit(st, who))
			else:
				st = R.pass_turn(st, who)
			cards_ok = cards_ok and _cards_ok(st)
			valid_ok = valid_ok and R.valid(st)
		if st["phase"] != "over":
			unfinished += 1
			continue
		var winner := int(st["result"]["winner"])
		wins[winner] = int(wins[winner]) + 1
	expect(unfinished == 0, "%d players: every hand with action cards ends within %d turns (%d did not)" % [n, MAX_TURNS, unfinished])
	expect(cards_ok, "%d players: 52 unique cards after every step" % n)
	expect(valid_ok, "%d players: the table stays valid after every step" % n)
	expect(hints_ok, "%d players: every hint names a legal card with a reason of at most %d words" % [n, MAX_WHY_WORDS])
	expect(actions_seen > HANDS, "%d players: action cards were played (%d)" % [n, actions_seen])
	var worst := 0.0
	for p in n:
		worst = maxf(worst, float(wins[p]) / float(HANDS))
	expect(worst <= MAX_SHARE, "%d players: no seat wins more than %.0f%% (%.1f%%)" % [n, MAX_SHARE * 100.0, worst * 100.0])
	print("players=%d action plays=%d hints=%d longest_why=%d wins=%s" % [n, actions_seen, hints, longest, str(wins)])


func _scene() -> void:
	var p := ProjectSettings.globalize_path(SAVE)
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(p)
	root.size = Vector2i(375, 667)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	scene.set_opponents(2)
	scene.set_actions(true)
	for i in 3:
		await process_frame
	expect(scene.st["actions"] == true, "the switch turns the rule on for the hand in play")
	expect(scene.board.dir_glyph.visible, "three players: the direction arrow shows")
	expect(scene.board.dir_glyph.accessibility_name == "Play goes clockwise", "the arrow has an accessible name")
	var r: Rect2 = scene.board.dir_glyph.get_global_rect()
	var vis: Rect2 = scene.board.root.get_global_rect()
	var table_r: Rect2 = scene.board.table_panel.get_global_rect()
	var count_r: Rect2 = scene.board.stock_count.get_global_rect()
	var stock_r: Rect2 = scene.board.stock_card.get_global_rect()
	expect(vis.encloses(r), "the arrow sits inside the board at 375x667 (%s in %s)" % [r, vis])
	expect(table_r.encloses(r), "the arrow sits inside the table (%s in %s)" % [r, table_r])
	expect(not r.intersects(count_r) and not r.intersects(stock_r), "the arrow covers neither the stock nor its count")
	scene.st["dir"] = -1
	scene.render()
	await process_frame
	expect(scene.board.dir_glyph.accessibility_name == "Play goes counter-clockwise", "a reverse flips the arrow")
	scene.set_actions(false)
	await process_frame
	expect(not scene.board.dir_glyph.visible and int(scene.st["dir"]) == 1, "turning the rule off hides the arrow and resets the direction")
	scene.set_actions(true)
	# Play a few hands through the scene and keep the status line within budget.
	var worst := 0
	for k in 40:
		if scene.st["phase"] == "over":
			scene.next_hand()
		elif int(scene.st["turn"]) == 0 and scene.st["phase"] == "play":
			var h: Dictionary = AI.hint(scene.st, 0)
			if h["kind"] == "card":
				scene.tap_card(int(h["card"]))
			elif h["kind"] == "stock":
				scene.tap_stock()
			else:
				scene.pass_turn()
		elif scene.st["phase"] == "suit":
			scene.choose_suit(0)
		await process_frame
		worst = maxi(worst, scene.status.text.split(" ", false).size())
	expect(worst <= STATUS_MAX, "status line stays within %d words with action cards (%d)" % [STATUS_MAX, worst])
	scene.set_opponents(1)
	await process_frame
	expect(not scene.board.dir_glyph.visible, "one opponent: no direction arrow (an ace is a skip)")
	scene.sheets.open_menu()
	await process_frame
	var sw: Node = scene.sheet_layer.find_child("ActionCardsToggle", true, false)
	expect(sw != null and (sw as CheckButton).button_pressed, "the menu has an Action cards switch, on")
	scene.sheets.close_sheets()
	scene.queue_free()
	_done()
