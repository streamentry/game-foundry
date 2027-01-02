extends SceneTree
## What the screen tests share: counting checks, a clean save folder, the real scene at a given
## window size, the named states to visit, and hands that touch the screen the way a finger
## does (real mouse events through the window, never a call into flow.gd).
## A test extends this file and writes run().

const Ledger = preload("res://scripts/ledger.gd")
const Display = preload("res://scripts/kit/display.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Rules = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Qa = preload("res://scripts/qa_states.gd")
const P = preload("res://scripts/palette.gd")

var checks := 0
var failures := 0
var label := "test"
## Seconds a test may run; a test may set it at the start of run().
var watchdog_s := 180.0
## Errors the engine itself reported while the test ran. Every test fails when any is reported.
var engine_errors: Array[String] = []
## Addresses the game asked to open.
var opened: Array[String] = []
## What the game asked to put on the clipboard.
var copied: Array[String] = []
var _catch: Catch
var _started_ms := 0


class Catch extends Logger:
	var seen: Array[String] = []
	var lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		# 0 an engine error, 2 a script error; warnings and shader messages are left out.
		if error_type != 0 and error_type != 2:
			return
		var text := rationale if rationale != "" else code
		if text.begins_with("FAIL:"):
			return
		lock.lock()
		seen.append("%s (%s:%d)" % [text, file.get_file(), line])
		lock.unlock()

	func take() -> Array[String]:
		lock.lock()
		var out := seen.duplicate()
		seen.clear()
		lock.unlock()
		return out


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_catch = Catch.new()
	OS.add_logger(_catch)
	_started_ms = Time.get_ticks_msec()
	_watch()
	_start.call_deferred()


func watchdog_left() -> float:
	return watchdog_s - (Time.get_ticks_msec() - _started_ms) / 1000.0


func _watch() -> void:
	if watchdog_left() <= 0.0:
		push_error("FAIL: %s watchdog after %d s" % [label, int(watchdog_s)])
		print("%s: %d checks, %d failed" % [label, checks, failures + 1])
		quit(1)
		return
	create_timer(1.0).timeout.connect(_watch)


func errors_so_far() -> Array[String]:
	engine_errors.append_array(_catch.take())
	return engine_errors


func _start() -> void:
	@warning_ignore("redundant_await")
	await run()
	await process_frame
	var reported := errors_so_far()
	expect(reported.is_empty(), "the engine reported no error during the test (%d): %s" % [reported.size(), " | ".join(reported.slice(0, 4))])
	print("%s: %d checks, %d failed" % [label, checks, failures])
	quit(1 if failures > 0 else 0)


func run() -> void:
	pass


func settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## Removes everything the game keeps between launches.
func fresh() -> void:
	for path in [Ledger.PATH, "user://feedback.json", "user://foundry_review_gate.json", "user://foundry_review_gate.json.tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	Display.clear_saved()
	Feedback.sound_on = true
	Feedback.haptics_on = true
	TranslationServer.set_locale("en")
	# The other tests read the English words, whatever language this machine is set to.
	var data := Ledger.blank()
	data["settings"]["language"] = "en"
	Ledger.save_data(data)


## The real scene, as at a launch, with no waiting: the computer acts on the next frame and
## presses are not held back.
func launch(window: Vector2i = Vector2i(390, 844), instant: bool = true) -> Control:
	root.size = window
	var main: Control = load("res://scenes/main.tscn").instantiate()
	opened = []
	copied = []
	main.open_url = func(url: String) -> void: opened.append(url)
	main.copy_text = func(text: String) -> void: copied.append(text)
	root.add_child(main)
	var telemetry := root.get_node_or_null("/root/FoundryTelemetry")
	if telemetry != null:
		telemetry.open_url = func(url: String) -> void: opened.append(url)
	if instant:
		main.shield_s = 0.0
		main.shield_own_s = 0.0
		main.shield_win_s = 0.0
		main.shield.visible = false
		main.flow.pace = 0.0
	await settle(4)
	return main


func quit_scene(main: Node) -> void:
	main.queue_free()
	await settle(2)


func visit(main: Control, state: String) -> void:
	main.qa_mode(state)
	await settle(4)


func canvas(main: Control) -> Vector2:
	return main.get_viewport().get_visible_rect().size


func shown(main: Node, type: String = "Control") -> Array:
	var out: Array = []
	for node in main.find_children("*", type, true, false):
		if (node as Control).is_visible_in_tree():
			out.append(node)
	return out


## Buttons a finger could press now: visible, enabled, not see-through. With a sheet open only
## the sheet's buttons can be reached.
func pressable(main: Control) -> Array:
	var from: Node = main.sheet if main.sheet != null else main
	var out: Array = []
	for node in from.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE and b.modulate.a > 0.01:
			out.append(b)
	return out


func describe(c: Control) -> String:
	var text := str(c.get("text")) if c.get("text") != null else ""
	return "%s %s \"%s\"" % [c.get_class(), c.name, text.left(24)]


func inside_scroll(c: Control) -> bool:
	var p := c.get_parent()
	while p != null:
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


# --- a finger ----------------------------------------------------------------------------------

## A real press and release at a point of the canvas.
func touch(at: Vector2) -> void:
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		root.push_input(event, true)


## Taps a control where it is on screen, scrolling its sheet to it first if it has to.
func tap(control: Control) -> void:
	var p := control.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(control)
			await settle(2)
			break
		p = p.get_parent()
	touch(control.get_global_rect().get_center())
	await settle(2)


## One action of the person to move, by real taps: Throw, a number of coins, or a piece and then
## the same piece again or the Move button. `rng` picks which.
func person_turn(main: Control, rng: RandomNumberGenerator) -> void:
	var flow: Node = main.flow
	var screen: Control = main.screen
	match flow.phase():
		"throw":
			await tap(screen.action)
		"value":
			var value := rng.randi() % 2 + rng.randi() % 2 + rng.randi() % 2 + rng.randi() % 2
			await tap(screen.value_buttons[value])
		"choose":
			var turn: int = flow.turn()
			var from: int = flow.chosen
			if from < 0:
				from = AI.choose(Rules.view(flow.state()), 1)
				await tap(screen.board.cell(turn, from))
				expect(flow.chosen == from, "a tap on a piece that can move chooses it (%d)" % from)
			var how := rng.randi() % 3
			if how == 0:
				await tap(screen.action)
			elif how == 1:
				await tap(screen.board.cell(turn, from))
			else:
				await tap(screen.board.cell(turn, from + int(flow.state()["throw"])))


## Plays the game on the screen to its end by taps; the computer plays its own turns.
func play_out(main: Control, rng: RandomNumberGenerator, limit: int = 1500) -> int:
	var actions := 0
	while main.flow.winner() < 0 and actions < limit:
		if main.sheet != null:
			break
		if main.flow.computer_to_act() and main.flow.phase() == "wait":
			await settle(1)
		else:
			await person_turn(main, rng)
		actions += 1
	await settle(4)
	return actions
