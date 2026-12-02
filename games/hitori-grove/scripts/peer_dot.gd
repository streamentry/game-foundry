extends Control
## Corner dot marking a square that repeats the focused number. It is a shape (a
## filled disc with a ring), so it does not rely on colour alone.

const RADIUS: float = 5.0
const RING_WIDTH: float = 2.0
const RING_RADIUS: float = 7.0
const INSET: float = 8.0
const FOCUS := Color("#F5E68A")

func _draw() -> void:
    var centre := Vector2(size.x - INSET - RING_RADIUS - RING_WIDTH * 0.5, INSET + RING_RADIUS + RING_WIDTH * 0.5)
    draw_circle(centre, RADIUS, FOCUS)
    draw_arc(centre, RING_RADIUS, 0.0, TAU, 32, FOCUS, RING_WIDTH, true)
