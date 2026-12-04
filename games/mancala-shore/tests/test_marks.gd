extends SceneTree
## Where-did-they-play marks and capture rings on the real main scene, plus the
## narration module's sentences (scripts/narration.gd) against fixed boards.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Narration = preload("res://scripts/narration.gd")
const Display = preload("res://scripts/kit/display.gd")
const SAVE := "user://playtest_v1.json"
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _run() -> void:
	_clear_save()
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	_check_cpu_mark(scene)
	_check_mark_clears_on_tap(scene)
	_check_player_capture(scene)
	_check_cpu_capture_invariant(scene)
	_check_narration(scene)
	_clear_save()
	Display.clear_saved()
	print("marks checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_cpu_mark(scene: Node) -> void:
	scene.qa_reset(5)
	scene.set_landing_preview(false)
	var move: int = R.legal(scene.board, 0)[0]
	scene._on_pit(move)
	var lifted: int = scene.last_cpu_from
	expect(lifted >= 7 and lifted <= 12, "the computer's lifted pit is on its side: %d" % lifted)
	expect(scene.board_view.last_from == lifted, "the board view receives the lifted pit")
	var btn: Button = scene.board_view.pit_button(lifted)
	expect(btn.accessibility_name.contains("last lifted by"), "the lifted pit is named for screen readers: " + btn.accessibility_name)


func _check_mark_clears_on_tap(scene: Node) -> void:
	# The computer replies at once here, so the held reply shows the state after the tap.
	scene.qa_reset(5)
	scene.set_landing_preview(false)
	scene._on_pit(R.legal(scene.board, 0)[0])
	expect(scene.last_cpu_from >= 7, "a mark exists before the tap")
	scene.hold_cpu = true
	scene._on_pit(R.legal(scene.board, 0)[0])
	expect(scene.last_cpu_from == -1 and scene.last_cpu_to == -1, "a player tap clears the computer's marks")
	expect(scene.board_view.last_from == -1 and scene.board_view.last_to == -1, "the board view forgets the computer's marks")
	var btn: Button = scene.board_view.pit_button(7)
	expect(not btn.accessibility_name.contains("last lifted by"), "no pit is named as lifted after the tap")
	scene.hold_cpu = false


func _check_player_capture(scene: Node) -> void:
	scene.qa_reset(5)
	scene.set_landing_preview(false)
	scene.hold_cpu = true
	# Pit 0 sows one stone into empty pit 1, opposite pit 11 holds 5: a capture of 6.
	# Pit 5 and pit 7 keep stones on both sides so the game does not end on this move.
	scene.board = [1, 0, 0, 0, 0, 2, 0, 1, 0, 0, 0, 5, 0, 0]
	scene.shown = scene.board.duplicate()
	scene.turn = 0
	scene.busy = false
	scene.finished = false
	scene._on_pit(0)
	expect(scene.capture_pits == [1, 11], "a player capture marks the landing and opposite pits: %s" % str(scene.capture_pits))
	expect(scene.board_view.capture_pits == [1, 11], "the board view receives the capture pits")
	# A held computer leaves the turn at 1, so reopen the player's turn to undo.
	scene.turn = 0
	scene._undo()
	expect(scene.capture_pits.is_empty() and scene.board_view.capture_pits.is_empty(), "undo clears the capture rings")
	scene.hold_cpu = false


func _fixture(scene: Node, b: Array, side: int) -> void:
	scene.qa_reset(31)
	scene.board = b.duplicate()
	scene.shown = b.duplicate()
	scene.turn = side
	scene.finished = false
	scene.busy = false
	scene.render()


func _check_cpu_capture_invariant(scene: Node) -> void:
	# The computer's only move: pit 7 (one stone) lands in empty pit 8 and takes pit 4's three.
	_fixture(scene, [2, 0, 0, 0, 3, 0, 0, 1, 0, 0, 0, 0, 0, 0], 1)
	scene.hold_cpu = false
	scene._cpu_move(scene.ticket)
	expect(scene.capture_pits == [8, 4], "a computer capture marks its landing and opposite pits: %s" % str(scene.capture_pits))
	expect(scene.last_cpu_from == 7 and scene.last_cpu_to == 8, "the computer's lifted and landed pits are recorded")
	# Your capture rings stay through a reply that captures nothing.
	_fixture(scene, [1, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 5, 4, 0], 0)
	scene.set_landing_preview(false)
	scene.hold_cpu = false
	scene._on_pit(0)
	expect(scene.moves >= 2, "the computer replied to your capture")
	expect(scene.capture_pits == [1, 11], "your capture rings stay through a reply without a capture: %s" % str(scene.capture_pits))
	scene.set_landing_preview(true)


func _check_narration(scene: Node) -> void:
	var opp: String = AI.NAMES[scene.opponent]
	# Sow from pit 3 with four stones: the last stone reaches the store.
	var extra: Array = [0, 0, 4, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]
	var r: Dictionary = R.sow(extra, 0, 2)
	expect(Narration.narrate_you(r, 2, opp) == "You sowed from pit 3. Again — your last stone reached your store.", "narrate_you gives the extra-turn sentence")
	expect(scene._narrate_you(r, 2) == Narration.narrate_you(r, 2, opp), "the main wrapper matches narrate_you")
	# Pit 1 captures six from the opposite pit 11.
	var capture: Array = [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 0, 0]
	r = R.sow(capture, 0, 0)
	expect(Narration.narrate_you(r, 0, opp) == "You captured 6. The tide turns. %s's turn." % opp, "narrate_you gives the sweep capture sentence")
	expect(Narration.landing_text(r, opp) == "Lands in an empty pit and captures 6. Tap again to sow.", "landing_text names the capture")
	expect(scene._landing_text(r) == Narration.landing_text(r, opp), "the main wrapper matches landing_text")
	# The computer sows pit 7 (its own pit 1) into empty pit 8 and captures six from pit 4.
	var cpu: Array = [0, 0, 0, 0, 5, 0, 0, 1, 0, 0, 0, 0, 0, 0]
	r = R.sow(cpu, 1, 7)
	expect(Narration.narrate_them(r, 7, opp) == "%s captured 6. The tide turns. Your turn." % opp, "narrate_them gives the capture sentence")
	expect(scene._narrate_them(r, 7) == Narration.narrate_them(r, 7, opp), "the main wrapper matches narrate_them")
	var hint := Narration.hint_reason(capture, 0, opp)
	expect(hint == "%s would sow from pit 1: the last stone lands in an empty pit and captures 6." % AI.NAMES[2], "hint_reason names the hinter and capture: " + hint)
	expect(scene.hint_reason(capture, 0) == hint, "the main hint wrapper matches hint_reason")
