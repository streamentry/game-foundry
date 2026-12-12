extends Control
## Garden bed: one chapter of ten boards drawn as ten plots. Solved boards bloom,
## the current board is a sprout, and upcoming boards are seed rings. A newly
## solved plot grows with a short tween unless reduced motion is on.

const Chapters = preload("res://scripts/chapters.gd")

const SOLVED := 2
const CURRENT := 1
const FUTURE := 0
const GROW_SECONDS := 0.45

const COL_SOIL := Color("#1E4D35")
const COL_INK := Color("#1A4329")
const COL_LEAF := Color("#CBE2CC")
const COL_ACCENT := Color("#E9B449")
const COL_CREAM := Color("#FBF3DF")

var states: Array = []
var reduced_motion := false
var _grow: Dictionary = {}
var _first: int = 0
var _tween: Tween = null


## Plot states for the chapter containing board_index (0-based). Plot i is board start+i.
static func plot_states(board_index: int, unlocked: int, solved_now: bool, count: int) -> Array:
    var start: int = _chapter_start(board_index)
    var stop: int = mini(start + Chapters.SIZE, count)
    var result: Array = []
    for board in range(start, stop):
        if board < unlocked - 1 or (board == board_index and solved_now):
            result.append(SOLVED)
        elif board == board_index:
            result.append(CURRENT)
        else:
            result.append(FUTURE)
    return result


static func bloom_count(plot_list: Array) -> int:
    var total := 0
    for plot_state in plot_list:
        if plot_state == SOLVED:
            total += 1
    return total


static func _chapter_start(board_index: int) -> int:
    return floori(float(board_index) / Chapters.SIZE) * Chapters.SIZE


func _init() -> void:
    custom_minimum_size = Vector2(0, 64)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    size_flags_horizontal = Control.SIZE_EXPAND_FILL


func set_board(board_index: int, unlocked: int, solved_now: bool, count: int, animate_new: bool) -> void:
    var previous: Array = states
    var previous_first: int = _first
    var first: int = _chapter_start(board_index)
    states = plot_states(board_index, unlocked, solved_now, count)
    _first = first

    if _tween != null and _tween.is_valid():
        _tween.kill()
    _tween = null
    _grow.clear()

    var grown: Array = []
    if animate_new and not reduced_motion and is_inside_tree() and first == previous_first:
        for i in range(states.size()):
            var was_solved: bool = i < previous.size() and previous[i] == SOLVED
            if states[i] == SOLVED and not was_solved:
                grown.append(i)
    if not grown.is_empty():
        for i in grown:
            _grow[i] = 0.0
        _tween = create_tween()
        _tween.tween_method(_set_grow.bind(grown), 0.0, 1.0, GROW_SECONDS).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
        _tween.tween_callback(_finish_grow.bind(grown))

    var bloom: int = bloom_count(states)
    var format_text: String = tr("%s: %d of %d in bloom.")
    accessibility_name = format_text % [Chapters.name_of(board_index + 1), bloom, states.size()]
    queue_redraw()


func running() -> int:
    return 1 if (_tween != null and _tween.is_valid() and _tween.is_running()) else 0


func _set_grow(progress: float, plots: Array) -> void:
    for plot in plots:
        _grow[plot] = progress
    queue_redraw()


func _finish_grow(plots: Array) -> void:
    # Progress 1.0 is the default for a plot that is absent from _grow.
    for plot in plots:
        _grow.erase(plot)
    queue_redraw()


func _draw() -> void:
    var n: int = states.size()
    if n == 0:
        return
    var w: float = size.x
    var h: float = size.y
    var column: float = w / float(n)
    var base_y: float = h - 9.0
    var head_r: float = minf(column * 0.32, 13.0)
    _draw_soil(w, h)
    for i in range(n):
        var board: int = _first + i + 1
        var state: int = states[i]
        var cx: float = (float(i) + 0.5) * column
        var lean: float = float((board * 37) % 17 - 8) / 100.0
        var grow_scale: float = 1.0
        if state == SOLVED:
            grow_scale = clampf(float(_grow.get(i, 1.0)), 0.0, 1.1)
        grow_scale = maxf(grow_scale, 0.001)
        draw_set_transform(Vector2(cx, base_y), lean, Vector2(grow_scale, grow_scale))
        match state:
            SOLVED:
                _draw_flower(head_r, board % 5)
            CURRENT:
                _draw_sprout()
            _:
                _draw_seed()
    draw_set_transform(Vector2.ZERO)


func _draw_soil(w: float, h: float) -> void:
    var height := 10.0
    var radius := height * 0.5
    var x := 4.0
    var width := maxf(w - 8.0, radius * 2.0)
    var y := h - 14.0
    draw_rect(Rect2(x + radius, y, width - radius * 2.0, height), COL_SOIL)
    draw_circle(Vector2(x + radius, y + radius), radius, COL_SOIL)
    draw_circle(Vector2(x + width - radius, y + radius), radius, COL_SOIL)


## Local origin is the soil point under the plot; y grows upward as negative.
func _draw_seed() -> void:
    draw_arc(Vector2(0.0, -4.0), 5.0, 0.0, TAU, 24, COL_LEAF, 2.0, true)


func _draw_sprout() -> void:
    draw_line(Vector2.ZERO, Vector2(0.0, -18.0), COL_LEAF, 3.0, true)
    draw_colored_polygon(_ellipse(Vector2(-4.5, -10.0), 5.0, 2.6, -0.5), COL_LEAF)
    draw_colored_polygon(_ellipse(Vector2(4.5, -15.0), 5.0, 2.6, 0.5), COL_LEAF)


func _draw_flower(head_r: float, variant: int) -> void:
    var head := Vector2(0.0, -30.0)
    draw_line(Vector2.ZERO, head, COL_LEAF, 3.0, true)
    draw_colored_polygon(_ellipse(Vector2(-5.0, -10.0), 6.0, 3.0, -0.5), COL_LEAF)
    draw_colored_polygon(_ellipse(Vector2(5.5, -20.0), 6.0, 3.0, 0.5), COL_LEAF)
    for shape in _petal_shapes(head, head_r, variant):
        var outline: PackedVector2Array = _ellipse(shape[0], shape[1], shape[2], shape[3])
        draw_colored_polygon(outline, COL_ACCENT)
        var closed := outline.duplicate()
        closed.append(outline[0])
        draw_polyline(closed, COL_INK, 1.0, true)
    draw_circle(head, 4.0, COL_CREAM)
    draw_arc(head, 4.0, 0.0, TAU, 16, COL_INK, 1.0, true)


## Each shape is [center, rx, ry, rotation]. Variant is board number % 5.
func _petal_shapes(head: Vector2, r: float, variant: int) -> Array:
    match variant:
        0:
            return _ring(head, r, 5, r * 0.55, r * 0.5, r * 0.5)
        1:
            return _ring(head, r, 6, r * 0.55, r * 0.45, r * 0.5)
        2:
            return _ring(head, r, 4, r * 0.5, r * 0.6, r * 0.42)
        3:
            return _ring(head, r, 8, r * 0.6, r * 0.5, r * 0.22)
        _:
            return [
                [head + Vector2(-r * 0.32, -r * 0.1), r * 0.42, r * 0.6, -0.35],
                [head + Vector2(r * 0.32, -r * 0.1), r * 0.42, r * 0.6, 0.35],
                [head + Vector2(0.0, -r * 0.42), r * 0.4, r * 0.66, 0.0],
            ]


func _ring(head: Vector2, r: float, count: int, dist: float, rx: float, ry: float) -> Array:
    var shapes: Array = []
    for k in range(count):
        var angle: float = TAU * float(k) / float(count) - PI * 0.5
        var center: Vector2 = head + Vector2(cos(angle), sin(angle)) * dist
        shapes.append([center, rx, ry, angle])
    return shapes


func _ellipse(center: Vector2, rx: float, ry: float, rot: float) -> PackedVector2Array:
    var points := PackedVector2Array()
    for k in range(16):
        var t := TAU * float(k) / 16.0
        points.append(center + Vector2(cos(t) * rx, sin(t) * ry).rotated(rot))
    return points
