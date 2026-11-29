extends SceneTree
## Touch rules, driven through InputEventScreenTouch / ScreenDrag events pushed
## with local coordinates (push_input(ev, true)):
##  - a swipe that starts on the board moves the frames and does not scroll the page;
##  - a drag that starts outside the board never moves a frame;
##  - a tap (press and release, no drag) on a ringed cell still exposes it.
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0
var scene: Control
## Drag events that reached the page's root ScrollContainer. Drags are what drive
## touch scrolling; presses and releases are not counted.
var page_events: int = 0


func expect(ok: bool, message: String) -> void:
    checks += 1
    if not ok:
        failures += 1
        push_error("FAIL: " + message)


func _count_page_event(event: InputEvent) -> void:
    if event is InputEventScreenDrag:
        page_events += 1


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


## Finger down at `start`, six drags along `travel`, finger up.
func _swipe(start: Vector2, travel: Vector2) -> void:
    _touch(start, true)
    var previous: Vector2 = start
    for i in range(1, 7):
        var here: Vector2 = start + travel * (float(i) / 6.0)
        _drag(here, here - previous)
        previous = here
    _touch(previous, false)
    await _settle()


func _tap(at: Vector2) -> void:
    _touch(at, true)
    _touch(at, false)
    await _settle()


func _settle() -> void:
    await process_frame
    await process_frame


func _set_state(st: Dictionary) -> void:
    scene.set("state", st)
    scene.call("_refresh")
    await _settle()


func _zeros() -> Array:
    var out: Array = []
    for i in range(Rules.CELLS):
        out.append(0)
    return out


## One tier-1 tile in frame A's top-left cell; nothing else on the board.
func _single_tile() -> Dictionary:
    var st: Dictionary = Rules.new_game(3)
    var a: Array = _zeros()
    a[0] = 1
    st["a"] = a
    st["b"] = _zeros()
    st["moves"] = 0
    st["score"] = 0
    st["history"] = []
    st["changed"] = false
    st["over"] = false
    return st


## A ringed pair at cell 5 (tier 1 in both frames).
func _pair() -> Dictionary:
    var st: Dictionary = _single_tile()
    var a: Array = _zeros()
    var b: Array = _zeros()
    a[5] = 1
    b[5] = 1
    st["a"] = a
    st["b"] = b
    st["over"] = false
    return st


func _run() -> void:
    var packed: PackedScene = load("res://scenes/main.tscn")
    scene = packed.instantiate()
    root.add_child(scene)
    scene.set("persist", false)
    await _settle()
    var board: Control = scene.get("board")
    var scroll: ScrollContainer = scene.get("scroll")
    var page: Control = scroll.get_child(0)
    page.custom_minimum_size = Vector2(0, 1800)
    scroll.gui_input.connect(_count_page_event)
    await _settle()

    # A touch drag that starts outside the board (on the heading) never moves a frame.
    # Control: that drag does reach the page ScrollContainer, so the counter is live.
    # Note: headless has no touchscreen, so ScrollContainer does not touch-scroll here;
    # the scroll-offset assertions below cannot fail in this runner and need a device check.
    scroll.scroll_vertical = 0
    await _settle()
    var moves_before: int = int(scene.get("state")["moves"])
    page_events = 0
    await _swipe(Vector2(200, 30), Vector2(0, -140))
    expect(int(scene.get("state")["moves"]) == moves_before, "a drag that starts outside the board never moves a frame")
    expect(page_events > 0, "control: a drag from outside the board reaches the page ScrollContainer (%d events)" % page_events)

    # A downward board swipe at the top of the page moves the frames and does not scroll.
    scroll.scroll_vertical = 0
    await _set_state(_single_tile())
    page_events = 0
    await _swipe(board.get_global_rect().get_center(), Vector2(0, 140))
    expect(int(scene.get("state")["moves"]) == 1, "a touch swipe down on the board moves the frames")
    expect(page_events == 0, "a board swipe never reaches the page ScrollContainer (%d events)" % page_events)
    expect(int(scroll.scroll_vertical) == 0, "a board swipe down leaves the page at scroll 0")

    # On a scrolled page, a rightward swipe moves and an upward swipe does not scroll.
    scroll.scroll_vertical = 300
    await _settle()
    var held: int = int(scroll.scroll_vertical)
    page_events = 0
    await _swipe(board.get_global_rect().get_center(), Vector2(140, 0))
    expect(int(scene.get("state")["moves"]) == 2, "a touch swipe right on the board moves the frames")
    expect(page_events == 0, "a rightward board swipe never reaches the page ScrollContainer (%d events)" % page_events)
    page_events = 0
    await _swipe(board.get_global_rect().get_center(), Vector2(0, -140))
    expect(page_events == 0, "an upward board swipe never reaches the page ScrollContainer (%d events)" % page_events)
    expect(int(scene.get("state")["moves"]) == 3, "a touch swipe up on the board moves the frames")
    expect(int(scroll.scroll_vertical) == held, "board swipes never scroll the page (held %d, now %d)" % [held, int(scroll.scroll_vertical)])

    # A tap with no drag exposes a ringed pair through the real cell button.
    scroll.scroll_vertical = 0
    await _settle()
    await _set_state(_pair())
    var cell_button: Button = board.get("frame_cells")[1][5]
    var spot: Vector2 = cell_button.get_global_rect().get_center()
    var score_before: int = int(scene.get("state")["score"])
    await _tap(spot)
    expect(int(scene.get("state")["score"]) == score_before + 4, "a touch tap on a ringed pair exposes it")
    expect(int(scene.get("state")["moves"]) == 0, "a touch tap costs no move")

    print("Touch: %d checks, %d failures" % [checks, failures])
    quit(0 if failures == 0 else 1)
