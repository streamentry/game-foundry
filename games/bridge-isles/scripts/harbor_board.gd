extends Control
## Large original vector island-map view with repeatable exact positions.
signal island_pressed(index: int)

const WATER = Color("#E6F0EC")
const GUIDE = Color("#C9D6CF")
const INK = Color("#173B42")
const BRIDGE = Color("#1E6E76")
const GOLD = Color("#F2C46D")
const FOCUS = Color("#B5770D")
const DONE_FILL = Color("#1E6E76")
const DONE_INK = Color("#FFFFFF")
const ERROR = Color("#A3352A")
const LETTER_PX: int = 16
const NUMERAL_PX: int = 23

var level: Dictionary = {}
var bridges: Array = []
var selected: int = -1
var hint_edge: int = -1
var states: Array = []

func show_level(board: Dictionary, strengths: Array, selected_node: int,
        island_states: Array = []) -> void:
    level = board
    bridges = strengths.duplicate()
    selected = selected_node
    states = island_states.duplicate()
    queue_redraw()

## Dotted line along the suggested pair; -1 clears it.
func show_hint(edge: int) -> void:
    hint_edge = edge
    queue_redraw()

func _origin() -> Vector2:
    return (size - Vector2.ONE * _span()) * 0.5

func _span() -> float:
    return maxf(1.0, minf(size.x - 16.0, size.y - 16.0))

func _point(index: int) -> Vector2:
    var pos: Array = level["nodes"][index]
    var inset: float = _span() * 0.10
    var cell: float = (_span() - inset * 2.0) / 4.0
    return _origin() + Vector2(inset + float(pos[1]) * cell,
        inset + float(pos[0]) * cell)

func _draw() -> void:
    if level.is_empty():
        return
    draw_rect(Rect2(_origin(), Vector2.ONE * _span()), WATER, true)
    draw_rect(Rect2(_origin(), Vector2.ONE * _span()), GUIDE, false, 2.0)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        var a: Vector2 = _point(int(pair[0]))
        var b: Vector2 = _point(int(pair[1]))
        draw_line(a, b, GUIDE, 3.0, true)
        var strength: int = int(bridges[id])
        if strength == 1:
            draw_line(a, b, BRIDGE, 7.0, true)
        elif strength == 2:
            var normal: Vector2 = (b - a).normalized().orthogonal() * 5.0
            draw_line(a + normal, b + normal, BRIDGE, 5.0, true)
            draw_line(a - normal, b - normal, BRIDGE, 5.0, true)
    if hint_edge >= 0 and hint_edge < level["edges"].size():
        var hint_pair: Array = level["edges"][hint_edge]
        draw_dashed_line(_point(int(hint_pair[0])), _point(int(hint_pair[1])), FOCUS, 3.0, 8.0)
    var font: Font = ThemeDB.fallback_font
    var totals: Array = _totals()
    for id in range(level["nodes"].size()):
        var p: Vector2 = _point(id)
        var is_selected: bool = id == selected
        var done: bool = states.size() > id and states[id] == "done"
        var over: bool = states.size() > id and states[id] == "over"
        draw_circle(p, 25.0 if is_selected else 23.0, FOCUS if is_selected else INK)
        draw_circle(p, 21.0 if is_selected else 19.0, DONE_FILL if done else GOLD)
        if is_selected:
            # Shape cue as well as colour: a second outer ring around the selected island.
            draw_arc(p, 31.0, 0.0, TAU, 48, FOCUS, 3.0, true)
        var text_value: String = str(level["clues"][id])
        var dimensions: Vector2 = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMERAL_PX)
        draw_string(font, p + Vector2(-dimensions.x * 0.5, dimensions.y * 0.35), text_value,
            HORIZONTAL_ALIGNMENT_LEFT, -1, NUMERAL_PX, DONE_INK if done else INK)
        if over:
            # Shape cue: a dashed red ring on an island with too many bridges.
            for k in range(12):
                var start: float = float(k) * TAU / 12.0
                draw_arc(p, 27.0, start, start + TAU / 24.0, 4, ERROR, 3.0, true)
        draw_string(font, p + Vector2(-38.0, -21.0), char(65 + id),
            HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_PX, INK)
        if int(totals[id]) == int(level["clues"][id]):
            # Shape cue as well as the gold sweep: a check mark on a matched island.
            var mark := p + Vector2(16.0, -16.0)
            draw_circle(mark, 9.0, WATER)
            draw_polyline(PackedVector2Array([mark + Vector2(-4.5, 0.0), mark + Vector2(-1.0, 4.0),
                mark + Vector2(4.5, -4.0)]), INK, 2.5, true)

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
    if event is InputEventScreenTouch:
        if event.pressed:
            var index: int = _hit_at(event.position)
            if index >= 0:
                island_pressed.emit(index)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            var index: int = _hit_at(event.position)
            if index >= 0:
                island_pressed.emit(index)
        accept_event()
