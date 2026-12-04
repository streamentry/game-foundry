extends Control
## Original vector square-and-edge board for 3x3 to 7x7 squares; tap a square to select it.
signal cell_chosen(index: int)

## Palette harmonised with icon.png: plum ground, gold line, lavender guides.
const PAPER = Color("#3B1450")
const INK = Color("#F7EFDC")
const GUIDES = Color("#8A6FA3")
const LOOP = Color("#FDD241")
const DOTS = Color("#C9B3DE")
const ERROR = Color("#FF9A8A")
const CURSOR_FILL = Color(1.0, 0.82, 0.26, 0.22)
const CURSOR_EDGE = Color("#FDD241")
const Rules = preload("res://scripts/rules.gd")
const ClueMarks = preload("res://scripts/clue_marks.gd")
const LanternFill = preload("res://scripts/lantern_fill.gd")
## Warm wash over the squares enclosed by a solved loop.
const GLOW = Color(0.992, 0.824, 0.255, 0.16)
const GLOW_FADE_SECONDS: float = 0.4
const GLOW_DELAY_SECONDS: float = 0.15

var level: Dictionary = {}
var entries: Array = []
var selected: int = 0
var edges: Array = []
## Visual-only selection square; a child Control so motion.gd can press/pop it.
var cursor: Control
## Set by the host to skip the fade; the glow then appears at full strength at once.
var reduced_motion: bool = false
## 0..1 multiplier on GLOW; only ever fades, never flashes.
var glow_alpha: float = 0.0
var _was_solved: bool = false
var _glow_tween: Tween

func _ready() -> void:
    cursor = Control.new()
    cursor.mouse_filter = Control.MOUSE_FILTER_IGNORE
    cursor.draw.connect(_draw_cursor)
    add_child(cursor)
    resized.connect(_place_cursor)

func show_level(board: Dictionary, marks: Array, chosen: int) -> void:
    var new_level: bool = board.get("name") != level.get("name")
    level = board
    entries = marks.duplicate()
    edges = Rules.edge_vertices(level)
    selected = chosen
    _update_glow(new_level)
    queue_redraw()
    _place_cursor()

## A new level starts with its glow already settled; a solve on the same level
## fades the glow in once. Clearing the loop removes the glow at once.
func _update_glow(new_level: bool) -> void:
    var solved: bool = Rules.complete(level, entries)
    var just_solved: bool = solved and not new_level and not _was_solved
    _was_solved = solved
    if not solved:
        _stop_glow()
        glow_alpha = 0.0
    elif new_level:
        _stop_glow()
        glow_alpha = 1.0
    elif just_solved:
        if reduced_motion or not is_inside_tree():
            _stop_glow()
            glow_alpha = 1.0
        else:
            _stop_glow()
            glow_alpha = 0.0
            _glow_tween = create_tween()
            _glow_tween.tween_method(_set_glow_alpha, 0.0, 1.0, GLOW_FADE_SECONDS).set_delay(GLOW_DELAY_SECONDS)

func _set_glow_alpha(value: float) -> void:
    glow_alpha = value
    queue_redraw()

func _stop_glow() -> void:
    if _glow_tween != null and _glow_tween.is_valid():
        _glow_tween.kill()
    _glow_tween = null

func _n() -> int:
    return Rules.size_of(level)

func _place_cursor() -> void:
    if cursor == null:
        return
    var n: int = _n()
    if n == 0:
        cursor.visible = false
        return
    var cell: float = _side() / float(n)
    cursor.position = _origin() + Vector2(selected % n, int(selected / n)) * cell
    cursor.size = Vector2.ONE * cell
    cursor.visible = true
    cursor.queue_redraw()

func _draw_cursor() -> void:
    cursor.draw_rect(Rect2(Vector2.ZERO, cursor.size), CURSOR_FILL)
    cursor.draw_rect(Rect2(Vector2.ZERO, cursor.size), CURSOR_EDGE, false, 3.0)

func _side() -> float:
    return maxf(1.0, minf(size.x - 22.0, size.y - 22.0))

func _origin() -> Vector2:
    return (size - Vector2.ONE * _side()) * 0.5

func _vertex(index: int) -> Vector2:
    var stride: int = _n() + 1
    return _origin() + Vector2(float(index % stride), float(int(index / stride))) * (_side() / float(_n()))

func _draw() -> void:
    if level.is_empty() or _n() == 0:
        return
    var n: int = _n()
    draw_rect(Rect2(_origin(), Vector2.ONE * _side()), PAPER)
    var cell: float = _side() / float(n)
    if glow_alpha > 0.0 and Rules.complete(level, entries):
        var glow: Color = Color(GLOW.r, GLOW.g, GLOW.b, GLOW.a * glow_alpha)
        for inside in LanternFill.inside_cells(level, entries):
            var at: Vector2 = _origin() + Vector2(inside % n, int(inside / n)) * cell
            draw_rect(Rect2(at, Vector2.ONE * cell), glow)
    var font: Font = ThemeDB.fallback_font
    var font_px: int = clampi(int(cell * 0.62), 18, 31)
    for id in range(n * n):
        var clue: int = int(level["clues"][id])
        if clue < 0:
            continue
        var row: int = int(id / n)
        var col: int = id % n
        var center: Vector2 = _origin() + (Vector2(col, row) + Vector2(0.5, 0.5)) * cell
        var label: String = str(clue)
        var dimensions: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px)
        var mark: String = ClueMarks.state(level, entries, id)
        draw_string(font, center + Vector2(-dimensions.x * 0.5, dimensions.y * 0.35),
            label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_px, DOTS if mark == "done" else INK)
        if mark == "done":
            draw_arc(center, cell * 0.36, 0, TAU, 48, DOTS, 2.0, true)
        elif mark == "over":
            draw_line(center + Vector2(-cell * 0.18, cell * 0.30), center + Vector2(cell * 0.18, cell * 0.30),
                ERROR, 3.0, true)
    for edge_id in range(entries.size()):
        var a: Array = edges[edge_id]
        draw_line(_vertex(int(a[0])), _vertex(int(a[1])),
            LOOP if int(entries[edge_id]) == 1 else GUIDES,
            7.0 if int(entries[edge_id]) == 1 else 2.0, true)
    for point in range((n + 1) * (n + 1)):
        draw_circle(_vertex(point), 3.5, DOTS)

func _select_at(position: Vector2) -> void:
    var n: int = _n()
    if n == 0:
        return
    var p: Vector2 = (position - _origin()) / _side()
    if p.x >= 0.0 and p.x < 1.0 and p.y >= 0.0 and p.y < 1.0:
        cell_chosen.emit(clampi(int(p.y * n), 0, n - 1) * n + clampi(int(p.x * n), 0, n - 1))

func _gui_input(event: InputEvent) -> void:
    if event is InputEventScreenTouch:
        if event.pressed:
            _select_at(event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            _select_at(event.position)
        accept_event()
