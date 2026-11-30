extends Control
const Feedback = preload("res://scripts/feedback.gd")
const Motion = preload("res://scripts/motion.gd")
## Graph-first drawing and touch tracing. A visible dot, not a geometric
## intersection, is the only place a path can change direction.

signal node_selected(index: int)

const Rules = preload("res://scripts/trail_rules.gd")
## The board is the icon's deep teal ground: cream dots, gold trail, teal-grey untraced lines.
const GROUND = Color("#1E4644")
const LINE_IDLE = Color("#7FA39C")
const INK = Color("#22393E")
const TRAIL = Color("#F6D98A")
const CURRENT = Color("#A25138")
const CREAM = Color("#F1E9DE")
const WHITE = Color("#FFFFFF")
## Board material: faint contour lines on the ground, and the rim.
const GROUND_LIFT = Color("#2A5A56")
## Chalk dashes for untraced lines; a soft gold halo under traced lines and lantern dots.
const DASH := 9.0
const DASH_GAP := 6.0
const TRAIL_HALO := Color(Color("#F6D98A"), 0.28)
## The figure fills the board: its own bounding box is mapped to the board, less this margin.
const PAD := 26.0

var graph: Dictionary = {}
var path: Array = []
var _last_hover: int = -1
var hint_nodes: Array = []
var hint_edge: Array = []


func show_graph(new_graph: Dictionary, new_path: Array) -> void:
    graph = new_graph
    path = new_path.duplicate()
    _last_hover = -1
    hint_nodes = []
    hint_edge = []
    queue_redraw()


## Hint highlight: rings around the named dots and a teal line between hint_edge's two dots.
func show_hint(nodes: Array, edge: Array) -> void:
    hint_nodes = nodes.duplicate()
    hint_edge = edge.duplicate()
    queue_redraw()


func clear_hint() -> void:
    if hint_nodes.is_empty() and hint_edge.is_empty():
        return
    hint_nodes = []
    hint_edge = []
    queue_redraw()


func update_path(new_path: Array) -> void:
    path = new_path.duplicate()
    queue_redraw()


func _side() -> float:
    return maxf(1.0, minf(size.x - 24.0, size.y - 24.0))


func _origin() -> Vector2:
    return (size - Vector2.ONE * _side()) * 0.5


## Maps a node into the board. The graph's bounding box is scaled uniformly (no distortion)
## to fill the board less PAD on each side, and centred.
func _point(point: Vector2) -> Vector2:
    if graph.is_empty():
        return _origin() + Vector2.ONE * _side() * 0.5
    var lo := Vector2(INF, INF)
    var hi := Vector2(-INF, -INF)
    for node in graph["nodes"]:
        lo = lo.min(node)
        hi = hi.max(node)
    var span: float = maxf(maxf(hi.x - lo.x, hi.y - lo.y), 0.0001)
    var scale_factor: float = (_side() - 2.0 * PAD) / span
    var fitted: Vector2 = (hi - lo) * scale_factor
    return _origin() + (Vector2.ONE * _side() - fitted) * 0.5 + (point - lo) * scale_factor


func _edge_used(a: int, b: int) -> bool:
    for i in range(path.size() - 1):
        if (path[i] == a and path[i + 1] == b) or (path[i] == b and path[i + 1] == a):
            return true
    return false


func _draw() -> void:
    var panel := Rect2(_origin(), Vector2.ONE * _side())
    draw_rect(panel, GROUND, true)
    _draw_contours(panel)
    draw_rect(panel, GROUND_LIFT, false, 6.0)
    if graph.is_empty():
        return

    # Plain crossings have no node and therefore cannot be used to turn.
    # Untraced lines are dashed chalk; traced lines are solid gold with a halo.
    for edge in graph["edges"]:
        var a: Vector2 = _point(graph["nodes"][edge[0]])
        var b: Vector2 = _point(graph["nodes"][edge[1]])
        if _edge_used(edge[0], edge[1]):
            draw_line(a, b, TRAIL_HALO, 16.0, true)
            draw_line(a, b, TRAIL, 7.0, true)
        else:
            _draw_dashed(a, b, LINE_IDLE, 4.0)
    if hint_edge.size() == 2:
        draw_line(_point(graph["nodes"][hint_edge[0]]), _point(graph["nodes"][hint_edge[1]]),
            CREAM, 10.0, true)

    var endpoints: Array = Rules.odd_vertices(graph)
    var current: int = int(path[path.size() - 1]) if not path.is_empty() else -1
    for i in range(graph["nodes"].size()):
        var center: Vector2 = _point(graph["nodes"][i])
        var is_endpoint: bool = endpoints.has(i)
        if is_endpoint and path.is_empty():
            draw_arc(center, 24.0, 0.0, TAU, 48, CREAM, 4.0, true)
        var is_current: bool = i == current
        # A lantern disc: a warm halo, the dark rim, the cream face and a small highlight.
        draw_circle(center, 30.0, TRAIL_HALO)
        draw_circle(center, 22.0 if is_current else 20.0, INK)
        draw_circle(center, 17.0 if is_current else 16.0, CURRENT if is_current else CREAM)
        if not is_current:
            draw_circle(center + Vector2(-5.0, -5.0), 4.0, Color(WHITE, 0.6))
        # Shape cues, so the current and start dots differ by more than colour:
        # the current dot has an outer ring; the start dot has a square frame.
        if is_current:
            draw_arc(center, 29.0, 0.0, TAU, 48, CREAM, 2.5, true)
        if not path.is_empty() and i == int(path[0]):
            draw_rect(Rect2(center - Vector2.ONE * 26.0, Vector2.ONE * 52.0), CREAM, false, 3.0)
        var label: String = char(65 + i)
        var font: Font = ThemeDB.fallback_font
        var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
        draw_string(font, center + Vector2(-text_size.x / 2.0, text_size.y / 3.0), label,
            HORIZONTAL_ALIGNMENT_LEFT, -1, 19, WHITE if is_current else INK)
    for hint_index in hint_nodes:
        draw_arc(_point(graph["nodes"][int(hint_index)]), 30.0, 0.0, TAU, 48, CREAM, 4.0, true)


## Faint topographic rings on the ground, centred on the board, so it reads as a
## surface (a causeway map) rather than a flat colour. Decorative only: no state uses it.
func _draw_contours(panel: Rect2) -> void:
    var centre: Vector2 = panel.get_center()
    var reach: float = panel.size.x * 0.42
    for ring in range(1, 7):
        var base: float = reach * float(ring) / 6.0
        var points := PackedVector2Array()
        for step in range(73):
            var t: float = TAU * float(step) / 72.0
            var wobble: float = 1.0 + 0.09 * sin(3.0 * t + float(ring)) + 0.05 * cos(2.0 * t - float(ring))
            points.append(centre + Vector2(cos(t), sin(t)) * base * wobble)
        draw_polyline(points, GROUND_LIFT, 1.5, true)


## A dashed line from a to b: short chalk strokes with gaps, so untraced lines differ
## from the solid gold trail by shape as well as colour.
func _draw_dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
    var length: float = a.distance_to(b)
    if length <= 0.0:
        return
    var along: Vector2 = (b - a) / length
    var t: float = 0.0
    while t < length:
        var stop: float = minf(t + DASH, length)
        draw_line(a + along * t, a + along * stop, color, width, true)
        t += DASH + DASH_GAP


func _select_nearest(at: Vector2) -> void:
    if graph.is_empty():
        return
    var index: int = -1
    var distance: float = maxf(26.0, 0.060 * _side())
    for i in range(graph["nodes"].size()):
        var current_distance: float = at.distance_to(_point(graph["nodes"][i]))
        if current_distance <= distance:
            distance = current_distance
            index = i
    if index >= 0 and index != _last_hover:
        _last_hover = index
        node_selected.emit(index)
    if index == -1:
        _last_hover = -1


func _gui_input(event: InputEvent) -> void:
    if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
        Feedback.arm()  # a finger landed: feedback may play (QA S2)
    if event is InputEventScreenTouch:
        var touch: InputEventScreenTouch = event
        if touch.pressed:
            Motion.touch_ring(self, touch.position)
            _select_nearest(touch.position)
        else:
            _last_hover = -1
        accept_event()
    elif event is InputEventScreenDrag:
        _select_nearest(event.position)
        accept_event()
    elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
        if event.pressed:
            Motion.touch_ring(self, event.position)
            _select_nearest(event.position)
        else:
            _last_hover = -1
        accept_event()
    elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
        _select_nearest(event.position)
        accept_event()
