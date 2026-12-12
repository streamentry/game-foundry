extends Control
## Graph-first drawing and touch tracing. A visible dot, not a geometric
## intersection, is the only place a path can change direction.

signal node_selected(index: int)

const Rules = preload("res://scripts/trail_rules.gd")
const StepLabels = preload("res://scripts/step_labels.gd")
const Motion = preload("res://scripts/motion.gd")
const PAPER = Color("#F1E9DE")
const OUTLINE = Color("#B9B6AD")
const INK = Color("#22393E")
const TRAIL = Color("#A8711C")
const CURRENT = Color("#A25138")
const WARM = Color("#E7B488")
const WHITE = Color("#FFFFFF")
const HINT = Color("#2A6F68")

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


func _point(point: Vector2) -> Vector2:
    return _origin() + point * _side()


func _edge_used(a: int, b: int) -> bool:
    for i in range(path.size() - 1):
        if (path[i] == a and path[i + 1] == b) or (path[i] == b and path[i + 1] == a):
            return true
    return false


func _draw() -> void:
    var panel := Rect2(_origin(), Vector2.ONE * _side())
    draw_rect(panel, PAPER, true)
    draw_rect(panel, OUTLINE, false, 2.0)
    if graph.is_empty():
        return

    # Plain crossings have no node and therefore cannot be used to turn.
    for edge in graph["edges"]:
        var used: bool = _edge_used(edge[0], edge[1])
        draw_line(_point(graph["nodes"][edge[0]]), _point(graph["nodes"][edge[1]]),
            TRAIL if used else OUTLINE, 7.0 if used else 4.0, true)
    if hint_edge.size() == 2:
        draw_line(_point(graph["nodes"][hint_edge[0]]), _point(graph["nodes"][hint_edge[1]]),
            HINT, 10.0, true)

    var endpoints: Array = Rules.odd_vertices(graph)
    var current: int = int(path[path.size() - 1]) if not path.is_empty() else -1
    for i in range(graph["nodes"].size()):
        var center: Vector2 = _point(graph["nodes"][i])
        var is_endpoint: bool = endpoints.has(i)
        if is_endpoint and path.is_empty():
            draw_arc(center, 24.0, 0.0, TAU, 48, HINT, 4.0, true)
        var is_current: bool = i == current
        draw_circle(center, 22.0 if is_current else 20.0, INK)
        draw_circle(center, 17.0 if is_current else 16.0, CURRENT if is_current else WARM)
        # Shape cues, so the current and start dots differ by more than colour:
        # the current dot has an outer ring; the start dot has a square frame.
        if is_current:
            draw_arc(center, 29.0, 0.0, TAU, 48, INK, 2.5, true)
        if not path.is_empty() and i == int(path[0]):
            draw_rect(Rect2(center - Vector2.ONE * 26.0, Vector2.ONE * 52.0), INK, false, 3.0)
        var label: String = char(65 + i)
        var font: Font = ThemeDB.fallback_font
        var text_size: Vector2 = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19)
        draw_string(font, center + Vector2(-text_size.x / 2.0, text_size.y / 3.0), label,
            HORIZONTAL_ALIGNMENT_LEFT, -1, 19, WHITE if is_current else INK)
    # Step numbers ride on the traced lines, drawn above the dots so a crowded
    # board never hides a number (the dot letter stays clear: discs keep off centres).
    var step_segments: Array = []
    for k in range(1, path.size()):
        step_segments.append([_point(graph["nodes"][int(path[k - 1])]), _point(graph["nodes"][int(path[k])])])
    var dot_centres: Array = []
    for dot_node in graph["nodes"]:
        dot_centres.append(_point(dot_node))
    var step_centres: Array = StepLabels.place(step_segments, dot_centres, 12.0)
    var step_font: Font = ThemeDB.fallback_font
    for k in range(step_centres.size()):
        var step_centre: Vector2 = step_centres[k]
        draw_circle(step_centre, 12.0, PAPER)
        draw_arc(step_centre, 12.0, 0.0, TAU, 32, TRAIL, 1.5, true)
        var step_text: String = str(k + 1)
        var step_size: Vector2 = step_font.get_string_size(step_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16)
        draw_string(step_font, step_centre + Vector2(-step_size.x / 2.0, step_font.get_ascent(16) - step_size.y / 2.0),
            step_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, INK)

    for hint_index in hint_nodes:
        draw_arc(_point(graph["nodes"][int(hint_index)]), 30.0, 0.0, TAU, 48, HINT, 4.0, true)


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
