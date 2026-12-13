extends SceneTree
## The real scene plays through its own methods: dropping discs, a refused tap, the
## computer replying at each level, undo (which takes back your move and its reply),
## hints, two-player pass-and-play, a win with its gold line, a draw, saving and
## resuming mid-game, a damaged save, the computer opening on even games, switching
## opponent mid-game, wins and games counted, and whole games at every level.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const SAVE := "user://four_in_a_row_v1.json"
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


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(5)
	expect(R.restore({"number": scene.st["number"], "moves": scene.st["moves"]}).size() > 0 and scene.st["turn"] == 1, "a game starts and it is your turn")
	expect(scene.coach_step == 0 and scene.status.text == "Tap a column to drop your disc.", "first launch starts the coach")
	expect(scene.board.buttons.size() == 7, "seven column buttons")
	for b in scene.board.buttons:
		expect((b as Control).size.x >= 44.0 and (b as Control).size.y >= 44.0, "column tap target is at least 44 px (%d x %d)" % [(b as Control).size.x, (b as Control).size.y])
	# Drop a disc; the computer (medium) answers at once in the headless build.
	scene.tap_column(3)
	await _settle(2)
	expect((scene.st["moves"] as Array).size() == 2 and scene.st["turn"] == 1, "you drop, the computer replies, you are up again")
	expect(scene.st["grid"][5 * 7 + 3] == 1, "your disc is at the bottom of the column")
	expect(scene.coach_step == 1, "the first drop advances the coach")
	expect(scene.said.begins_with("Computer played"), "the computer says what it did: %s" % scene.said)
	expect(scene.can_undo(), "undo is available")
	# Undo takes back your move and the computer's reply.
	scene.undo()
	expect((scene.st["moves"] as Array).is_empty() and scene.st["turn"] == 1 and not scene.can_undo(), "undo takes back your drop and the reply")
	# A full column is refused with a reason.
	scene.set_opponent("two", 1)
	for i in 6:
		scene.tap_column(0)
	var before := R.key(scene.st)
	scene.tap_column(0)
	expect(R.key(scene.st) == before and scene.note == "That column is full.", "a full column is refused and says why")
	expect(not scene.undo_btn.disabled, "undo is on")
	scene.tap_column(1)
	expect(scene.note == "", "the next action clears the refusal")
	# Hints.
	scene.qa_reset(7)
	scene.set_opponent("cpu", 1)
	scene.hint()
	expect(scene.hint_col >= 0 and scene.hint_col < 7 and scene.why_text != "" and scene.status.text == "Try the lit column.", "the hint names a column and why")
	var hinted: int = scene.hint_col
	expect(scene.board.hint_col == hinted and scene.board.marker_col == hinted, "the hinted column is lit and the marker moves there")
	scene.tap_column(hinted)
	await _settle(2)
	expect(scene.hint_col == -1 and scene.board.hint_col == -1, "playing clears the hint")
	# Save and resume mid-game, with undo still available.
	scene.tap_column(2)
	await _settle(2)
	scene.persist()
	var key_now := R.key(scene.st)
	var marks_now := (scene.marks as Array).size()
	scene.queue_free()
	await _settle(2)
	var again := _fresh()
	await _settle(5)
	expect(R.key(again.st) == key_now, "the game resumes where it was left")
	expect(again.can_undo() and (again.marks as Array).size() == marks_now, "undo survives a restart")
	again.queue_free()
	await _settle(2)
	# A damaged save falls back to a fresh game.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"number":3,"mode":"cpu","level":2,"game":{"number":3,"moves":[9,9,9]}}}')
	f.close()
	var third := _fresh()
	await _settle(5)
	expect((third.st["moves"] as Array).is_empty() and third.number == 3 and third.level == 2, "a damaged save falls back to a fresh game and keeps the settings")
	# The computer opens even-numbered games.
	third.start_game(4)
	third._ai_turn()
	await _settle(2)
	expect((third.st["moves"] as Array).size() == 1 and third.st["turn"] == 1 and third.said.begins_with("Computer"), "when the computer opens it has already played")
	expect(not third.can_undo(), "you cannot undo the computer's opening")
	# A win draws the gold line and opens the end sheet.
	third.qa_mode("win")
	await _settle(4)
	expect(third.st["over"] and third.st["winner"] == 1 and third.st["line"].size() >= 4, "a win ends the game with its four")
	expect(third.board.line_cells.size() >= 4 and third.board.line_t == 1.0, "the gold line is shown")
	expect(third.scores == [1, 0] and third.games_won == 1 and third.games_played == 1, "the win is counted")
	expect(third.sheet_layer.get_child_count() > 0, "the end sheet is open")
	expect(third.key_btn.visible and third.key_btn.text == "Play again", "Play again is offered")
	expect(third.status.text == "You win with four in a row.", "the status says who won: %s" % third.status.text)
	expect(third.board.marker.visible == false, "the drop marker is hidden when the game is over")
	var number_before: int = third.number
	third.tap_column(0)
	expect(third.note == "Game over. Tap Play again.", "tapping a column after the end says so")
	# Undoing the winning move takes the win back.
	third.sheets.close_sheets()
	third.set_opponent("two", 1)
	expect(third.can_undo(), "the winning move can be undone")
	third.set_opponent("cpu", 1)
	third.key_btn.pressed.emit()
	await _settle(3)
	expect(third.number == number_before + 1 and not third.st["over"], "Play again starts the next game")
	third.qa_mode("draw")
	await _settle(3)
	expect(third.st["over"] and third.st["draw"] and third.board.line_cells.is_empty(), "a draw ends the game with no line")
	expect(third.status.text == "The board is full. It is a draw." and third.scores == [0, 0], "a draw scores nobody")
	# Two players.
	third.qa_reset(3)
	third.set_opponent("two", 1)
	expect(third.status.text == "Player 1: tap a column." and third.seat_names[0].text == "Player 1", "two-player mode names the players")
	third.tap_column(3)
	await _settle(2)
	expect(third.st["turn"] == 2 and (third.st["moves"] as Array).size() == 1 and third.status.text == "Player 2: tap a column.", "the turn passes to player 2 with no computer reply")
	third.tap_column(3)
	expect(third.st["grid"][4 * 7 + 3] == 2, "player 2's disc is the other kind")
	third.undo()
	expect((third.st["moves"] as Array).size() == 1, "undo takes back one move in two-player mode")
	# Switching to the computer mid-game continues the same game.
	third.set_opponent("cpu", 1)
	await _settle(2)
	expect(third.st["turn"] == 1 or (third.st["moves"] as Array).size() >= 2, "switching to the computer keeps the game going")
	third.queue_free()
	await _settle(2)
	for lv in 3:
		await _whole_game(lv)
	_clean()
	print("test_scene: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


## Plays whole games through the scene against the computer at one level, using the hint.
func _whole_game(lv: int) -> void:
	_clean()
	var scene := _fresh()
	await _settle(4)
	scene.qa_reset(1)
	scene.set_opponent("cpu", lv)
	var guard := 0
	var finished := 0
	while finished < 3 and guard < 400:
		guard += 1
		if scene.st["over"]:
			finished += 1
			scene.sheets.close_sheets()
			scene.new_game()
			continue
		var col: int = AI.hint(scene.st)["col"] if guard % 2 == 0 else R.legal_cols(scene.st)[0]
		scene.tap_column(col)
	expect(finished >= 3, "level %d: three whole games finish (%d)" % [lv, finished])
	expect(scene.scores[0] + scene.scores[1] <= finished and scene.games_played <= finished, "level %d: wins are counted once each" % lv)
	expect(not scene.st.is_empty() and R.valid({"number": scene.st["number"], "moves": scene.st["moves"]}), "level %d: the board is valid at the end" % lv)
	scene.queue_free()
	await _settle(2)
