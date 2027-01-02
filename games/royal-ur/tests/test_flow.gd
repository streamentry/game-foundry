extends "res://tests/harness.gd"
## The game as a player meets it, by real taps: the first-launch coach, two taps to move, whole
## games to the end with app dice and with one's own coins, two people, a saved game resumed
## after a relaunch, a double tap that must not move a piece, and the end sheet whose number
## gives back every throw.

const Dice = preload("res://scripts/dice.gd")
const Coach = preload("res://scripts/coach.gd")


func _snapshot(main: Control) -> String:
	var state: Dictionary = main.flow.state()
	return JSON.stringify([state["pieces"], int(state["turn"]), int(state["throw"]), int(state["throw_index"]),
		int(main.data["game"]["seed"]), str(main.data["game"]["code"])])


func _coach(main: Control) -> void:
	var flow: Node = main.flow
	expect(flow.has_game() and flow.level() == 1 or flow.level() == 0, "a first launch opens straight into a game against the computer")
	expect(main.sheet == null, "with no sheet in the way")
	expect(int(main.data["settings"]["coach"]) == 0, "the coach is on")
	expect(main.screen.status.text == "1 of 3. You are ivory, on the left. Tap Throw.", "step 1 says which pieces are yours and asks for a throw (%s)" % main.screen.status.text)
	expect(main.screen.skip_btn.is_visible_in_tree(), "and can be skipped")
	var code: String = main.screen.code_line.text
	expect(code == "Dice code %s" % str(main.data["game"]["code"]) and code.length() == "Dice code ".length() + 8, "the code is on screen before the first throw (%s)" % code)
	var on_disk: Dictionary = Ledger.load_data()
	expect(int(on_disk["game"]["seed"]) == int(main.data["game"]["seed"]) and str(on_disk["game"]["code"]) == str(main.data["game"]["code"]), "seed and code are saved before the first throw")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var guard := 0
	while flow.phase() != "choose" and guard < 60:
		guard += 1
		if flow.phase() == "throw":
			await tap(main.screen.action)
		else:
			await settle(2)
	expect(flow.phase() == "choose", "a throw led to a move to choose")
	expect(main.screen.status.text == "2 of 3. Tap a gold-ringed piece.", "step 2 asks for a piece (%s)" % main.screen.status.text)
	var from := int(flow.movable()[0])
	await tap(main.screen.board.cell(0, from))
	expect(flow.chosen == from, "the tap chose the piece")
	expect(main.screen.status.text.begins_with("3 of 3. Tap again to move."), "step 3 asks to confirm (%s)" % main.screen.status.text)
	var lands: int = from + flow.pending_throw()
	expect(main.screen.hit_label.text == "" if Rules.is_rosette(lands) else main.screen.hit_label.text.begins_with("Hit next: ") or main.screen.hit_label.text == "This piece leaves the board.",
		"the chance of being hit is shown, and not on a rosette (%s, landing %d)" % [main.screen.hit_label.text, lands])
	var before := _snapshot(main)
	expect(main.screen.board.target == from + flow.pending_throw(), "a ghost shows where it will land")
	await tap(main.screen.board.cell(0, from + flow.pending_throw()))
	expect(_snapshot(main) != before and flow.chosen == -1, "tapping the ghost moves")
	expect(int(main.data["settings"]["coach"]) == Coach.DONE and not main.screen.skip_btn.is_visible_in_tree(), "after the first move the coach is done")


## Checks what the end sheet shows against the recipe, by computing it here.
func _check_end(main: Control, coins: Array, level: int) -> void:
	var state: Dictionary = main.flow.state()
	var history: Array = state["history"]
	expect(main.sheet_kind == "end", "the game's end opens its sheet (%s)" % main.sheet_kind)
	if main.sheet_kind != "end":
		return
	var body: Node = main.sheet.body
	var winner := int(state["winner"])
	expect(main.sheet.heading.text == ("You win!" if level >= 0 and winner == 0 else "%s wins." % ["Computer" if level >= 0 else "Stone", "Computer" if level >= 0 else "Ivory"][1 if winner == 0 else 0]), "the winner is named (%s)" % main.sheet.heading.text)
	var counts: Array = [[0, 0, 0, 0, 0], [0, 0, 0, 0, 0]]
	for entry: Dictionary in history:
		counts[int(entry["side"])][int(entry["throw"])] += 1
	for side in 2:
		for total in 5:
			var cell := body.find_child("Game%d_%d" % [side, total], true, false) as Label
			expect(cell != null and cell.text == str(counts[side][total]), "this game's count of %d for side %d is %d" % [total, side, counts[side][total]])
	if bool(coins[0]) and bool(coins[1]):
		expect(body.find_child("Number", true, false) == null and body.find_child("Throws", true, false) == null, "with coins only there is no dice number")
		return
	var number := int((body.find_child("Number", true, false) as Label).text)
	expect(number == int(main.data["game"]["seed"]), "the number behind the code is shown")
	expect((body.find_child("EndCode", true, false) as Label).text == "Dice code %s" % ("ur-seed:%d" % number).sha256_text().left(8), "and it gives the code that was on screen")
	var wrong := 0
	var listed := 0
	for i in history.size():
		var said := body.find_child("Throw%d" % i, true, false)
		if said == null:
			continue
		listed += 1
		var words: String = (said.get_node("Said") as Label).text
		var hand := words.ends_with(" *")
		var value := int(words.get_slice(": ", 1))
		var side := int(history[i]["side"])
		if hand != bool(coins[side]) or value != int(history[i]["throw"]) or int(words.get_slice(":", 0)) != i:
			wrong += 1
		if not hand:
			var byte := int(("ur:%d:%d" % [number, i]).sha256_buffer()[0]) & 15
			var ones := (byte & 1) + ((byte >> 1) & 1) + ((byte >> 2) & 1) + ((byte >> 3) & 1)
			if ones != value:
				wrong += 1
	expect(listed == history.size() and wrong == 0, "every throw is listed and follows from the number (%d of %d, %d wrong)" % [listed, history.size(), wrong])
	await tap(body.find_child("CopyButton", true, false))
	var lines: PackedStringArray = copied[-1].split("\n") if copied.size() > 0 else PackedStringArray()
	var whole := lines.size() == history.size() + 3
	if whole:
		whole = lines[0] == "dice code %s" % str(main.data["game"]["code"]) and lines[1] == "number %d" % number \
			and lines[2].contains("SHA-256(\"ur-seed:%d\")" % number) and lines[2].contains("SHA-256(\"ur:%d:N\")" % number)
		for i in history.size():
			var side := int(history[i]["side"])
			var want := "%d: %d %s%s" % [i, int(history[i]["throw"]), "ivory" if side == 0 else "stone", " (by hand)" if bool(coins[side]) else ""]
			whole = whole and lines[i + 3] == want
	expect(whole, "Copy puts the code, the number, the recipe and every throw with its side on the clipboard")


func run() -> void:
	label = "test_flow"
	watchdog_s = 600.0
	fresh()
	var main := await launch(Vector2i(375, 667))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	await _coach(main)

	# The rest of that game, by taps, to its end.
	var turns := await play_out(main, rng)
	expect(main.flow.winner() >= 0, "a whole game with app dice ends (%d actions)" % turns)
	expect(int(main.data["completed"]) == 1, "it is counted once (%d)" % int(main.data["completed"]))
	var level: int = main.flow.level()
	var won: Array = main.data["record"]["won"]
	var lost: Array = main.data["record"]["lost"]
	expect(int(won[level]) + int(lost[level]) == 1, "and in the record of its computer player")
	expect(main.review.completions() == 1, "the review gate counted it")
	await settle(4)
	await _check_end(main, [false, false], level)
	# Closed by mistake, the summary is still one tap away, and the button never starts a game.
	await tap(main.sheet.close_btn)
	var finished := int(main.data["game"]["seed"])
	expect(main.sheet == null and main.screen.action.text == "See the result" and not main.screen.hint_btn.is_visible_in_tree(), "a finished game's one button shows the result (%s)" % main.screen.action.text)
	await tap(main.screen.action)
	expect(main.sheet_kind == "end" and int(main.data["game"]["seed"]) == finished, "it opens the result and starts nothing")

	# Play again: the other side starts.
	var old_seed := int(main.data["game"]["seed"])
	await tap(main.sheet.body.find_child("AgainButton", true, false))
	expect(main.sheet == null and main.flow.winner() < 0, "Play again starts a new game")
	expect(int(main.data["game"]["seed"]) != old_seed, "with a new number")
	var old_code: String = Dice.code(old_seed)
	expect(int(main.data["previous"].get("seed", -1)) == old_seed and str(main.data["previous"].get("code", "")) == old_code, "the finished game's number is remembered")
	main.open_sheet("about")
	await settle(3)
	var shown_number := main.sheet.body.find_child("PreviousNumber", true, false) as Label
	var shown_code := main.sheet.body.find_child("PreviousCode", true, false) as Label
	expect(shown_number != null and shown_number.text == str(old_seed) and shown_code.text == "Dice code %s" % old_code, "and shown in About the dice")
	main.close_sheet()
	main.close_sheet()
	await settle(3)
	await settle(6)
	var history: Array = main.flow.state()["history"]
	expect(history.size() > 0 and int(history[0]["side"]) == 1, "and this time the computer throws first")

	# Own coins for both sides, five pieces, from the Home sheet.
	await tap(main.screen.home_btn)
	expect(main.sheet_kind == "home", "the Home button opens Home")
	for name in ["Coins0", "Coins1", "Pieces5", "Level0"]:
		await tap(main.sheet.body.find_child(name, true, false))
	var start := main.sheet.footer.find_child("StartButton", true, false) as Button
	var running: String = main.data["game"]["code"]
	await tap(start)
	if main.sheet != null:
		expect(start.text == "Tap again to end this game" and str(main.data["game"]["code"]) == running, "a game in progress takes a second tap to end")
		await tap(start)
	expect(main.sheet == null and main.flow.uses_coins(0) and main.flow.uses_coins(1) and (main.flow.state()["pieces"][0] as Array).size() == 5, "a new game with coins and five pieces")
	expect(main.screen.code_line.text == "Your own coins" and main.screen.value_row.is_visible_in_tree(), "the five number buttons take the place of the dice")
	var hand_before: int = 0
	for side in 2:
		for n in main.data["counts"]["hand"][side]:
			hand_before += int(n)
	var completed := int(main.data["completed"])
	turns = await play_out(main, rng)
	expect(main.flow.winner() >= 0, "a whole game with own coins ends (%d actions)" % turns)
	var hand_after := 0
	for side in 2:
		for n in main.data["counts"]["hand"][side]:
			hand_after += int(n)
	expect(hand_after - hand_before == (main.flow.state()["history"] as Array).size(), "every tapped number is counted as thrown by hand")
	expect(int(main.data["completed"]) == completed + 1, "the game is counted")
	await settle(4)
	await _check_end(main, [true, true], 0)

	# Two people on one phone, the second with coins.
	await tap(main.sheet.body.find_child("MenuButton", true, false))
	for name in ["TwoPeople", "App0", "Coins1", "Pieces5"]:
		await tap(main.sheet.body.find_child(name, true, false))
	await tap(main.sheet.footer.find_child("StartButton", true, false))
	expect(main.flow.level() == -1 and not main.flow.computer_to_act(), "two people: the computer plays no side")
	turns = await play_out(main, rng)
	expect(main.flow.winner() >= 0, "a whole game of two people ends (%d actions)" % turns)
	await settle(4)
	await _check_end(main, [false, true], -1)

	# A game saved in the middle comes back as it was.
	await tap(main.sheet.body.find_child("MenuButton", true, false))
	for name in ["Level2", "App0", "App1", "Pieces7"]:
		await tap(main.sheet.body.find_child(name, true, false))
	await tap(main.sheet.footer.find_child("StartButton", true, false))
	var guard := 0
	while guard < 200 and not (main.flow.phase() == "choose" and (main.flow.state()["history"] as Array).size() > 8):
		guard += 1
		if main.flow.phase() == "wait":
			await settle(1)
		else:
			await person_turn(main, rng)
	expect(main.flow.phase() == "choose", "stopped with a throw to use")
	var kept := _snapshot(main)
	var dropped := int(main.data["previous"].get("seed", -1))
	main.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await quit_scene(main)
	main = await launch(Vector2i(375, 667))
	expect(main.flow.has_game() and _snapshot(main) == kept, "after a relaunch the board, turn, throw, number and code are the same")
	expect(main.flow.phase() == "choose" and main.screen.board.movable.size() > 0, "and the same move is waiting")
	expect(int(main.data["previous"].get("seed", -1)) == dropped and dropped >= 0, "with the number of the game before")
	# A game left unfinished is not hidden either.
	var abandoned := int(main.data["game"]["seed"])
	var on_table: Dictionary = main.data.duplicate(true)
	main.new_game()
	await settle(3)
	expect(int(main.data["previous"]["seed"]) == abandoned and str(Ledger.load_data()["previous"]["code"]) == Dice.code(abandoned), "an abandoned game's number is kept and saved")
	var blank := Ledger.blank()
	Ledger.start_game(blank, 0, [false, false])
	var played: Dictionary = blank["game"]
	Ledger.throw_dice(blank)
	Ledger.start_game(blank, 0, [false, false])
	Ledger.start_game(blank, 0, [false, false])
	expect(int(blank["previous"]["seed"]) == int(played["seed"]), "a game with no throw does not push it out")
	main.data["game"] = on_table["game"]
	main.flow.resume()
	main.screen.render()
	await settle(3)
	expect(main.screen.total.text == str(main.flow.pending_throw()), "with the same dice")
	var index := (main.flow.state()["history"] as Array).size()
	await person_turn(main, rng)
	var guard2 := 0
	while main.flow.phase() == "wait" and guard2 < 20:
		guard2 += 1
		await settle(1)
	await person_turn(main, rng)
	var after: Array = main.flow.state()["history"]
	expect(after.size() > index and int(after[index]["throw"]) == Dice.throw_at(int(main.data["game"]["seed"]), index), "the next app throw is the one the number fixed")

	# A double tap does not move, quick or slow; a tap a moment later does. Hint never stands
	# where Throw stood.
	await quit_scene(main)
	fresh()
	main = await launch(Vector2i(375, 667), false)
	main.flow.pace = 0.0
	main._coach_done(true)
	main.set_setting("reduce_motion", true)
	await create_timer(0.55).timeout
	guard = 0
	while main.flow.phase() != "choose" and guard < 60:
		guard += 1
		if main.flow.phase() == "throw":
			var where: Vector2 = main.screen.action.get_global_rect().get_center()
			touch(where)
			await create_timer(0.35).timeout
			touch(where)
		await create_timer(0.55).timeout
	expect(main.flow.phase() == "choose" and main.flow.chosen == -1 and main.flow.last_hint.is_empty(), "a slow double tap on Throw does nothing more")
	expect(main.screen.hint_btn.is_visible_in_tree() and not main.screen.hint_btn.get_global_rect().intersects(main.screen.action.get_global_rect()), "Hint stands apart from where Throw was")
	var piece := int(main.flow.movable()[0])
	var at: Vector2 = main.screen.board.cell(0, piece).get_global_rect().get_center()
	var untouched := _snapshot(main)
	touch(at)
	await process_frame
	touch(at)
	await settle(2)
	expect(main.flow.chosen == piece and _snapshot(main) == untouched, "a double tap on a piece chooses it and does not move it")
	await create_timer(0.3).timeout
	touch(at)
	await settle(2)
	expect(_snapshot(main) == untouched, "nor does a second tap a third of a second later")
	await create_timer(0.3).timeout
	touch(at)
	await settle(2)
	expect(_snapshot(main) != untouched, "a tap after that moves it")

	# After a win, presses wait a second, and the button only shows the result.
	await create_timer(0.55).timeout
	main.qa_mode("over")
	main.close_sheet()
	main.flow.held = false
	main.flow.pace = 1.0
	main._on_finished()
	await create_timer(0.7).timeout
	expect(main.shield.visible, "0.7 s after the win presses still wait")
	var press: Vector2 = main.screen.action.get_global_rect().get_center()
	var game_number := int(main.data["game"]["seed"])
	touch(press)
	await settle(2)
	expect(int(main.data["game"]["seed"]) == game_number and main.flow.winner() >= 0 and main.sheet == null, "a tap there does nothing yet")
	await create_timer(0.5).timeout
	expect(not main.shield.visible, "after a second they count again")
	touch(press)
	await settle(2)
	expect(main.sheet_kind == "end" and int(main.data["game"]["seed"]) == game_number, "and the button shows the result, starting nothing (%s)" % main.sheet_kind)

	# The computer's move is marked on the board until the person throws or chooses.
	await quit_scene(main)
	fresh()
	main = await launch(Vector2i(375, 667))
	await visit(main, "trail")
	expect(main.flow.trail().size() >= 1 and main.screen.board.trail == main.flow.trail(), "the computer's last move is framed (%s)" % str(main.flow.trail()))
	var last: Dictionary = (main.flow.state()["history"] as Array)[-1]
	expect(main.flow.trail()[-1] == [int(last["from"]), int(last["to"])], "from the square it left to the square it reached")
	main.flow.held = false
	main.flow.throw_app()
	await settle(2)
	expect(int((main.flow.state()["history"] as Array)[-1]["side"]) == 0 and main.screen.board.trail.is_empty(), "and the frames go when the person throws")

	# A computer win sounds like a page turned, not a fanfare.
	for winner: int in [0, 1]:
		main.qa_mode("over")
		main.close_sheet()
		main.flow.state()["winner"] = winner
		main.flow.saving = true
		Feedback._last_ms.clear()
		await create_timer(0.1).timeout
		main._on_finished()
		expect(Feedback._last_ms.has("solve" if winner == 0 else "page") and not Feedback._last_ms.has("page" if winner == 0 else "solve"),
			"%s wins: %s" % ["the person" if winner == 0 else "the computer", "the fanfare" if winner == 0 else "a quieter sound"])
		main.flow.saving = false
	main.qa_mode("end")
	await settle(3)
	expect(int(main.flow.winner()) == 0 and main.sheet.heading.text == "You win!", "the capture of the end shows the person winning")

	# The coach can be skipped, and the choice is kept.
	await quit_scene(main)
	fresh()
	main = await launch()
	await tap(main.screen.skip_btn)
	expect(not main.screen.skip_btn.is_visible_in_tree() and main.screen.status.text == "Your throw.", "Skip ends the coach (%s)" % main.screen.status.text)
	main.set_setting("larger_text", true)
	main.set_setting("hit_chance", false)
	await quit_scene(main)
	main = await launch()
	expect(int(main.data["settings"]["coach"]) == Coach.DONE and bool(main.data["settings"]["larger_text"]) and not bool(main.data["settings"]["hit_chance"]), "the coach and the settings stay as left")
	expect(Display.large_text, "and Larger text is applied again")
	guard = 0
	while main.flow.phase() != "choose" and guard < 60:
		guard += 1
		if main.flow.phase() == "throw":
			await tap(main.screen.action)
		else:
			await settle(2)
	await tap(main.screen.board.cell(0, int(main.flow.movable()[0])))
	expect(main.screen.hit_label.text == "" or main.screen.hit_label.text == "This piece leaves the board.", "with the hit chance switched off none is shown (%s)" % main.screen.hit_label.text)
	await quit_scene(main)
	fresh()
