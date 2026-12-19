extends SceneTree
## Two players on one phone, on the real main scene: choosing the mode from the Menu,
## whose turn and pits each player has, one-move undo, a whole game that leaves the
## neighbour records alone, the save round trip, a neighbour regression, the two-player
## sentences and the history filter. Runs headless, so playback and the computer's pause
## are synchronous.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Narration = preload("res://scripts/narration.gd")
const HistoryStore = preload("res://scripts/history_store.gd")
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
const RESULT_TITLES := ["Player 1 wins", "Player 2 wins", "A draw"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _load_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	return scene


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _label_texts(n: Node) -> Array:
	var out: Array = []
	for l in n.find_children("*", "Label", true, false):
		out.append((l as Label).text)
	return out


func _button_texts(n: Node) -> Array:
	var out: Array = []
	for b in n.find_children("*", "Button", true, false):
		out.append((b as Button).text)
	return out


## A fresh save and a fresh scene with Two players chosen and a game started.
func _fresh_two() -> Node:
	_clear_save()
	var scene := _load_scene()
	await process_frame
	scene.choose_opponent(3)
	scene._close_sheets()
	scene._start_game()
	scene.set_landing_preview(false)
	return scene


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	_check_pure()
	await _check_choose_and_turns()
	await _check_undo_one_move()
	await _check_whole_game()
	await _check_save_round_trip()
	await _check_neighbour_regression()
	await _check_menu_fit()
	_clear_save()
	Display.clear_saved()
	print("two players checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_pure() -> void:
	var b := R.start(4)
	var r0: Dictionary = R.sow(b, 0, 0)
	expect(Narration.narrate_side(r0, 0, "Player 1", "Player 2", 0) == "Player 1 sowed from pit 1. Player 2's turn.", "narrate_side numbers the bottom row and passes the turn")
	var r7: Dictionary = R.sow(b, 1, 7)
	expect(Narration.narrate_side(r7, 7, "Player 2", "Player 1", 1) == "Player 2 sowed from pit 1. Player 1's turn.", "narrate_side numbers the top row from Player 2's side")
	var r2: Dictionary = R.sow(b, 0, 2)
	expect(Narration.landing_text_side(r2, 0, "Player 1", "Player 2") == "Lands in Player 1's store. Player 1 goes again. Tap again to sow.", "landing_text_side names the store on an extra turn")
	var r5: Dictionary = R.sow(b, 0, 5)
	expect(Narration.landing_text_side(r5, 0, "Player 1", "Player 2") == "Lands on Player 2's side. Tap again to sow.", "landing_text_side names the other player's side")
	expect(Narration.hint_reason_side(b, 2, 0, "Player 1", "Player 2") == "Player 1, try pit 3: the last stone reaches your store, so you go again.", "hint_reason_side explains an extra turn")
	var h := HistoryStore.load_entries([{"board": b, "moves": 0, "turn": 1}, {"board": b, "moves": 0, "turn": 7}], 4, 5, 40)
	expect(h.size() == 2 and int(h[0]["turn"]) == 1 and not h[1].has("turn"), "history keeps turn 0 or 1 and drops other values")


func _check_choose_and_turns() -> void:
	var scene: Node = await _fresh_two()
	expect(scene.two_players() and scene.opp_title.text == "Two players", "choosing Two players sets the mode and the header title")
	expect(scene.opp_sub.text.begins_with("Player 1 "), "the header says where each player sits")
	expect(scene.you_caption.text == "Player 1's turn", "the caption names Player 1 to move")
	expect(scene.board_view.pit_button(0).accessibility_name == "Player 1's pit 1, 4 stones", "bottom pits are named for Player 1")
	expect(scene.board_view.pit_button(7).accessibility_name == "Player 2's pit 1, 4 stones", "top pits are named for Player 2")
	var b0: Array = scene.board.duplicate()
	scene._hint()
	expect(scene.hint_pit >= 0 and R.legal(scene.board, 0).has(scene.hint_pit), "the hint is for Player 1's pits")
	scene._on_pit(0)
	var after_p1: Array = R.sow(b0, 0, 0)["board"]
	expect(scene.turn == 1 and not scene.busy and scene.board == after_p1, "Player 1's move sows that pit and hands the turn over")
	for _i in 3:
		await process_frame
	expect(scene.turn == 1 and scene.board == after_p1 and scene.moves == 1, "no computer move is made while Player 2 is to move")
	expect(scene.you_caption.text == "Player 2's turn", "the caption now names Player 2")
	scene._on_pit(R.legal(scene.board, 0)[0])
	expect(scene.board == after_p1 and scene.moves == 1, "a bottom pit tap is ignored on Player 2's turn")
	scene._hint()
	expect(scene.hint_pit >= 0 and R.legal(scene.board, 1).has(scene.hint_pit), "the hint is for Player 2's pits on their turn")
	var top: int = R.legal(scene.board, 1)[0]
	var expect_top: Array = R.sow(scene.board, 1, top)["board"]
	scene._on_pit(top)
	expect(scene.board == expect_top and scene.moves == 2, "a legal top pit is played for Player 2")
	scene.queue_free()
	await process_frame


func _check_undo_one_move() -> void:
	var scene: Node = await _fresh_two()
	var b0: Array = scene.board.duplicate()
	scene._on_pit(0)
	var b1: Array = scene.board.duplicate()
	scene._on_pit(R.legal(scene.board, 1)[0])
	scene._undo()
	expect(scene.board == b1 and scene.moves == 1 and scene.turn == 1, "undo takes back exactly Player 2's move and returns the turn to Player 2")
	expect(scene.narration == "Took back Player 2's move.", "the undo line names the player whose move was taken back")
	scene._undo()
	expect(scene.board == b0 and scene.moves == 0 and scene.turn == 0, "a second undo takes back Player 1's move")
	expect(scene.narration == "Took back Player 1's move.", "the second undo line names Player 1")
	scene.queue_free()
	await process_frame


func _check_whole_game() -> void:
	var scene: Node = await _fresh_two()
	var before: Array = [scene.wins.duplicate(), scene.losses.duplicate(), scene.draws.duplicate(), scene.margin.duplicate()]
	var guard := 0
	while not scene.finished and guard < 2000:
		var legal: Array = R.legal(scene.board, scene.turn)
		scene._on_pit(int(legal[0]))
		guard += 1
	expect(scene.finished and guard < 2000, "a two-player game plays to the end")
	expect([scene.wins, scene.losses, scene.draws, scene.margin] == before, "a two-player game leaves the neighbour records unchanged")
	var titles := _label_texts(scene.sheet_layer)
	var shown_title := false
	for t in RESULT_TITLES:
		shown_title = shown_title or titles.has(t)
	expect(shown_title, "the result card titles the winner Player 1 or Player 2, or a draw")
	expect(scene.narration.begins_with("The board is clear."), "the finished board narrates the result")
	var buttons := _button_texts(scene.sheet_layer)
	var offers_next := false
	for t in buttons:
		offers_next = offers_next or String(t).contains(" next")
	expect(not offers_next, "the result card offers no next neighbour in two-player mode")
	expect(not _label_texts(scene.sheet_layer).any(func(t): return String(t).begins_with("Your best capture")), "the result card has no capture recap in two-player mode")
	scene.queue_free()
	await process_frame


func _check_save_round_trip() -> void:
	var scene: Node = await _fresh_two()
	scene._on_pit(0)
	scene._on_pit(R.legal(scene.board, 1)[0])
	scene.persist()
	var board_before: Array = scene.board.duplicate()
	var turn_before: int = scene.turn
	scene.queue_free()
	await process_frame
	var again := _load_scene()
	await process_frame
	expect(again.two_players() and again.opponent == 3, "a saved two-player game resumes as two-player")
	expect(again.board == board_before and again.turn == turn_before and again.moves == 2, "a saved two-player game resumes with the same board, turn and moves")
	expect(again.history.size() == 2 and int(again.history[1].get("turn", -1)) == 1, "the saved history keeps which player made each move")
	expect(again.opp_title.text == "Two players", "the resumed header still says Two players")
	again.queue_free()
	await process_frame


func _check_neighbour_regression() -> void:
	_clear_save()
	var scene := _load_scene()
	await process_frame
	scene._open_menu(false)
	var offered := false
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		if (b as Button).text == "Two players · one phone":
			offered = true
			(b as Button).emit_signal("pressed")
	expect(offered and scene.next_opponent == 3, "the Menu's Two players button chooses the mode for the next game")
	scene.choose_opponent(0)
	scene._close_sheets()
	scene._start_game()
	scene.set_landing_preview(false)
	expect(not scene.two_players() and scene.opp_title.text == AI.NAMES[0], "a neighbour game is not two-player")
	scene._on_pit(R.legal(scene.board, 0)[0])
	expect(scene.moves >= 2 and scene.turn == 0 and not scene.busy, "the computer replies to a neighbour move as before")
	expect(scene.narration.begins_with(AI.NAMES[0] + " "), "the computer's reply is narrated by its name")
	scene.queue_free()
	await process_frame


## The new Menu button stays inside a 375 px phone width, with Larger text off and on.
func _check_menu_fit() -> void:
	var scene := _load_scene()
	await process_frame
	root.size = Vector2i(375, 667)
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		await process_frame
		await process_frame
		scene._open_menu(false)
		await process_frame
		await process_frame
		var width: float = scene.get_viewport().get_visible_rect().size.x
		var fit := false
		for b in scene.sheet_layer.find_children("*", "Button", true, false):
			if (b as Button).text == "Two players · one phone":
				var r: Rect2 = (b as Button).get_global_rect()
				fit = r.position.x >= 0.0 and r.end.x <= width + 1.0 and r.size.y >= 52.0
		var label := "375x667%s" % (" large text" if large else "")
		expect(fit, "%s: the Two players button fits the width and is at least 52 px tall" % label)
		scene._close_sheets()
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(390, 844)
	scene.queue_free()
	await process_frame
