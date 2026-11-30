extends Button
## Botanical specimen-plate flower card. Original vector drawing, no textures or external
## image assets. Each card is a herbarium plate: a cream ground, a hairline frame, a ground
## line, and a thin-line flower. Differences are structural: petal count, petal shape
## (round or pointed), inner ring, leaf count, centre mark.

## Tokens from games/odd-bloom/DESIGN.md section 2 (petal, petal_pale, leaf olive, centre).
const INK = Color("#3A1B2B")
const PINK = Color("#EDC46E")
const PALE = Color("#F7E3B3")
const TEAL = Color("#5E7D4F")
const CREAM = Color("#FFF8EE")
const WRONG = Color("#A3332B")
const CORRECT = Color("#2E6B4E")
const CENTER = Color("#B4603B")

const ROUND_PETAL: int = 0
const PETAL_STEPS: int = 14

var motif: Dictionary = {}
var ordinal: int = 0
var chosen_wrong: bool = false
var found: bool = false


func show_bloom(new_motif: Dictionary, index: int, incorrect: bool, answered: bool) -> void:
    motif = new_motif.duplicate(true)
    ordinal = index
    chosen_wrong = incorrect
    found = answered
    queue_redraw()


## Half-width of a petal or leaf at position t (0 at the base, 1 at the tip).
## Round petals are full-bodied; pointed petals taper to a sharp tip.
func _half_width(t: float, half: float, pointed: bool) -> float:
    var swell: float = sin(PI * t)
    return half * pow(swell, 1.25 if pointed else 0.6)


## One thin-line organ: a washed fill, a hairline outline and an optional midrib.
func _organ(base: Vector2, tip: Vector2, half: float, pointed: bool, wash: Color, stroke: Color, width: float) -> void:
    var axis: Vector2 = tip - base
    var normal: Vector2 = Vector2(-axis.y, axis.x).normalized()
    var outline := PackedVector2Array()
    var other := PackedVector2Array()
    for step in range(PETAL_STEPS + 1):
        var t: float = float(step) / float(PETAL_STEPS)
        var spine: Vector2 = base + axis * t
        var w: float = _half_width(t, half, pointed)
        outline.append(spine + normal * w)
        other.append(spine - normal * w)
    var polygon := PackedVector2Array()
    polygon.append_array(outline)
    for i in range(other.size() - 1, -1, -1):
        polygon.append(other[i])
    draw_colored_polygon(polygon, wash)
    var closed := PackedVector2Array(polygon)
    closed.append(polygon[0])
    draw_polyline(closed, stroke, width, true)
    if pointed:
        draw_line(base + axis * 0.08, base + axis * 0.82, Color(stroke, 0.55), maxf(0.8, width * 0.8), true)


func _leaf(at: Vector2, direction: float, scale_value: float) -> void:
    _organ(at, at + Vector2(direction * scale_value * 0.6, -scale_value * 0.95),
        scale_value * 0.22, true, Color(TEAL, 0.22), TEAL, 1.2)


func _draw() -> void:
    if motif.is_empty():
        return
    var side: float = minf(size.x, size.y)
    var line_width: float = maxf(0.7, side * 0.006)
    var center := Vector2(size.x * 0.50, size.y * 0.42)
    var reach: float = side * 0.205
    var petal_radius: float = side * 0.122
    var count: int = int(motif["petals"])
    var style: int = int(motif["style"])

    # Hairline plate frame and the ground line the specimen stands on.
    draw_rect(Rect2(Vector2(6.0, 6.0), size - Vector2(12.0, 12.0)), Color(INK, 0.22), false, 1.0)
    var ground_y: float = size.y * 0.86
    draw_line(Vector2(size.x * 0.28, ground_y), Vector2(size.x * 0.72, ground_y), Color(INK, 0.3), 1.0, true)

    # Stem and leaves: thin olive lines, drawn behind the flower head.
    var stem_end := Vector2(center.x, ground_y)
    draw_line(center + Vector2(0, reach * 0.25), stem_end, TEAL, maxf(1.4, side * 0.018), true)
    var leaves: int = int(motif["leaves"])
    if leaves >= 1:
        _leaf(center + Vector2(0, side * 0.25), -1.0, side * 0.20)
    if leaves >= 2:
        _leaf(center + Vector2(0, side * 0.39), 1.0, side * 0.20)
    if leaves >= 3:
        _leaf(center + Vector2(0, side * 0.52), -1.0, side * 0.17)

    # Petals: washed organs with hairline outlines. Round petals are full ovals;
    # pointed petals taper and carry a midrib.
    var pointed: bool = style != ROUND_PETAL
    for petal in range(count):
        var angle: float = -PI * 0.5 + TAU * float(petal) / float(count)
        var direction: Vector2 = Vector2(cos(angle), sin(angle))
        var base: Vector2 = center + direction * side * 0.06
        var tip: Vector2 = center + direction * (reach + petal_radius * (1.05 if pointed else 1.0))
        var half: float = petal_radius * (0.42 if pointed else 0.58)
        var wash: Color = Color(CENTER, 0.22) if pointed else Color(PINK, 0.38)
        _organ(base, tip, half, pointed, wash, INK, line_width)

    # Centre: a washed disc with a hairline edge, an optional inner ring, and a mark.
    draw_circle(center, side * 0.104, Color(CENTER, 0.22))
    draw_arc(center, side * 0.104, 0.0, TAU, 40, INK, line_width, true)
    if int(motif["rings"]) == 2:
        draw_arc(center, side * 0.066, 0.0, TAU, 32, INK, line_width, true)
    if int(motif["mark"]) == 0:
        draw_circle(center, side * 0.022, INK)
    else:
        var delta: float = side * 0.034
        var cross_width: float = maxf(1.4, side * 0.018)
        draw_line(center - Vector2(delta, delta), center + Vector2(delta, delta), INK, cross_width, true)
        draw_line(center - Vector2(delta, -delta), center + Vector2(delta, -delta), INK, cross_width, true)

    var font: Font = ThemeDB.fallback_font
    draw_string(font, Vector2(12.0, 22.0), str(ordinal + 1),
        HORIZONTAL_ALIGNMENT_LEFT, -1, 16, WRONG if chosen_wrong else INK)

    if chosen_wrong:
        draw_line(Vector2(size.x - 24.0, 12.0), Vector2(size.x - 12.0, 24.0), WRONG, 2.5, true)
        draw_line(Vector2(size.x - 12.0, 12.0), Vector2(size.x - 24.0, 24.0), WRONG, 2.5, true)
    if found:
        draw_arc(Vector2(size.x - 18.0, 18.0), 9.0, 0.0, TAU, 36, CORRECT, 3.5, true)
        draw_line(Vector2(size.x - 24.0, 18.0), Vector2(size.x - 19.0, 22.0), CORRECT, 2.5, true)
        draw_line(Vector2(size.x - 19.0, 22.0), Vector2(size.x - 12.0, 13.0), CORRECT, 2.5, true)
