extends "res://tests/harness.gd"
## Android's Back button. Android 16 reports one press twice within a frame: that must never
## take two steps. Each press takes one: an open sheet closes to the one above it or to the
## table; on the table the game is saved and left. Presses during the computer's turn leave the
## game whole.

var left := 0


## One press of Back as the system reports it: `reports` notifications, `apart` frames apart.
func _press(main: Control, reports: int = 2, apart: int = 0) -> void:
	for i in reports:
		main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
		for f in apart:
			await process_frame
	await settle(4)


func _where(main: Control) -> String:
	return main.sheet_kind if main.sheet != null else "table"


## The state of the game on the table, as text.
func _board(main: Control) -> String:
	return JSON.stringify(main.flow.state())


func run() -> void:
	label = "test_back_key"
	watchdog_s = 300.0
	fresh()
	var main := await launch()
	main.quit_app = func() -> void: left += 1

	# Each sheet, one step for one press however it is reported.
	for pair: Array in [["help", "table"], ["home", "table"], ["settings", "home"], ["language", "settings"], ["record", "home"], ["about", "home"], ["end", "table"]]:
		for how: Array in [[1, 0], [2, 0], [2, 1]]:
			if pair[0] == "end":
				await visit(main, "end")
			else:
				main.open_sheet(pair[0])
				await settle(4)
			await _press(main, how[0], how[1])
			expect(_where(main) == pair[1] and left == 0, "%s, reported %d times %d frames apart: one step, to %s (%s, left %d)" % [pair[0], how[0], how[1], pair[1], _where(main), left])

	# Two presses are two steps.
	main.open_sheet("language")
	await settle(4)
	await _press(main)
	await _press(main)
	expect(_where(main) == "home" and left == 0, "two presses from the languages go two steps (%s)" % _where(main))
	await _press(main)
	expect(_where(main) == "table" and left == 0, "a third closes Home")

	# From the table a press saves and leaves, once.
	main.new_game()
	await settle(4)
	main.flow.saving = true
	var on_table := str(main.data["game"]["code"])
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Ledger.PATH))
	await _press(main)
	expect(left == 1 and _where(main) == "table", "a doubled report on the table leaves once and opens nothing (%d, %s)" % [left, _where(main)])
	expect(str(Ledger.load_data()["game"].get("code", "")) == on_table, "with the game saved")
	left = 0
	await _press(main, 1)
	expect(left == 1, "a single report leaves as well")
	left = 0

	# During the computer's turn.
	await quit_scene(main)
	fresh()
	main = await launch()
	main.quit_app = func() -> void: left += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = 16
	var guard := 0
	while not main.flow.computer_to_act() and guard < 40:
		guard += 1
		main.flow.pace = 100.0
		await person_turn(main, rng)
	expect(main.flow.computer_to_act() and main.flow.waiting(), "the computer is about to act")
	var before := _board(main)
	await tap(main.screen.home_btn)
	main.flow.pace = 0.0
	await settle(20)
	expect(_where(main) == "home" and _board(main) == before, "with Home open the computer holds still")
	await _press(main)
	expect(_where(main) == "table" and left == 0, "Back closes Home")
	var moved := false
	for i in 200:
		await process_frame
		if _board(main) != before:
			moved = true
			break
		if main.flow.waiting():
			main.flow._wait = 0.0
	expect(moved, "and then the computer acts")

	# A whole game with sheets opened and closed by Back, in the computer's turns too, and
	# Back on the table (which saves and would leave) now and then.
	var presses := 0
	var in_computer_turn := 0
	var actions := 0
	while main.flow.winner() < 0 and actions < 2000:
		actions += 1
		var dice := rng.randf()
		if dice < 0.15:
			if main.flow.computer_to_act():
				in_computer_turn += 1
			presses += 1
			main.open_sheet(["home", "help", "settings"][rng.randi() % 3])
			await settle(3)
			var from := _where(main)
			await _press(main, 1 + rng.randi() % 2, rng.randi() % 2)
			expect(_where(main) == ("home" if from == "settings" else "table"), "Back from %s goes one step (%s)" % [from, _where(main)])
			if main.sheet != null:
				await _press(main)
		elif dice < 0.2:
			var was := left
			var state := _board(main)
			await _press(main)
			expect(left == was + 1 and _where(main) == "table", "Back on the table asks to leave, once")
			expect(_board(main) == state or main.flow.computer_to_act() or main.flow.winner() >= 0 or int(main.flow.state()["turn"]) == 0, "and changes nothing by itself")
		elif main.flow.computer_to_act() and main.flow.phase() == "wait":
			await settle(1)
		else:
			await person_turn(main, rng)
	expect(main.flow.winner() >= 0, "the game is still played to its end (%d actions)" % actions)
	expect(presses > 5 and in_computer_turn > 0, "with %d presses on sheets, %d of them in the computer's turn" % [presses, in_computer_turn])
	expect(Rules.is_valid(main.flow.state()), "the board is a sound one")
	await settle(6)
	expect(main.sheet_kind == "end", "and its summary opens (%s)" % _where(main))

	# The summary that a Back press closes is not lost.
	await _press(main)
	expect(_where(main) == "table" and main.screen.action.text == "See the result", "Back closes the summary and leaves the way back to it")
	await quit_scene(main)
	fresh()
