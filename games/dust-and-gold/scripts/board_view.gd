extends Control
## Draws the garden and reports taps. Holds no game rules.

signal cell_pressed(index: int)

const Rules = preload("res://scripts/dust_rules.gd")
const GAP: float = 4.0
const INK: Color = Color("#2B2620")

var cells: Array = []
var fades: Array = []
var colors: Dictionary = {}


func set_garden(next_cells: Array, next_fades: Array, next_colors: Dictionary) -> void:
    cells = next_cells
    fades = next_fades
    colors = next_colors
    queue_redraw()


func cell_at(point: Vector2) -> int:
    if size.x <= 0.0 or size.y <= 0.0:
        return -1
    var col: int = floori(point.x / (size.x / float(Rules.SIZE)))
    var row: int = floori(point.y / (size.y / float(Rules.SIZE)))
    if col < 0 or col >= Rules.SIZE or row < 0 or row >= Rules.SIZE:
        return -1
    return row * Rules.SIZE + col


func _gui_input(event: InputEvent) -> void:
    var press := event as InputEventMouseButton
    if press == null or not press.pressed or press.button_index != MOUSE_BUTTON_LEFT:
        return
    var index: int = cell_at(press.position)
    if index >= 0:
        accept_event()
        cell_pressed.emit(index)


func _draw() -> void:
    if cells.size() != Rules.CELL_COUNT or fades.size() != Rules.CELL_COUNT or colors.is_empty():
        return
    var cell_size: Vector2 = size / float(Rules.SIZE)
    var inset: Vector2 = Vector2(GAP, GAP)
    for index in range(Rules.CELL_COUNT):
        var col: int = index % Rules.SIZE
        var row: int = floori(float(index) / float(Rules.SIZE))
        var rect := Rect2(Vector2(col, row) * cell_size + inset, cell_size - inset * 2.0)
        draw_rect(rect, colors["plot"])
        draw_rect(rect, Color(INK, 0.35), false, 1.5)
        _draw_tile(rect, cells[index], float(fades[index]))


func _draw_tile(rect: Rect2, cell: Dictionary, fade: float) -> void:
    if bool(cell["dust"]):
        _draw_dust(rect)
        return
    var kind: int = int(cell["kind"])
    if kind == Rules.EMPTY:
        return
    var centre: Vector2 = rect.get_center()
    var radius: float = minf(rect.size.x, rect.size.y) * (0.34 - 0.08 * fade)
    var tint: Color = _kind_color(kind).lerp(colors["dust"], fade)
    if int(cell["age"]) > Rules.PRIME_AGE:
        draw_arc(centre, radius * 1.45, 0.0, TAU, 40, INK, 2.0)
    if kind == Rules.STONE:
        draw_circle(centre, radius, tint)
    elif kind == Rules.REED:
        var points := PackedVector2Array([
            centre + Vector2(0.0, -radius),
            centre + Vector2(radius * 0.9, radius * 0.8),
            centre + Vector2(-radius * 0.9, radius * 0.8),
        ])
        draw_colored_polygon(points, tint)
    else:
        draw_arc(centre, radius, 0.0, TAU, 40, tint, radius * 0.45)


func _draw_dust(rect: Rect2) -> void:
    var centre: Vector2 = rect.get_center()
    var spread: float = minf(rect.size.x, rect.size.y)
    var offsets: Array = [
        Vector2(-0.3, -0.25), Vector2(0.05, -0.35), Vector2(0.3, 0.0),
        Vector2(-0.12, 0.18), Vector2(0.2, 0.3),
    ]
    for entry in offsets:
        var offset: Vector2 = entry
        draw_circle(centre + offset * spread, spread * 0.05, Color(INK, 0.7))


func _kind_color(kind: int) -> Color:
    if kind == Rules.STONE:
        return colors["stone"]
    if kind == Rules.REED:
        return colors["reed"]
    return colors["pool"]
