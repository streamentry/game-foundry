extends RefCounted
## Debug-only autoplay for the iOS Simulator and tests: QA_AUTOPLAY=N makes N
## changing moves through the real touch path. Inert in release builds and
## without the environment variable. Works on the main scene (app) through its
## public QA surface: qa_reset, game, tray.

const Rules = preload("res://scripts/rules.gd")

const QA_SEED: int = 20261129
const QA_AUTOPLAY_GAP: float = 0.3
const QA_SWIPE_DISTANCE: float = 140.0
const QA_AUTOPLAY_MAX: int = 200


## Next direction in cycle order (from cursor) that changes the board, as
## [direction, next cursor]. Empty when no direction changes the board.
static func next_changing(game: Dictionary, cursor: int) -> Array:
	for k in range(Rules.DIRECTIONS.size()):
		var index: int = (cursor + k) % Rules.DIRECTIONS.size()
		var direction: String = str(Rules.DIRECTIONS[index])
		if bool(Rules.apply_move(game, direction)["changed"]):
			return [direction, (index + 1) % Rules.DIRECTIONS.size()]
	return []


## Debug builds only: QA_AUTOPLAY=N plays N changing moves by real touch swipes.
static func autoplay_count() -> int:
	if not OS.is_debug_build():
		return 0
	var raw: String = OS.get_environment("QA_AUTOPLAY")
	if not raw.is_valid_int():
		return 0
	return clampi(raw.to_int(), 0, QA_AUTOPLAY_MAX)


static func run(app, total: int) -> void:
	app.qa_reset(QA_SEED)
	var made: int = 0
	var cursor: int = 0
	var attempts: int = 0
	var runs: int = 1
	while made < total and attempts < total * 8:
		attempts += 1
		await app.get_tree().create_timer(QA_AUTOPLAY_GAP).timeout
		var pick: Array = next_changing(app.game, cursor)
		if bool(app.game["over"]) or pick.is_empty():
			# A run ended before N moves: start the next seeded run and keep going.
			app.qa_reset(QA_SEED + runs)
			runs += 1
			continue
		cursor = int(pick[1])
		var before: int = int(app.game["moves"])
		inject_swipe(app, str(pick[0]))
		await app.get_tree().process_frame
		await app.get_tree().process_frame
		if int(app.game["moves"]) == before + 1:
			made += 1
	print("QA_AUTOPLAY_DONE moves=%d runs=%d" % [made, runs])
	# iOS does not route print() to the simulator log; the sim script polls this file.
	var done: FileAccess = FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
	if done != null:
		done.store_string("moves=%d runs=%d\n" % [made, runs])
		done.close()


## Touch press, four drags and a release across the board centre, in window pixels.
static func inject_swipe(app, direction: String) -> void:
	var vector: Vector2 = Vector2.ZERO
	match direction:
		"left":
			vector = Vector2(-1, 0)
		"right":
			vector = Vector2(1, 0)
		"up":
			vector = Vector2(0, -1)
		"down":
			vector = Vector2(0, 1)
	var start: Vector2 = app.get_viewport().get_final_transform() * app.tray.get_global_rect().get_center()
	var offset: Vector2 = vector * QA_SWIPE_DISTANCE
	var steps: int = 4
	_send_touch(app, 0, true, start)
	for i in range(1, steps + 1):
		var at: Vector2 = start + offset * (float(i) / float(steps))
		_send_drag(app, 0, at, offset / float(steps))
	_send_touch(app, 0, false, start + offset)


static func _send_touch(_app, index: int, pressed: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = at
	Input.parse_input_event(event)


static func _send_drag(_app, index: int, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = at
	event.relative = relative
	Input.parse_input_event(event)
