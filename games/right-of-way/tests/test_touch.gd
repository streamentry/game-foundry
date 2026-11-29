extends SceneTree
## Touch rules, driven through InputEventScreenTouch and ScreenDrag events pushed
## into the viewport (push_input with local coordinates):
##  - a swipe that starts on the board moves the tiles;
##  - the board consumes its drags in _input, so the page never sees them;
##  - a drag that starts outside the board never moves a tile;
##  - a tap on the board does not move a tile.
## Headless has no touchscreen, so ScrollContainer never touch-scrolls here. The
## probe is the check that the page never sees a board drag; a device run confirms scrolling.
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0
var scene: Control
var probe: DragProbe


## Records every drag that reaches its _input. Godot runs _input in reverse tree
## order and stops at the first handler that consumes an event, so a drag the
## scene consumes never reaches this probe, which is added before the scene.
class DragProbe extends Node:
	var reached: Array = []

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenDrag:
			reached.append(event)


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(30.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Touch test watchdog: the run did not finish")
		quit(1))
	call_deferred("_run")


func _touch(at: Vector2, down: bool) -> void:
	var ev := InputEventScreenTouch.new()
	ev.index = 0
	ev.position = at
	ev.pressed = down
	root.push_input(ev, true)


func _drag(at: Vector2, step: Vector2) -> void:
	var ev := InputEventScreenDrag.new()
	ev.index = 0
	ev.position = at
	ev.relative = step
	root.push_input(ev, true)


## Finger down at start, six drags along travel, finger up. Returns the drags
## that reached the probe, i.e. the ones the scene did not consume.
func _swipe(start: Vector2, travel: Vector2) -> Array:
	var first: int = probe.reached.size()
	_touch(start, true)
	var previous: Vector2 = start
	for i in range(1, 7):
		var here: Vector2 = start + travel * (float(i) / 6.0)
		_drag(here, here - previous)
		previous = here
	_touch(previous, false)
	await _settle()
	return probe.reached.slice(first)


func _tap(at: Vector2) -> void:
	_touch(at, true)
	_touch(at, false)
	await _settle()


func _settle() -> void:
	await process_frame
	await process_frame


func _tokens(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func _set_board(spec: Dictionary) -> void:
	scene.set("game", Rules.state_from(Rules.parse_board(_tokens(spec)), 5, 4242))
	scene.call("_refresh")
	await _settle()


func _moves() -> int:
	return int(scene.get("game")["moves"])


func _run() -> void:
	probe = DragProbe.new()
	root.add_child(probe)
	var packed: PackedScene = load("res://scenes/main.tscn")
	scene = packed.instantiate()
	root.add_child(scene)
	scene.set("persist", false)
	await _settle()
	var board: Control = scene.get("board_panel")
	var scroll: ScrollContainer = scene.get("scroll")
	var page: Control = scroll.get_child(0)
	page.custom_minimum_size = Vector2(0, 1800)
	await _settle()
	var centre: Vector2 = board.get_global_rect().get_center()
	expect(board.get_global_rect().size.x > 300.0, "the board is laid out before the touch test")

	# A downward swipe on the board moves a vertical tile and the scene consumes its drags.
	scroll.scroll_vertical = 0
	await _set_board({0: "V1"})
	var flags: Array = await _swipe(centre, Vector2(0, 140))
	expect(_moves() == 1, "a touch swipe down on the board moves the tile")
	expect(flags.is_empty(), "board drags are consumed before the page sees them (%d reached)" % flags.size())
	expect(int(scroll.scroll_vertical) == 0, "a board swipe down leaves the page at the top")

	# A rightward swipe on the board moves a horizontal tile.
	await _set_board({0: "H1"})
	flags = await _swipe(centre, Vector2(140, 0))
	expect(_moves() == 1, "a touch swipe right on the board moves the tile")
	expect(flags.is_empty(), "rightward board drags are consumed before the page sees them")

	# An upward swipe on the board, on a scrolled page: the tile moves and the page holds.
	await _set_board({12: "V1"})
	scroll.scroll_vertical = 60
	await _settle()
	var held: int = int(scroll.scroll_vertical)
	centre = board.get_global_rect().get_center()
	expect(get_root().get_visible_rect().has_point(centre), "the board centre is on screen after scrolling")
	flags = await _swipe(centre, Vector2(0, -140))
	expect(_moves() == 1, "a touch swipe up on the board moves a vertical tile")
	expect(flags.is_empty(), "upward board drags are consumed before the page sees them")
	expect(int(scroll.scroll_vertical) == held, "board swipes do not scroll the page (held %d, now %d)" % [held, int(scroll.scroll_vertical)])

	# A drag that starts outside the board (on the heading) never moves a tile.
	scroll.scroll_vertical = 0
	await _set_board({0: "V1"})
	var outside: Vector2 = Vector2(200, 40)
	expect(not board.get_global_rect().has_point(outside), "the outside start point is off the board")
	flags = await _swipe(outside, Vector2(0, 140))
	expect(_moves() == 0, "a drag that starts outside the board never moves a tile")
	expect(flags.size() == 6, "drags that start outside reach the page (%d of 6)" % flags.size())

	# A tap on the board is not a swipe.
	await _tap(centre)
	expect(_moves() == 0, "a tap on the board costs no move")

	print("Touch: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
