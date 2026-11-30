extends Control
const Feedback = preload("res://scripts/feedback.gd")
const Motion = preload("res://scripts/motion.gd")
## Large original vector island-map view with repeatable exact positions.
## Deep water fills the whole board; islands are sand discs with a drop shadow;
## bridges are planked wood. One bridge is one plank band, two bridges are two
## bands with open water between them, so the count reads without colour.
signal island_pressed(index: int)

const WATER = Color("#1A4F58")
const RIPPLE = Color("#2F6C74")
const CHANNEL = Color("#8FB9B6")
const INK = Color("#173B42")
const SAND = Color("#EBD7A2")
const SHADOW = Color("#082229")
const WOOD = Color("#D8A866")
const WOOD_DARK = Color("#6E4826")
const GOLD = Color("#F2C46D")
const SURFACE = Color("#FFFCF3")
const LIGHT = Color("#FFFFFF")
const DASH := 6.0
const GAP := 5.0

var level: Dictionary = {}
var bridges: Array = []
var selected: int = -1

func show_level(board: Dictionary, strengths: Array, selected_node: int) -> void:
    level = board
    bridges = strengths.duplicate()
    selected = selected_node
    queue_redraw()

## Island positions use the whole width: a 10 % inset on each side, then a 4 x 4
## grid of cells across the remaining box.
func _point(index: int) -> Vector2:
    var pos: Array = level["nodes"][index]
    var inset: Vector2 = size * 0.10
    var cell: Vector2 = (size - inset * 2.0) / 4.0
    return inset + Vector2(float(pos[1]) * cell.x, float(pos[0]) * cell.y)

func _draw() -> void:
    if level.is_empty():
        return
    draw_rect(Rect2(Vector2.ZERO, size), WATER, true)
    _draw_ripples()
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        # A possible bridge is a dashed guide, so it never reads as a built bridge (shape, not only lightness).
        if int(bridges[id]) == 0:
            _draw_dashed(_point(int(pair[0])), _point(int(pair[1])), CHANNEL, 2.0)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        var strength: int = int(bridges[id])
        if strength > 0:
            _draw_bridge(_point(int(pair[0])), _point(int(pair[1])), strength)
    var font: Font = ThemeDB.fallback_font
    var totals: Array = _totals()
    for id in range(level["nodes"].size()):
        var p: Vector2 = _point(id)
        # Drop shadow under the sand disc, offset down and to the right.
        draw_circle(p + Vector2(2.0, 5.0), 23.0, Color(SHADOW, 0.55))
        draw_circle(p, 23.0, SAND)
        draw_arc(p, 23.0, 0.0, TAU, 48, INK, 2.0, true)
        if id == selected:
            # Shape cue as well as colour: a second outer ring around the selected island.
            draw_arc(p, 31.0, 0.0, TAU, 48, GOLD, 3.0, true)
        var text_value: String = str(level["clues"][id])
        var dimensions: Vector2 = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, 23)
        draw_string(font, p + Vector2(-dimensions.x * 0.5, dimensions.y * 0.35), text_value,
            HORIZONTAL_ALIGNMENT_LEFT, -1, 23, INK)
        # The island letter sits on a small ink badge at the lower-right edge of the disc.
        # The badge centre is clamped inside the board, so no edge island cuts it off.
        var badge: Vector2 = (p + Vector2(15.0, 15.0)).clamp(Vector2(12.0, 12.0), size - Vector2(12.0, 12.0))
        draw_circle(badge, 10.0, INK)
        draw_arc(badge, 10.0, 0.0, TAU, 32, SAND, 1.5, true)
        var letter: String = char(65 + id)
        var letter_size: Vector2 = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
        draw_string(font, badge + Vector2(-letter_size.x * 0.5, letter_size.y * 0.35), letter,
            HORIZONTAL_ALIGNMENT_LEFT, -1, 13, LIGHT)
        if int(totals[id]) == int(level["clues"][id]):
            # Shape cue as well as the gold sweep: a check mark on a matched island.
            var mark := p + Vector2(16.0, -16.0)
            draw_circle(mark, 9.0, SURFACE)
            draw_polyline(PackedVector2Array([mark + Vector2(-4.5, 0.0), mark + Vector2(-1.0, 4.0),
                mark + Vector2(4.5, -4.0)]), INK, 2.5, true)

## A dashed guide line from a to b: dashes of DASH px with GAP px of water between them.
func _draw_dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
    var length: float = a.distance_to(b)
    if length <= 0.0:
        return
    var direction: Vector2 = (b - a) / length
    var travelled: float = 0.0
    while travelled < length:
        var end: float = minf(travelled + DASH, length)
        draw_line(a + direction * travelled, a + direction * end, color, width, true)
        travelled += DASH + GAP

## Faint wave lines across the water, drawn under everything else.
func _draw_ripples() -> void:
    var rows: int = int(size.y / 26.0)
    for k in range(1, rows):
        var y: float = float(k) * 26.0
        var points := PackedVector2Array()
        for step in range(41):
            var x: float = size.x * float(step) / 40.0
            points.append(Vector2(x, y + sin(x * 0.045 + float(k) * 1.7) * 2.5))
        draw_polyline(points, RIPPLE, 1.5, true)

## One bridge: a single wide plank band. Two bridges: two narrower bands with water
## between them. Cross-ties on each band make the planking.
func _draw_bridge(a: Vector2, b: Vector2, strength: int) -> void:
    var along: Vector2 = (b - a).normalized()
    var normal: Vector2 = along.orthogonal()
    var width: float = 9.0 if strength == 1 else 6.0
    var offsets: Array = [0.0] if strength == 1 else [-6.5, 6.5]
    var length: float = a.distance_to(b)
    for offset in offsets:
        var shift: Vector2 = normal * float(offset)
        draw_line(a + shift, b + shift, WOOD, width, true)
        var ties: int = int(length / 10.0)
        for k in range(1, ties):
            var p: Vector2 = a + shift + along * (float(k) * 10.0)
            var tie: Vector2 = normal * (width * 0.5 + 1.0)
            draw_line(p - tie, p + tie, WOOD_DARK, 2.0, true)

## Bridges placed on each island (a single bridge counts as one, a double as two).
func _totals() -> Array:
    var totals: Array = []
    totals.resize(level["nodes"].size())
    totals.fill(0)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        totals[int(pair[0])] += int(bridges[id])
        totals[int(pair[1])] += int(bridges[id])
    return totals

func _hit_at(position: Vector2) -> int:
    if level.is_empty():
        return -1
    var best: int = -1
    var distance: float = 33.0
    for i in range(level["nodes"].size()):
        var d: float = position.distance_to(_point(i))
        if d < distance:
            best = i
            distance = d
    return best

func _gui_input(event: InputEvent) -> void:
    if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
        Feedback.arm()  # a finger landed: feedback may play (QA S2)
    if event is InputEventScreenTouch:
        if event.pressed:
            var index: int = _hit_at(event.position)
            if index >= 0:
                island_pressed.emit(index)
            else:
                Motion.touch_ring(self, event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            var index: int = _hit_at(event.position)
            if index >= 0:
                island_pressed.emit(index)
            else:
                Motion.touch_ring(self, event.position)
        accept_event()
