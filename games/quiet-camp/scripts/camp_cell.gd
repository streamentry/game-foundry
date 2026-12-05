extends Button
## Original, scalable vector artwork. Icons are complemented by accessible
## names and text feedback elsewhere; color never alone signifies a win.

const FOREST = Color("#2E6955")
const FOREST_DARK = Color("#234D45")
const FOREST_PALE = Color("#78A489")
const TENT = Color("#CB7957")
const TENT_SHADE = Color("#9D5545")
const GRASS = Color("#638D74")
const INK = Color("#334C43")
const WARNING = Color("#9A5244")

var mark: int = 0
var conflict: bool = false
var lit: bool = false


func set_mark(value: int) -> void:
    mark = value
    queue_redraw()


func set_conflict(value: bool) -> void:
    conflict = value
    queue_redraw()


func set_lit(value: bool) -> void:
    lit = value
    queue_redraw()


## Twelve short arcs around a tent: a shape cue for a broken rule, not colour alone.
func _draw_dashed_ring(middle: Vector2, radius: float, width: float) -> void:
    var segments: int = 12
    var step: float = TAU / float(segments)
    for i in range(segments):
        var start: float = float(i) * step
        draw_arc(middle, radius, start, start + step * 0.6, 6, WARNING, width, true)


func _draw() -> void:
    var unit: float = minf(size.x, size.y)
    var center := Vector2(size.x * 0.5, size.y * 0.52)
    if mark == -1:
        var trunk := Rect2(center.x - unit * 0.055, center.y + unit * 0.14, unit * 0.11, unit * 0.23)
        draw_rect(trunk, FOREST_DARK, true)
        for layer in range(3):
            var spread: float = (0.32 - float(layer) * 0.04) * unit
            var peak: float = (-0.36 + float(layer) * 0.17) * unit
            draw_colored_polygon(PackedVector2Array([
                center + Vector2(0.0, peak),
                center + Vector2(-spread, peak + unit * 0.36),
                center + Vector2(spread, peak + unit * 0.36)
            ]), FOREST if layer % 2 == 0 else FOREST_PALE)
    elif mark == 1:
        var top := center + Vector2(0.0, -unit * 0.33)
        var left := center + Vector2(-unit * 0.34, unit * 0.27)
        var right := center + Vector2(unit * 0.34, unit * 0.27)
        if lit:
            draw_circle(center + Vector2(0.0, unit * 0.08), unit * 0.40, Color(0.949, 0.769, 0.420, 0.28))
        draw_colored_polygon(PackedVector2Array([top, left, right]), TENT)
        draw_line(top, right, TENT_SHADE, maxf(2.0, unit * 0.045), true)
        var door := PackedVector2Array([
            center + Vector2(0.0, -unit * 0.02),
            center + Vector2(-unit * 0.115, unit * 0.27),
            center + Vector2(unit * 0.115, unit * 0.27)
        ])
        draw_colored_polygon(door, TENT_SHADE)
        if lit:
            draw_colored_polygon(door, Color("#F2C46B"))
            draw_circle(center + Vector2(0.0, unit * 0.20), maxf(1.5, unit * 0.03), Color("#FFF4D6"))
        draw_line(left, right, INK, maxf(1.5, unit * 0.032), true)
        if conflict and not lit:
            _draw_dashed_ring(center, unit * 0.44, maxf(2.0, unit * 0.05))
    elif mark == 2:
        for shift in [-0.18, 0.0, 0.18]:
            var foot := center + Vector2(unit * shift, unit * 0.22)
            draw_line(foot, foot + Vector2(-unit * 0.075, -unit * 0.17),
                GRASS, maxf(2.0, unit * 0.045), true)
            draw_line(foot, foot + Vector2(unit * 0.075, -unit * 0.17),
                GRASS, maxf(2.0, unit * 0.045), true)
