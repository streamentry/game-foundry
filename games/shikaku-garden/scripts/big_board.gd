extends Control
## The big garden board, drawn as one picture: lawn, stone numbers and planted beds.
## Drag from corner to corner to lay a bed; the badge shows its size while you drag.
## Two taps on opposite corners do the same, and so do the arrow keys with Enter.
## The board only reports what the player asked for; big_gardens.gd applies the rules.

signal laid(rect: Array)
signal lifted(rect: Array)

const Solver = preload("res://scripts/big_solver.gd")
const Display = preload("res://scripts/display.gd")
const Feedback = preload("res://scripts/feedback.gd")
const INK = Color("#293C36")
const GREEN = Color("#277A65")
const WHITE = Color("#FFFFFF")
const GLOW = Color("#FFF1B8")
const LAWN = Color("#C7D7B0")
const LAWN_MOWN = Color("#D4E1C2")
const GRID_STROKE = Color("#BDCFC1")
const HEDGE = Color("#2F5E45")
const STONE = Color("#F4F1E6")
const STONE_RIM = Color("#8F8A74")
const NONE := Vector2i(-1, -1)
const FRAME: float = 3.0
const BLOOM_SECONDS: float = 1.1
## A finger may slip this far before a tap becomes a drag.
const TAP_SLOP: float = 10.0

## Bed fills, in the order of main.gd COLORS, each with its flower colour.
const BEDS: Array = [
    [Color("#D1E6CA"), Color("#4F8A4B")], [Color("#F0D4AC"), Color("#C9772B")],
    [Color("#D2E3ED"), Color("#4C82A8")], [Color("#ECD4D8"), Color("#B8506A")],
    [Color("#DCCBEA"), Color("#8157A6")], [Color("#F0E6B5"), Color("#B08A1E")],
    [Color("#C6E7DF"), Color("#2F8C7A")], [Color("#E2DBCF"), Color("#A0533F")],
]

var puzzle: Dictionary = {}
var rects: Array = []
var cell: float = 44.0
## Squares the hint talks about, and the number it talks about (-1 for none).
var marks: Array = []
var marked_clue: int = -1
## 0 while playing, 1 when every bed is in flower.
var bloom: float = 0.0
var locked: bool = false
## Width of the hedge around the squares; 0 on the journey's layer.
var edge: float = FRAME
var corner: Vector2i = NONE
var _from: Vector2i = NONE
var _to: Vector2i = NONE
var _cursor := Vector2i.ZERO
var _pressing: bool = false
var _pressed_at := Vector2.ZERO
## True once a drag has left its first square, so coming back to it cancels instead of tapping.
var _strayed: bool = false
var _flowering: Tween


func _init() -> void:
    focus_mode = Control.FOCUS_ALL
    mouse_filter = Control.MOUSE_FILTER_STOP
    focus_entered.connect(queue_redraw)
    focus_exited.connect(queue_redraw)


## Shows a garden in squares of the given side.
func show_garden(garden: Dictionary, placed: Array, side: float) -> void:
    puzzle = garden
    rects = placed
    cell = side
    custom_minimum_size = Vector2(int(garden["cols"]), int(garden["rows"])) * cell + Vector2.ONE * edge * 2.0
    clear_marks()
    _forget()
    _cursor = Vector2i.ZERO
    _describe()


func update_beds(placed: Array) -> void:
    rects = placed
    clear_marks()
    _forget()
    _describe()


func clear_marks() -> void:
    marks = []
    marked_clue = -1
    queue_redraw()


func mark(cells: Array, clue: int) -> void:
    marks = cells
    marked_clue = clue
    queue_redraw()


func _forget() -> void:
    corner = NONE
    _from = NONE
    _to = NONE
    _pressing = false
    queue_redraw()


func cell_centre(at: Vector2i) -> Vector2:
    return Vector2(at) * cell + Vector2.ONE * (cell * 0.5 + edge)


## The square under a point. Outside the board a drag keeps the nearest square.
func _square_at(point: Vector2) -> Vector2i:
    var at := Vector2i(((point - Vector2.ONE * edge) / cell).floor())
    return at.clamp(Vector2i.ZERO, Vector2i(int(puzzle["cols"]) - 1, int(puzzle["rows"]) - 1))


static func _rect_between(a: Vector2i, b: Vector2i) -> Array:
    return [mini(a.y, b.y), mini(a.x, b.x), absi(a.y - b.y) + 1, absi(a.x - b.x) + 1]


func _bed_at(at: Vector2i) -> Array:
    for rect in rects:
        if Solver.covers(rect, at.y, at.x):
            return rect
    return []


func _gui_input(event: InputEvent) -> void:
    if puzzle.is_empty() or locked:
        return
    if event is InputEventMouseButton and event.canceled:
        _drop_drag()
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            Feedback.arm()
            _pressing = true
            _pressed_at = event.position
            _from = _square_at(event.position)
            _to = _from
            _cursor = _from
            _strayed = false
        elif _pressing:
            _pressing = false
            _released()
        accept_event()
        queue_redraw()
    elif event is InputEventMouseMotion and _pressing:
        var at: Vector2i = _square_at(event.position)
        if at != _to and (_strayed or event.position.distance_to(_pressed_at) > TAP_SLOP):
            _to = at
            _strayed = true
            Feedback.play("tap", self)
            queue_redraw()
        accept_event()
    elif event is InputEventKey and event.pressed:
        _key(event)


## The system took the touch away (a call, a swipe home): nothing is laid or lifted.
func _drop_drag() -> void:
    _pressing = false
    _from = NONE
    _to = NONE
    queue_redraw()


func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
        if _pressing:
            _drop_drag()
    elif what == NOTIFICATION_VISIBILITY_CHANGED and _pressing and not is_visible_in_tree():
        # Another finger opened a page over the board.
        _drop_drag()


func _released() -> void:
    var start: Vector2i = _from
    var ending: Vector2i = _to
    _from = NONE
    _to = NONE
    if start != ending:
        corner = NONE
        laid.emit(_rect_between(start, ending))
    elif not _strayed:
        _tapped(start)


## One tap: finishes a pending corner, lifts a bed, or starts a corner.
func _tapped(at: Vector2i) -> void:
    if corner == at:
        corner = NONE
    elif corner != NONE:
        var rect: Array = _rect_between(corner, at)
        corner = NONE
        laid.emit(rect)
    elif not _bed_at(at).is_empty():
        lifted.emit(_bed_at(at))
    else:
        corner = at
        Feedback.play("tap", self)
    _describe()
    queue_redraw()


func _key(event: InputEventKey) -> void:
    var steps: Dictionary = {&"ui_left": Vector2i.LEFT, &"ui_right": Vector2i.RIGHT, &"ui_up": Vector2i.UP, &"ui_down": Vector2i.DOWN}
    for action in steps:
        if event.is_action(action):
            var next: Vector2i = _cursor + steps[action]
            # At the edge the key is left alone, so focus can move on to the next control.
            if Rect2i(0, 0, puzzle["cols"], puzzle["rows"]).has_point(next):
                _cursor = next
                _describe()
                queue_redraw()
                accept_event()
            return
    if event.is_action(&"ui_accept") and not event.echo:
        _tapped(_cursor)
        accept_event()
    elif event.is_action(&"ui_cancel") and corner != NONE:
        corner = NONE
        queue_redraw()
        accept_event()


## A still picture of a drag, for the help sheet.
func show_drag(from: Vector2i, to: Vector2i) -> void:
    _from = from
    _to = to
    queue_redraw()


## Tells a screen reader about the square under the cursor.
func _describe() -> void:
    if puzzle.is_empty():
        return
    var number: int = 0
    for clue in puzzle["clues"]:
        if clue[0] == _cursor.y and clue[1] == _cursor.x:
            number = clue[2]
    var cover: String = tr("uncovered")
    if corner == _cursor:
        cover = tr("selected first corner")
    elif not _bed_at(_cursor).is_empty():
        cover = tr("covered")
    accessibility_name = tr("Row %d, column %d, %s, %s") % [_cursor.y + 1, _cursor.x + 1,
        tr("clue %d") % number if number > 0 else tr("empty"), cover]
    accessibility_description = tr("Select this cell as a rectangle corner.")


func _box_of(rect: Array, inset: float = 0.0) -> Rect2:
    return Rect2(Vector2(rect[1], rect[0]) * cell + Vector2.ONE * edge, Vector2(rect[3], rect[2]) * cell).grow(-inset)


func _rounded(box: Rect2, fill: Color, outline: Color, width: int, radius: int) -> void:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = outline
    style.set_border_width_all(width)
    style.set_corner_radius_all(radius)
    draw_style_box(style, box)


func _draw() -> void:
    if puzzle.is_empty():
        return
    var rows: int = puzzle["rows"]
    var cols: int = puzzle["cols"]
    _rounded(Rect2(Vector2.ZERO, Vector2(cols, rows) * cell + Vector2.ONE * edge * 2.0), HEDGE, HEDGE, 0, 8)
    for row in range(rows):
        for col in range(cols):
            draw_rect(_box_of([row, col, 1, 1]), LAWN_MOWN if col % 2 == 0 else LAWN)
    for row in range(1, rows):
        draw_line(Vector2(edge, row * cell + edge), Vector2(cols * cell + edge, row * cell + edge), GRID_STROKE, 1.0)
    for col in range(1, cols):
        draw_line(Vector2(col * cell + edge, edge), Vector2(col * cell + edge, rows * cell + edge), GRID_STROKE, 1.0)
    _draw_beds()
    _draw_numbers()
    _draw_marks()
    if corner != NONE:
        _rounded(_box_of([corner.y, corner.x, 1, 1], 1.0), Color(GREEN, 0.35), GREEN, 4, 7)
    if _from != NONE and _from != _to:
        _draw_preview(_rect_between(_from, _to))
    if has_focus() and not _pressing:
        _rounded(_box_of([_cursor.y, _cursor.x, 1, 1], 1.0), Color.TRANSPARENT, INK, 2, 6)


## The yellow hint squares with their ink border, the numbers on them, and the circled clue.
func _draw_marks() -> void:
    var cols: int = puzzle["cols"]
    for index in marks:
        _rounded(_box_of([int(index) / cols, int(index) % cols, 1, 1], 3.0), Color(GLOW, 0.75), INK, 3, 6)
    if not marks.is_empty():
        _draw_numbers(marks)
    if marked_clue >= 0:
        draw_arc(cell_centre(Vector2i(marked_clue % cols, marked_clue / cols)), cell * 0.44, 0.0, TAU, 40, INK, 3.0, true)


func _draw_beds() -> void:
    var paints: Array = bed_paints(rects)
    for i in range(rects.size()):
        _draw_bed(rects[i], BEDS[paints[i]])


## One entry of BEDS for each bed. A new bed never takes the colour of one it touches, and the
## beds already laid keep theirs.
static func bed_paints(beds: Array) -> Array:
    var paints: Array = []
    for i in range(beds.size()):
        var rect: Array = beds[i]
        var taken: Dictionary = {}
        for j in range(i):
            if Solver.overlaps([rect[0] - 1, rect[1] - 1, rect[2] + 2, rect[3] + 2], beds[j]):
                taken[paints[j]] = true
        var first: int = (int(rect[0]) * 3 + int(rect[1]) * 5 + int(rect[2])) % BEDS.size()
        var paint: int = first
        for step in range(BEDS.size()):
            paint = (first + step) % BEDS.size()
            if not taken.has(paint):
                break
        paints.append(paint)
    return paints


func _draw_bed(rect: Array, paint: Array) -> void:
    _rounded(_box_of(rect, 1.0), paint[0], HEDGE, 3, 9)
    for row in range(rect[0], rect[0] + rect[2]):
        for col in range(rect[1], rect[1] + rect[3]):
            if _number_at(row, col) == 0:
                _draw_plant(Vector2i(col, row), int(rect[2]) * int(rect[3]) % 3, paint[1])


## Growth of one plant: a sprout while playing, then a wave of flowers from the top left.
func _grown(at: Vector2i) -> float:
    var reach: float = float(int(puzzle["rows"]) + int(puzzle["cols"]))
    return clampf(bloom * 2.0 - float(at.x + at.y) / reach, 0.0, 1.0)


func _draw_plant(at: Vector2i, kind: int, petal: Color) -> void:
    var grown: float = _grown(at)
    var base: Vector2 = cell_centre(at) + Vector2(0, cell * 0.24)
    var tall: float = cell * lerpf(0.14, 0.34, grown)
    var top: Vector2 = base - Vector2(0, tall)
    draw_line(base, top, HEDGE, 2.0, true)
    for side in [-1.0, 1.0]:
        draw_line(base - Vector2(0, tall * 0.25), base + Vector2(side * cell * 0.13, -tall * 0.75), HEDGE, 2.0, true)
    if grown <= 0.0:
        return
    var size_px: float = cell * 0.13 * grown
    if size_px < 1.0:
        return
    match kind:
        0:  # daisy: five petals round a pale heart
            for i in range(5):
                draw_circle(top + Vector2.UP.rotated(TAU * i / 5.0) * size_px, size_px * 0.72, petal, true, -1.0, true)
            draw_circle(top, size_px * 0.6, GLOW, true, -1.0, true)
        1:  # tulip: a cup with three points
            draw_colored_polygon(PackedVector2Array([top + Vector2(-1.2, -1.3) * size_px, top + Vector2(-0.5, -0.5) * size_px,
                top + Vector2(0, -1.5) * size_px, top + Vector2(0.5, -0.5) * size_px, top + Vector2(1.2, -1.3) * size_px,
                top + Vector2(0.9, 0.7) * size_px, top + Vector2(0, 1.1) * size_px, top + Vector2(-0.9, 0.7) * size_px]), petal)
        _:  # lavender: a spike of small buds
            for i in range(4):
                var side: float = -1.0 if i % 2 == 0 else 1.0
                draw_circle(top + Vector2(side * size_px * 0.45, size_px * (i * 0.6 - 1.1)), size_px * 0.6, petal, true, -1.0, true)


func _number_at(row: int, col: int) -> int:
    for clue in puzzle["clues"]:
        if clue[0] == row and clue[1] == col:
            return clue[2]
    return 0


func _font_px() -> int:
    return int(cell * (0.58 if Display.large_text else 0.5))


func _draw_text(text: String, centre: Vector2, px: int, color: Color) -> void:
    var font: Font = get_theme_default_font()
    var wide: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
    var baseline: float = centre.y + (font.get_ascent(px) - font.get_descent(px)) * 0.5
    draw_string(font, Vector2(centre.x - wide * 0.5, baseline), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


## Every number sits on a pale stone, on lawn and in a bed, so it always reads the same.
func _draw_numbers(only: Array = []) -> void:
    for clue in puzzle["clues"]:
        if not only.is_empty() and not only.has(int(clue[0]) * int(puzzle["cols"]) + int(clue[1])):
            continue
        var box: Rect2 = _box_of([clue[0], clue[1], 1, 1], cell * 0.12)
        _rounded(Rect2(box.position + Vector2(0, 2), box.size), STONE_RIM, STONE_RIM, 0, 8)
        _rounded(box, STONE, STONE_RIM, 1, 8)
        _draw_text(str(clue[2]), box.get_center(), _font_px(), INK)


## The rectangle being dragged, with its size in a badge. A right one turns green and gets a tick.
func _draw_preview(rect: Array) -> void:
    var right: bool = Solver.check_rect(puzzle, rect) == ""
    var tone: Color = GREEN if right else INK
    _rounded(_box_of(rect, 1.0), Color(tone, 0.22), tone, 4, 9)
    var text: String = "%d × %d = %d" % [rect[3], rect[2], int(rect[2]) * int(rect[3])]
    var px: int = 25 if Display.large_text else 20
    var wide: float = get_theme_default_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
    var badge := Vector2(wide + (44.0 if right else 22.0), px + 16.0)
    var bed: Rect2 = _box_of(rect)
    # Above the rectangle, clear of the finger; inside the board near its top edge.
    var place := Vector2(clampf(bed.get_center().x - badge.x * 0.5, 2.0, maxf(2.0, size.x - badge.x - 2.0)), bed.position.y - badge.y - 6.0)
    if place.y < 0.0:
        place.y = minf(bed.end.y + 6.0, size.y - badge.y) if _to.y < _from.y else 2.0
    _rounded(Rect2(place, badge), tone, WHITE, 2, 12)
    _draw_text(text, place + Vector2(11.0 + wide * 0.5, badge.y * 0.5), px, WHITE)
    if right:
        var tick: Vector2 = place + Vector2(badge.x - 21.0, badge.y * 0.5)
        draw_polyline(PackedVector2Array([tick + Vector2(-7, 0), tick + Vector2(-2, 6), tick + Vector2(8, -7)]), WHITE, 3.0, true)


## Every bed comes into flower. Reduced motion shows the finished garden at once.
func flower(animate: bool) -> void:
    rest(0.0 if animate and is_inside_tree() else 1.0)
    if bloom < 1.0:
        _flowering = create_tween()
        _flowering.tween_method(_set_bloom, 0.0, 1.0, BLOOM_SECONDS)


## Stops any flowering and shows the beds as sprouts (0) or in flower (1).
func rest(value: float) -> void:
    if _flowering != null:
        _flowering.kill()
        _flowering = null
    _set_bloom(value)


func _set_bloom(value: float) -> void:
    bloom = value
    queue_redraw()
