extends Control
## Draws the ink on one chart square: waves for a water note and corner brackets for a square
## that was given. Ships are drawn over the squares by fleet_view.gd. Every state is a shape,
## not only a colour, so it still reads in grayscale (QA A2).

var mark: int = 0
var given: bool = false
var ink: Color = Color.BLACK


func _ready() -> void:
    resized.connect(queue_redraw)


func show_mark(value: int, is_given: bool, color: Color) -> void:
    mark = value
    given = is_given
    ink = color
    queue_redraw()


func _draw() -> void:
    if mark == 2:
        _draw_wave()
    if given:
        _draw_brackets()


func _draw_brackets() -> void:
    var inset: float = 4.0
    var arm: float = size.x * 0.18
    for corner in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
        var at := Vector2(lerpf(inset, size.x - inset, corner.x), lerpf(inset, size.y - inset, corner.y))
        var turn := Vector2(1.0 - 2.0 * corner.x, 1.0 - 2.0 * corner.y)
        draw_polyline(PackedVector2Array([at + Vector2(0, arm * turn.y), at, at + Vector2(arm * turn.x, 0)]), ink, 2.5, true)


func _draw_wave() -> void:
    var side: float = minf(size.x, size.y)
    var origin: Vector2 = (size - Vector2(side, side)) * 0.5
    for row in [0.34, 0.5, 0.66]:
        var points := PackedVector2Array()
        for step in range(25):
            var t: float = float(step) / 24.0
            points.append(origin + Vector2(side * (0.24 + 0.52 * t), side * row + sin(t * TAU * 2.0) * side * 0.035))
        draw_polyline(points, Color(ink, 0.75), 2.0, true)
