extends "res://scripts/big_board.gd"
## The layer over the journey's squares. It takes the finger, shows the drag with its counting
## badge, and draws the planted beds, the hint marks and the flowers, all as in Big gardens.
## The buttons underneath stay for the keyboard and for screen readers, so this layer has no
## name and no focus of its own. main.gd owns the waiting corner, the rules and Undo.

signal tapped(at: Vector2i)

const SETTLE_SECONDS: float = 0.45

## The bed that has just been laid, and how much of its glow is left.
var _settling: Array = []
var _glow: float = 0.0
var _settle_tween: Tween
## The square whose button has the keyboard focus.
var _focused: Vector2i = NONE


func _init() -> void:
    super()
    edge = 0.0
    focus_mode = Control.FOCUS_NONE


## level is {"size": n, "clues": [[row, column, number], ...]}.
func show_level(level: Dictionary, placed: Array, side: float) -> void:
    _focused = NONE
    _stop_settling()
    show_garden({"rows": level["size"], "cols": level["size"], "clues": level["clues"]}, placed, side)


## The new bed glows for a moment, so the player sees which one the rules took.
func settle(rect: Array, animate: bool) -> void:
    _stop_settling()
    if not animate or not is_inside_tree():
        return
    _settling = rect
    _settle_tween = create_tween()
    _settle_tween.tween_method(_set_glow, 1.0, 0.0, SETTLE_SECONDS)


func _set_glow(value: float) -> void:
    _glow = value
    queue_redraw()


func _stop_settling() -> void:
    if _settle_tween != null:
        _settle_tween.kill()
        _settle_tween = null
    _settling = []
    _set_glow(0.0)


## Follows the focus of the button under a square, which the beds would otherwise hide.
func watch_focus(square: Button, at: Vector2i) -> void:
    square.focus_entered.connect(func() -> void:
        _focused = at
        queue_redraw())
    square.focus_exited.connect(func() -> void:
        if _focused == at:
            _focused = NONE
            queue_redraw())


## A finished garden takes no drags, but a tap still gets the answer that it is finished.
func _gui_input(event: InputEvent) -> void:
    if locked and not puzzle.is_empty():
        if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
            tapped.emit(_square_at(event.position))
            accept_event()
        return
    super(event)


func _tapped(at: Vector2i) -> void:
    tapped.emit(at)


## The buttons underneath speak for the board.
func _describe() -> void:
    pass


func _draw() -> void:
    if puzzle.is_empty():
        return
    _draw_beds()
    if _glow > 0.0 and rects.has(_settling):
        _rounded(_box_of(_settling, 1.0), Color(GLOW, 0.85 * _glow), HEDGE, 3, 9)
    for rect in rects:
        _draw_numbers(_squares_of(rect))
    _draw_marks()
    if _from != NONE and _from != _to:
        _draw_preview(_rect_between(_from, _to))
    elif _focused != NONE and _focused.x < int(puzzle["cols"]) and _focused.y < int(puzzle["rows"]):
        _rounded(_box_of([_focused.y, _focused.x, 1, 1], 1.0), Color.TRANSPARENT, INK, 3, 7)


func _squares_of(rect: Array) -> Array:
    var out: Array = []
    for row in range(rect[0], rect[0] + rect[2]):
        for col in range(rect[1], rect[1] + rect[3]):
            out.append(row * int(puzzle["cols"]) + col)
    return out
