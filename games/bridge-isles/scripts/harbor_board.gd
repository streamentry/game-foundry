extends Control
## Large original vector island-map view with repeatable exact positions.
## Material: sea-teal water with grain, sand islands with a rim and drop shadow,
## bridges as wooden planks. Shapes and text carry every state; colour is extra.
signal island_pressed(index: int)

const Look = preload("res://scripts/kit/skin.gd")
const FONT_PATH := "res://fonts/Literata-Variable.ttf"

const SEA := Color("#2B7A82")
const SEA_DEEP := Color("#17525B")
const WAVE := Color(0.80, 0.93, 0.91, 0.16)
const GUIDE := Color(0.93, 0.99, 0.98, 0.80)
const INK := Color("#173B42")
## Non-text marks on the water (WCAG 1.4.11, >= 3:1): dark edge ink, walnut plank edge,
## light brass selection ring, light coral over-full ring. Tested in tests/test_board_contrast.gd.
const INK_EDGE := Color("#071A1F")
const WALNUT := Color("#2A1808")
const BRASS_LIGHT := Color("#FFD36E")
const ERROR_LIGHT := Color("#FFC4BE")
const CREAM := Color("#FFFCF3")
const SAND := Color("#F2C46D")
const SAND_RIM := Color("#B98338")
const SAND_HILITE := Color("#FFE7A8")
const WOOD := Color("#B9824C")
const WOOD_LIGHT := Color("#E2B983")
## Water grain: tint, strength and the texture modulate, so the tests can derive the darkest water.
const GRAIN_TINT := Color("#0C3A42")
const GRAIN_STRENGTH: float = 0.10
const GRAIN_MODULATE: float = 0.55
const HINT := Color("#FFE08A")
const DONE_FILL := Color("#14343A")
const DONE_RIM := Color("#F2C46D")
const DONE_INK := Color("#FFFFFF")
const LETTER_PX: int = 16
const NUMERAL_PX: int = 23
const ISLAND_R: float = 23.0
const BADGE_R: float = 10.0

var level: Dictionary = {}
var bridges: Array = []
var selected: int = -1
var hint_edge: int = -1
var states: Array = []
var _grain: Texture2D = null
var _water: StyleBoxFlat = null
var _numeral: Font = null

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

func _ensure_assets() -> void:
    if _grain == null:
        _grain = Look.grain(GRAIN_TINT, GRAIN_STRENGTH, 128, 7)
    if _water == null:
        _water = Look.box(SEA, 18, SEA_DEEP, 3, Color(0, 0, 0, 0.30), 12, Vector2(0, 5), Vector4.ZERO)
    if _numeral == null:
        _numeral = Look.font(FONT_PATH, 700)

func _draw() -> void:
    if level.is_empty():
        return
    _ensure_assets()
    var rect := Rect2(_origin(), Vector2.ONE * _span())
    draw_style_box(_water, rect)
    draw_texture_rect(_grain, rect, true, Color(1, 1, 1, GRAIN_MODULATE))
    _draw_waves(rect)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        # A possible bridge is a dashed guide, so it never reads as a built bridge (shape, not only lightness).
        if int(bridges[id]) == 0:
            draw_dashed_line(_point(int(pair[0])), _point(int(pair[1])), GUIDE, 3.0, 8.0)
    for id in range(level["edges"].size()):
        var pair: Array = level["edges"][id]
        var a: Vector2 = _point(int(pair[0]))
        var b: Vector2 = _point(int(pair[1]))
        var strength: int = int(bridges[id])
        if strength == 1:
            _plank(a, b, 10.0)
        elif strength == 2:
            var normal: Vector2 = (b - a).normalized().orthogonal() * 8.0
            _plank(a + normal, b + normal, 6.0)
            _plank(a - normal, b - normal, 6.0)
    if hint_edge >= 0 and hint_edge < level["edges"].size():
        var hint_pair: Array = level["edges"][hint_edge]
        draw_dashed_line(_point(int(hint_pair[0])), _point(int(hint_pair[1])), HINT, 3.0, 8.0)
    var totals: Array = _totals()
    for id in range(level["nodes"].size()):
        _draw_island(id, int(totals[id]))

## Gentle wave strokes on the water, fixed positions so every redraw matches.
func _draw_waves(rect: Rect2) -> void:
    for f in [Vector2(0.18, 0.20), Vector2(0.74, 0.12), Vector2(0.42, 0.52),
            Vector2(0.88, 0.62), Vector2(0.20, 0.84), Vector2(0.62, 0.93)]:
        var c: Vector2 = rect.position + rect.size * f
        draw_arc(c, 9.0, PI * 0.15, PI * 0.85, 12, WAVE, 2.0, true)

## A wooden plank: dark edge, warm core and a light grain line; a soft shadow sits under it.
func _plank(a: Vector2, b: Vector2, width: float) -> void:
    var lift := Vector2(0.0, 3.0)
    draw_line(a + lift, b + lift, Color(0, 0, 0, 0.26), width + 5.0, true)
    draw_line(a, b, WALNUT, width + 6.0, true)
    draw_line(a, b, WOOD, width, true)
    var grain: Vector2 = (b - a).normalized().orthogonal() * (width * 0.22)
    draw_line(a - grain, b - grain, WOOD_LIGHT, 1.5, true)

func _draw_island(id: int, total: int) -> void:
    var p: Vector2 = _point(id)
    var is_selected: bool = id == selected
    var done: bool = states.size() > id and states[id] == "done"
    var over: bool = states.size() > id and states[id] == "over"
    # Drop shadow, then the sand (or finished) disc with an ink outline.
    draw_circle(p + Vector2(0.0, 4.0), ISLAND_R + 1.0, Color(0, 0, 0, 0.26))
    if done:
        draw_circle(p, ISLAND_R, DONE_RIM)
        draw_circle(p, ISLAND_R - 3.5, DONE_FILL)
    else:
        draw_circle(p, ISLAND_R, SAND_RIM)
        draw_circle(p, ISLAND_R - 3.0, SAND)
        draw_circle(p + Vector2(-5.0, -6.0), 8.0, Color(SAND_HILITE, 0.55))
    draw_arc(p, ISLAND_R, 0.0, TAU, 48, INK_EDGE, 2.5, true)
    if is_selected:
        # Brass ring plus a wider outer ring: a shape cue as well as colour.
        draw_arc(p, 29.0, 0.0, TAU, 48, INK_EDGE, 6.0, true)
        draw_arc(p, 29.0, 0.0, TAU, 48, BRASS_LIGHT, 3.0, true)
        draw_arc(p, 35.0, 0.0, TAU, 48, BRASS_LIGHT, 2.0, true)
    var font: Font = _numeral
    var text_value: String = str(level["clues"][id])
    var dimensions: Vector2 = font.get_string_size(text_value, HORIZONTAL_ALIGNMENT_LEFT, -1, NUMERAL_PX)
    draw_string(font, p + Vector2(-dimensions.x * 0.5, dimensions.y * 0.35), text_value,
        HORIZONTAL_ALIGNMENT_LEFT, -1, NUMERAL_PX, DONE_INK if done else INK)
    if over:
        # Shape cue: a dashed ring on an island with too many bridges.
        for k in range(12):
            var start: float = float(k) * TAU / 12.0
            draw_arc(p, 28.0, start, start + TAU / 24.0, 4, ERROR_LIGHT, 3.0, true)
    _draw_badge(_clamped(p + Vector2(-25.0, -24.0)), char(65 + id))
    if total == int(level["clues"][id]):
        # Shape cue as well as the gold sweep: a check mark on a matched island.
        var mark: Vector2 = _clamped(p + Vector2(25.0, -24.0))
        draw_circle(mark, BADGE_R, CREAM)
        draw_polyline(PackedVector2Array([mark + Vector2(-4.5, 0.0), mark + Vector2(-1.0, 4.0),
            mark + Vector2(4.5, -4.0)]), INK, 2.5, true)

## Letter tag on a small ink disc, so the letter never sits on bare water.
func _draw_badge(center: Vector2, letter: String) -> void:
    draw_circle(center, BADGE_R, INK_EDGE)
    var font: Font = _numeral
    var dimensions: Vector2 = font.get_string_size(letter, HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_PX)
    draw_string(font, center + Vector2(-dimensions.x * 0.5, dimensions.y * 0.35), letter,
        HORIZONTAL_ALIGNMENT_LEFT, -1, LETTER_PX, CREAM)

## Keeps a badge centre inside the water frame.
func _clamped(point: Vector2) -> Vector2:
    var rect := Rect2(_origin(), Vector2.ONE * _span()).grow(-(BADGE_R + 4.0))
    return Vector2(clampf(point.x, rect.position.x, rect.end.x), clampf(point.y, rect.position.y, rect.end.y))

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
